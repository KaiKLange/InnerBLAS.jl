# The register tile of the matrix product (implementation plan, section 3.6):
# `C = α*A*B + β*C` for a tile `C` of `R W × NR` elements, `A` of `R W × kc`
# and `B` of `kc × NR`, with the whole tile in `R NR` vector accumulators of
# `W` lanes during the loop over `p = 1, ..., kc`.
#
# Evaluation: the outer-product form. Step `p` loads column `p` of `A` as `R`
# vectors, and for each column `j` of the tile broadcasts `B[p, j]` and adds
# its products with that column to the accumulators of column `j` by `fma`.
# Each element of the tile is one lane of one accumulator and receives one
# `fma` per step, in the order of `p`, from zero; the store is
# `fma(α, s, β*C[i, j])`, or `fma(α, s, -0.0)` without reading `C` when
# `β == 0` (`store_block!`). These are the operations of the reference kernel
# (`gemm_tile_reference!`) for every element, so the results are its bits for
# every tile `W`, `R`, `NR` and unroll `KU`, except for the sign and payload
# of NaN results (`Vectorized`).
#
# The tile (`RegisterTile`) is a choice of speed only: the arithmetic of an
# element does not depend on it. Its registers are the `R NR` accumulators,
# the `R` vectors of the column of `A` and one broadcast; with 64-byte
# vectors, a tile of `R NR = 6` holds 384 bytes of accumulators, the register
# budget of the elementwise kernels, and is the largest tile of 64-byte
# vectors without spills in the 16 registers of AVX2. On a Xeon W-2145
# (`doc/measurements/gemm_tile_skylake-avx512_20261004`), it reaches about
# 0.9 of the FMA peak with AVX2 code and about 0.65 with AVX-512 code, whose
# tiles of 18 to 24 accumulators reach 0.88-0.94.
#
# Complex types: `W` counts complex elements, as for the other kernels
# (`default_width`). Each vector accumulator of the real tile becomes two, of
# the real and the imaginary parts of `W` elements, and each step loads the
# `W` interleaved elements of a column of `A` as one vector of `2W` lanes and
# separates their parts by two shuffles (`deinterleave`), and broadcasts the
# real and the imaginary part of an element of `B`. Each element receives the
# four `fma` of `fma_dot` per step, in its order: the real part `ar*br` and
# then `-ai*bi`, the imaginary part `ar*bi` and then `ai*br`, where `a` is the
# first factor of the reference's product. The form of the products
# (`TileProduct`) states which operand is conjugated and whether the
# broadcast operand is the first factor; a conjugation changes the signs of
# the products, so it costs no instruction. The store is that of the complex
# `gemv!`, with `α` and `β` real or complex (`ScalarParts`). With 64-byte
# vectors of parts, the tile of `R NR = 3` holds the 384 bytes of the budget,
# and so does the tile of 32-byte vectors with `R NR = 6`, whose 16 registers
# with AVX2 are those of the real budget tile. On a Xeon W-2145
# (`doc/measurements/gemm_complex_tile_skylake-avx512_20261004`), that tile
# reaches 0.75 to 0.82 of the FMA peak with AVX2 code and 0.3 to 0.4 with
# AVX-512 code, and tiles of 64-byte vectors of parts with 16 to 24
# accumulators reach 0.76 to 0.82 with AVX-512 code.

"""
    ColumnPanel{T}(p, cs)

The address of a matrix with unit-stride columns: element `(i, j)` is at
`p + ((i - 1) + (j - 1) cs) sizeof(T)`. The panels of `A` and the tile of `C`
of the matrix product have this layout, and so has `B` stored by columns. The
caller keeps the array alive with `GC.@preserve` while the address is used.
"""
struct ColumnPanel{T}
    p::Ptr{T}
    cs::Int
end
@inline Base.pointer(a::ColumnPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::ColumnPanel, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

"""
    RowPanel{T,KB}(p, rs)
    RowPanel{T}(p, rs)

The address of a matrix with unit-stride rows: element `(i, j)` is at
`p + ((i - 1) rs + (j - 1)) sizeof(T)`. A packed panel of `B`, whose rows of
`NR` elements follow each other, has this layout with `rs = NR`, and so has
`B` given as the transpose of a matrix stored by columns. The caller keeps the
array alive with `GC.@preserve` while the address is used.

As the vector operand of a tile, the panel is read in blocks of `KB` steps of
its rows, or of `W` for a tile of `W < KB` lanes (`gemm_tile_accumulate`);
`RowPanel{T}` reads one element per lane and step, `KB = 1`.
"""
struct RowPanel{T,KB}
    p::Ptr{T}
    rs::Int
end
@inline RowPanel{T}(p::Ptr{T}, rs::Int) where {T} = RowPanel{T,1}(p, rs)
@inline Base.pointer(a::RowPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1)) * sizeof(T)
@inline Base.getindex(a::RowPanel, i::Integer, j::Integer) = unsafe_load(pointer(a, i, j))

const Panel{T} = Union{ColumnPanel{T},RowPanel{T}}

"""
    SplitPanel{F}(p, mr)

The address of a packed micro-panel of complex elements with separate parts:
step `j` holds the real parts of its `mr` rows and then their imaginary
parts, so the real part of element `(i, j)` is at
`p + ((i - 1) + 2 (j - 1) mr) sizeof(F)` and its imaginary part `mr`
elements after it. The complex tile loads the parts of a column as two
vectors, without shuffles. The caller keeps the buffer alive with
`GC.@preserve` while the address is used.
"""
struct SplitPanel{F}
    p::Ptr{F}
    mr::Int
end
@inline Base.pointer(a::SplitPanel{F}, i::Integer, j::Integer) where {F} =
    a.p + ((i - 1) + 2 * (j - 1) * a.mr) * sizeof(F)

# The element type of the operand of a panel.
tile_eltype(::Type{<:Union{ColumnPanel{T},RowPanel{T}}}) where {T} = T
tile_eltype(::Type{SplitPanel{F}}) where {F} = Complex{F}

"""
    RegisterTile{W,R,NR,KU}()

The register tile of the matrix product: `R` vectors of `W` lanes by `NR`
columns, `R W × NR` elements in `R NR` vector accumulators, and `KU` steps
of the loop over the inner index per iteration. Every parameter changes the
speed only: each element of the tile receives the same operations in the
same order for every tile (`gemm_tile!`).

For a complex type `W` counts complex elements, and each element of the tile
takes two vector lanes, one in an accumulator of real parts and one in an
accumulator of imaginary parts.

`W` is a power of two of at most `MAX_VECTOR_LANES`, `R W` at most
`MAX_ITERATION_LANES`, `R` and `NR` at least 1 with at most 64 accumulators,
and `KU` in `1:8`; other parameters raise an `ArgumentError`. These are
several times the registers of any register file, and keep the tuples of
accumulators short enough for Base to unroll their operations.
"""
struct RegisterTile{W,R,NR,KU}
    function RegisterTile{W,R,NR,KU}() where {W,R,NR,KU}
        # Divisions, not products: a product of large parameters wraps.
        (W isa Int && ispow2(W) && W <= MAX_VECTOR_LANES && R isa Int && R >= 1 &&
         R <= MAX_ITERATION_LANES ÷ W && NR isa Int && NR >= 1 && NR <= 64 ÷ R &&
         KU isa Int && 1 <= KU <= 8) || throw_tile_parameters(W, R, NR, KU)
        return new{W,R,NR,KU}()
    end
end

@noinline throw_tile_parameters(W, R, NR, KU) =
    throw(ArgumentError("RegisterTile{W,R,NR,KU} needs Int parameters: W a power of " *
                        "two in 1:$MAX_VECTOR_LANES, R*W <= $MAX_ITERATION_LANES, " *
                        "R >= 1, NR >= 1, R*NR <= 64 and KU in 1:8; got W = $W, " *
                        "R = $R, NR = $NR, KU = $KU"))

"""
    TileProduct{CV,CU,SWAP}()

The form of the products of a complex register tile. `CV` conjugates the
vector operand, the panel `a` whose columns the tile loads as vectors, and
`CU` the broadcast operand, the panel `b` whose elements it broadcasts. With
`SWAP` the broadcast operand is the first factor of the reference kernel's
products and the vector operand the second, as when a driver computes
`transpose(C) = B*A`: the imaginary part of a product adds its two real
products in the order of the factors (`fma_dot`), so the order changes the
bits. Each form is a separate compiled tile. A real tile ignores the form: a
real product is the same in either order, and conjugation does not change it.
"""
struct TileProduct{CV,CU,SWAP} end

"""
    ScalarParts(R, a)

`α` or `β` of a complex tile: the parts of `a` in the real type `R` and
whether `a` is complex. A real scalar multiplies each part once, and a complex
one takes the operations of a complex product (`fma_axpy`, `scale`), so the
kind changes the results. With the kind as a value, one compiled tile serves
the four pairs of real and complex `α` and `β`: it chooses the store of the
kinds once per tile (`gemm_tile_store!`). A branch per stored vector instead
doubled the time of a tile with `kc = 16` on a Xeon W-2145.
"""
struct ScalarParts{R<:AbstractFloat}
    re::R
    im::R
    complex::Bool
end
ScalarParts(::Type{R}, a::Real) where {R} = ScalarParts{R}(R(a), zero(R), false)
ScalarParts(::Type{R}, a::Complex) where {R} = ScalarParts{R}(R(real(a)), R(imag(a)), true)

# α and β in the drivers of `gemm!`: of the compute type, or for a complex
# type with a tiled algorithm their parts (`driver_scalar`).
const DriverScalar = Union{Number,ScalarParts}

"""
    gemm_tile!(tile::RegisterTile{W,R,NR}, form::TileProduct, kc, α, a, b, β, c)

Overwrite the `R W × NR` tile at `c` with `α*A*B + β*C`, where `A` is the
`R W × kc` panel at `a` and `B` the `kc × NR` panel at `b`, in the order of
`gemm_tile_reference!`. Each of `a`, `b` and `c` is a `ColumnPanel` or a
`RowPanel`: a column of `A` in a row panel is loaded one element at a time,
and a column of the tile in a row panel is stored one element at a time.
Every element of the panels and of the tile must be readable, and the tile
writable. With `β == 0`, `C` is not read. The element type is `Float32`,
`Float64`, `ComplexF32` or `ComplexF64`. For a real type, `α` and `β` are of
that type and `form` is ignored; for a complex type they are `ScalarParts` of
its real type, and `form` states the conjugations and the order of the
factors of the products. Nothing is checked: the caller is a driver that has
checked its arguments.
"""
@noinline function gemm_tile!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                              α::T, a::Panel{T}, b::Panel{T}, β::T,
                              c::Panel{T}) where {W,R,NR,KU,T<:Union{Float32,Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, nothing)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, nothing)
    return nothing
end
@noinline function gemm_tile!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                              α::ScalarParts{F}, a::Union{Panel{T},SplitPanel{F}},
                              b::Panel{T}, β::ScalarParts{F},
                              c::Panel{T}) where {W,R,NR,KU,F,T<:Complex{F}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, nothing)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, nothing)
    return nothing
end

"""
    gemm_tile_edge!(tile::RegisterTile{W,R,NR}, form, kc, α, a, b, β, c, rows)

`gemm_tile!` for the first `rows` rows of a tile, `(R - 1) W < rows <= R W`,
with `A` by columns (a `ColumnPanel` or a `SplitPanel`): the loads of the
columns of `A` and the stores of `C` cover only those rows, by masks in the
last vector, and for a tile of `C` by rows one element at a time, so that
nothing after them is read or written. Each of the `rows` elements receives
the operations of `gemm_tile!`, so the bits are the same. One such tile of
`cld(rows, W)` vectors covers the rows after the last tile of `R` vectors,
where tiles of fewer vectors and of halving width need a pass over `B` each.
"""
@noinline function gemm_tile_edge!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                   α::T, a::ColumnPanel{T}, b::Panel{T}, β::T, c::Panel{T},
                                   rows::Int) where {W,R,NR,KU,T<:Union{Float32,Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
    return nothing
end
@noinline function gemm_tile_edge!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                   α::ScalarParts{F},
                                   a::Union{ColumnPanel{T},SplitPanel{F}}, b::Panel{T},
                                   β::ScalarParts{F}, c::Panel{T}, rows::Int) where {W,R,NR,KU,F,T<:Complex{F}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
    return nothing
end

"""
    gemm_tile_lanes!(tile::RegisterTile{W,R,NR}, form, kc, α, a, b, β, c, lanes[, rows])

`gemm_tile!` that stores, in column `q` of the tile, only its rows
`lanes[q][1], ..., lanes[q][2]`, counted over its `R` vectors, by masks; an
empty range stores nothing in that column. All `R W` rows of `A` and `NR`
columns of `B` are read, or with `rows`, `(R - 1) W < rows <= R W`, only the
first `rows` rows of `A`: by masked loads of the last vector from a column
panel, and from a row panel by loading row `rows` of a vector again in the
lanes after them. Each stored element receives the operations of
`gemm_tile!`, so the bits are the same.
`gemm!` stores the last columns of `C` with it from a tile that overlaps the
columns before them or reads the zeros of a partial micro-panel, and `syrk!`
the diagonal blocks of a triangle, whose columns start or end at different
rows.
"""
@noinline function gemm_tile_lanes!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                    α::T, a::Panel{T}, b::Panel{T}, β::T, c::Panel{T},
                                    lanes::NTuple{NR,Tuple{Int,Int}},
                                    rows::Union{Nothing,Int}=nothing) where {W,R,NR,KU,
                                                                             T<:Union{Float32,
                                                                                      Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, lanes)
    return nothing
end
@noinline function gemm_tile_lanes!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                    α::ScalarParts{F}, a::Union{Panel{T},SplitPanel{F}},
                                    b::Panel{T}, β::ScalarParts{F}, c::Panel{T},
                                    lanes::NTuple{NR,Tuple{Int,Int}},
                                    rows::Union{Nothing,Int}=nothing) where {W,R,NR,KU,F,
                                                                             T<:Complex{F}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, lanes)
    return nothing
end

# The rows of column `j` of the tile that a store covers: all (`nothing`), the
# first `rows`, or for a tile on a diagonal block a range of lanes per column.
@inline column_rows(rows::Union{Nothing,Int}, j::Int) = rows
@inline column_rows(lanes::Tuple, j::Int) = lanes[j]
# The rows of vector `r` of a tile among its first `rows` rows or its rows
# `first, ..., last`, which count the rows of all `R` vectors of the tile, as
# lanes of the vector.
@inline vector_rows(::Nothing, r::Int, W::Int) = nothing
@inline vector_rows(rows::Int, r::Int, W::Int) = clamp(rows - (r - 1) * W, 0, W)
@inline vector_rows((first, last)::Tuple{Int,Int}, r::Int, W::Int) =
    (max(first - (r - 1) * W, 1), min(last - (r - 1) * W, W))
# The same for a tile of `R` vectors: a tile with `rows` has `cld(rows, W)`
# vectors, so `rows > (R - 1) W` and the vectors before the last are whole.
# Their rows are the constant `W`, whose mask of all lanes compiles to plain
# loads and stores; NEON has no masked load or store, and LLVM emulates one
# with a branch per lane.
@inline vector_rows(rows::Int, ::Val{R}, r::Int, W::Int) where {R} =
    r < R ? W : rows - (R - 1) * W
@inline vector_rows(rows, ::Val, r::Int, W::Int) = vector_rows(rows, r, W)

# The accumulators of the tile after `kc` steps: `KU` steps per iteration,
# then the remaining steps one at a time.
@inline gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form::TileProduct,
                             kc::Int, a, b, rows::Union{Nothing,Int}) where {W,R,NR,KU} =
    step_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
@inline function step_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                 form::TileProduct, kc::Int, a, b,
                                 rows::Union{Nothing,Int}) where {W,R,NR,KU}
    accs = tile_zeros(Val(W), Val(R), Val(NR), tile_eltype(typeof(a)))
    p = 1
    while p + KU - 1 <= kc
        for q in 0:(KU - 1)
            accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p + q, rows)
        end
        p += KU
    end
    while p <= kc
        accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end

# From a row panel, the tile reads the rows of a vector at the stride of the
# rows of the panel, one element per lane and step. In blocks of
# H = min(KB, W) steps (`RowPanel{T,KB}`) it loads instead H contiguous
# elements of each row, the steps of one row of the vector, transposes them
# in registers (`transpose_square`) for H rows at a time, and joins the
# parts of the vector of each step; the steps after the blocks load one
# element at a time. Each element receives the same operations in the same
# order, so the bits are those of the loads of one element at a time. On a
# Xeon W-2145, `transpose(A)*B` took 1.2 to 1.4 times the time of `A*B` for
# a real type with blocks of W steps and 1.9 to 3.1 with one element at a
# time (`doc/measurements/gemm_rows_transposed_skylake-avx512_20261009`). A
# tile with `rows` loads row `rows` of a vector again in the lanes after it,
# as `panel_column` does. One element at a time remains for fewer steps than
# H, which make no block, and for a complex tile of several vectors, whose
# accumulators of parts fill the registers, or of more than 64 bytes of
# rows: with blocks of W steps, these took up to 1.4, 1.9 and 1.6 times as
# long. It remains as well for elements of 16 bytes, ComplexF64, which each
# load of one element moves whole: with the blocks, the default tile took up
# to 1.43 times as long in code for 16 registers of 32 bytes on the Xeon,
# and 1.37 on an Apple M1 (`doc/measurements/gemm_register_file_20261010`).
@inline function gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, kc::Int, a::RowPanel{T,KB}, b,
                                      rows::Union{Nothing,Int}) where {W,R,NR,KU,T,KB}
    H = min(KB, W)
    if H == 1 || kc < H ||
       (T <: Complex && (R > 1 || W * sizeof(T) > 64 || sizeof(T) >= 16))
        return step_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    end
    accs = tile_zeros(Val(W), Val(R), Val(NR), tile_eltype(typeof(a)))
    p = 1
    while p + H - 1 <= kc
        accs = gemm_tile_block(Val(W), Val(H), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += H
    end
    while p <= kc
        accs = gemm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end

# Steps p, ..., p + H - 1 from a row panel, one vector of the tile at a time:
# the transposed block of its rows, then its steps in order. Each accumulator
# depends only on its own earlier steps, so the order of each element is that
# of the steps; with the blocks of all R vectors at once, the tiles of several
# vectors kept the blocks on the stack.
@generated function gemm_tile_block(::Val{W}, ::Val{H}, ::Val{R}, ::Val{NR},
                                    form::TileProduct, accs::Tuple, a::RowPanel, b, p::Int,
                                    rows::Union{Nothing,Int}) where {W,H,R,NR}
    body = [:(accs = block_steps(Val($H), Val($NR), Val($r), form, accs,
                                 row_block(Val($W), Val($H), a, $((r - 1) * W + 1), p,
                                           vector_rows(rows, Val($R), $r, $W)), b, p))
            for r in 1:R]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return accs
    end
end
@generated function block_steps(::Val{H}, ::Val{NR}, ::Val{r}, form::TileProduct,
                                accs::Tuple, block::Tuple, b, p::Int) where {H,NR,r}
    body = [:(accs = vector_step(Val($NR), Val($r), form, accs, block[$s], b, p + $(s - 1)))
            for s in 1:H]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return accs
    end
end

# The H steps from step p of the rows i, ..., i + W - 1 of a row panel: for
# each H of the rows, their steps as H vectors, transposed into the steps as
# vectors of those rows, and the vectors of each step joined
# (`concat_tree`). For a complex type, the interleaved parts of each row's
# steps, transposed as elements of two lanes, and the parts of each step
# split.
@generated function row_block(::Val{W}, ::Val{H}, a::RowPanel{T}, i::Int, p::Int,
                              rows::Union{Nothing,Int}) where {W,H,T}
    G = W ÷ H
    F = real(T)
    body = Expr[]
    for g in 1:G
        rows_g = [:(pointer(a, i + block_row($((g - 1) * H + l), rows) - 1, p))
                  for l in 1:H]
        if T <: Complex
            loads = [:(vload(Vec{$(2H),$F}, Ptr{$F}($q))) for q in rows_g]
            block = :(map(deinterleave, transpose_square(Val($H), Val(2), ($(loads...),))))
        else
            loads = [:(vload(Vec{$H,$T}, $q)) for q in rows_g]
            block = :(transpose_square(Val($H), ($(loads...),)))
        end
        push!(body, :($(Symbol(:g, g)) = $block))
    end
    # Step s of each H of the rows, or its part `k` for a complex type, joined.
    join(s) = :(concat_tree(($([:($(Symbol(:g, g))[$s]) for g in 1:G]...),)))
    join(s, k) = :(concat_tree(($([:($(Symbol(:g, g))[$s][$k]) for g in 1:G]...),)))
    steps = [T <: Complex ? :(($(join(s, 1)), $(join(s, 2)))) : join(s) for s in 1:H]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(steps...),)
    end
end
@inline block_row(l::Int, ::Nothing) = l
@inline block_row(l::Int, rows::Int) = min(l, rows)

# Step p of vector r of the accumulators with the vector `v` of its rows: for
# a complex type, the parts of the rows.
@inline function vector_step(::Val{NR}, ::Val{r}, ::TileProduct, accs::Tuple, v::Vec{W,T}, b,
                             p::Int) where {NR,r,W,T<:Real}
    V = Vec{W,T}
    return ntuple(@inline(j -> Base.setindex(accs[j], fma(v, V(b[p, j]), accs[j][r]), r)),
                  Val(NR))
end
@inline function vector_step(::Val{NR}, ::Val{r}, form::TileProduct, accs::Tuple,
                             (vr, vi)::Tuple{Vec{W,F},Vec{W,F}}, b, p::Int) where {NR,r,W,F}
    V = Vec{W,F}
    res, ims = accs
    cols = ntuple(@inline(j -> begin
                              u = b[p, j]
                              tile_fma(form, res[j][r], ims[j][r], vr, vi, V(real(u)),
                                       V(imag(u)))
                          end), Val(NR))
    return (ntuple(@inline(j -> Base.setindex(res[j], cols[j][1], r)), Val(NR)),
            ntuple(@inline(j -> Base.setindex(ims[j], cols[j][2], r)), Val(NR)))
end

# The accumulators: `NR` columns of `R` vectors, and for a complex type one
# such set of real parts and one of imaginary parts.
@inline function tile_zeros(::Val{W}, ::Val{R}, ::Val{NR}, ::Type{T}) where {W,R,NR,T<:Real}
    return ntuple(_ -> ntuple(_ -> zero(Vec{W,T}), Val(R)), Val(NR))
end
@inline function tile_zeros(::Val{W}, ::Val{R}, ::Val{NR},
                            ::Type{Complex{F}}) where {W,R,NR,F}
    zs = tile_zeros(Val(W), Val(R), Val(NR), F)
    return (zs, zs)
end

# Step `p`: column `p` of `A`, then each column of the tile with its element
# of row `p` of `B`.
@inline function gemm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, ::TileProduct, accs::Tuple,
                                a::Panel{T}, b, p::Int,
                                rows::Union{Nothing,Int}) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    as = ntuple(@inline(r -> panel_column(V, a, (r - 1) * W + 1, p,
                                          vector_rows(rows, Val(R), r, W))), Val(R))
    return ntuple(@inline(j -> gemm_tile_column(accs[j], as, V(b[p, j]))), Val(NR))
end
@inline gemm_tile_column(acc::Tuple, as::Tuple, bj::Vec) =
    map(@inline((s, ar) -> fma(ar, bj, s)), acc, as)

# A complex step: the parts of column `p` of `A`, and the broadcast parts of
# each element of row `p` of `B`.
@inline function gemm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                accs::Tuple, a::Union{Panel{Complex{F}},SplitPanel{F}}, b,
                                p::Int, rows::Union{Nothing,Int}) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    as = ntuple(@inline(r -> panel_parts(V, a, (r - 1) * W + 1, p,
                                         vector_rows(rows, Val(R), r, W))), Val(R))
    cols = ntuple(@inline(j -> begin
                              u = b[p, j]
                              gemm_tile_column(form, res[j], ims[j], as, V(real(u)),
                                               V(imag(u)))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
end
@inline function gemm_tile_column(form::TileProduct, res::Tuple, ims::Tuple, as::Tuple,
                                  ur::V, ui::V) where {V<:Vec}
    parts = map(@inline((sr, si, v) -> tile_fma(form, sr, si, v[1], v[2], ur, ui)), res,
                ims, as)
    return (map(first, parts), map(last, parts))
end

# `s + x*y` for the vector operand `v` and the broadcast operand `u`, with
# `x = v` and `y = u`, or the converse with `SWAP`, each conjugated as the form
# states: the operations of `fma_dot(s, x, y)`. A conjugation negates the
# imaginary part of its operand, and so the products that contain it; the
# negation is exact, so the products are those of the reference kernel,
# which conjugates before the product.
@inline function tile_fma(::TileProduct{CV,CU,SWAP}, sr::V, si::V, vr::V, vi::V, ur::V,
                          ui::V) where {CV,CU,SWAP,V<:Vec}
    sr = signed_fma(Val(CV == CU), vi, ui, fma(vr, ur, sr))
    if SWAP
        si = signed_fma(Val(CU), vr, ui, signed_fma(Val(CV), vi, ur, si))
    else
        si = signed_fma(Val(CV), vi, ur, signed_fma(Val(CU), vr, ui, si))
    end
    return (sr, si)
end
# `fma(-x, y, s)` with `Val(true)` and `fma(x, y, s)` otherwise.
@inline signed_fma(::Val{N}, x::V, y::V, s::V) where {N,V<:Vec} =
    N ? fma(-x, y, s) : fma(x, y, s)

# `W` elements of column `p` of `A` from row `i` on: one vector load from a
# column, one load per element from a row panel, at the stride of its rows.
# With `rows`, the first `rows` elements of a column and zeros, by a masked
# load, and from a row panel the first `rows` elements and then element
# `rows` again, so that no row after them is read. `gemm!` takes the rows
# after the tiles of whole vectors of a row panel by tiles of halving width
# (`gemm_rows!`); `syrk!` reads a triangle of fewer rows than `W` with
# `rows`.
@inline panel_column(::Type{V}, a::Panel, i::Int, p::Int, ::Nothing) where {V<:Vec} =
    panel_column(V, a, i, p)
@inline panel_column(::Type{Vec{W,T}}, a::ColumnPanel{T}, i::Int, p::Int,
                     rows::Int) where {W,T} =
    vload(Vec{W,T}, pointer(a, i, p), lane_mask(Val(W), rows))
@inline lane_mask(::Val{W}, rows::Int) where {W} =
    Vec{W,Int}(ntuple(identity, Val(W))) <= rows
@inline panel_column(::Type{V}, a::ColumnPanel, i::Int, p::Int) where {V<:Vec} =
    vload(V, pointer(a, i, p))
@inline panel_column(::Type{Vec{W,T}}, a::RowPanel{T}, i::Int, p::Int) where {W,T} =
    Vec{W,T}(ntuple(@inline(l -> unsafe_load(pointer(a, i + l - 1, p))), Val(W)))
@inline panel_column(::Type{Vec{W,T}}, a::RowPanel{T}, i::Int, p::Int,
                     rows::Int) where {W,T} =
    Vec{W,T}(ntuple(@inline(l -> unsafe_load(pointer(a, i + min(l, rows) - 1, p))), Val(W)))

# The real and imaginary parts of `W` complex elements of column `p` of `A`
# from row `i` on: from a column, one vector load of their interleaved parts;
# from a row panel, one load of the two parts of each element, at the stride
# of its rows (`gather_raw`); from a split panel, one vector load of each
# part.
@inline panel_parts(::Type{Vec{W,F}}, a::ColumnPanel{Complex{F}}, i::Int,
                    p::Int) where {W,F} =
    deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, i, p))))
@inline function panel_parts(::Type{Vec{W,F}}, a::RowPanel{Complex{F}}, i::Int,
                             p::Int) where {W,F}
    q = Ptr{F}(pointer(a, i, p))
    step = a.rs * sizeof(Complex{F})
    return deinterleave(concat_tree(ntuple(@inline(l -> vload(Vec{2,F},
                                                               q + (l - 1) * step)),
                                           Val(W))))
end
@inline function panel_parts(::Type{Vec{W,F}}, a::SplitPanel{F}, i::Int, p::Int) where {W,F}
    q = pointer(a, i, p)
    return (vload(Vec{W,F}, q), vload(Vec{W,F}, q + a.mr * sizeof(F)))
end
@inline panel_parts(::Type{V}, a, i::Int, p::Int, ::Nothing) where {V<:Vec} =
    panel_parts(V, a, i, p)
@inline function panel_parts(::Type{Vec{W,F}}, a::RowPanel{Complex{F}}, i::Int, p::Int,
                             rows::Int) where {W,F}
    q = Ptr{F}(pointer(a, i, p))
    step = a.rs * sizeof(Complex{F})
    return deinterleave(concat_tree(ntuple(@inline(l -> vload(Vec{2,F},
                                                               q + (min(l, rows) - 1) *
                                                                   step)), Val(W))))
end
@inline panel_parts(::Type{Vec{W,F}}, a::ColumnPanel{Complex{F}}, i::Int, p::Int,
                    rows::Int) where {W,F} =
    deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, i, p)), lane_mask(Val(2W), 2rows)))
@inline function panel_parts(::Type{Vec{W,F}}, a::SplitPanel{F}, i::Int, p::Int,
                             rows::Int) where {W,F}
    q = pointer(a, i, p)
    mask = lane_mask(Val(W), rows)
    return (vload(Vec{W,F}, q, mask), vload(Vec{W,F}, q + a.mr * sizeof(F), mask))
end

# The store of the tile, column by column (`store_block!`): vector stores
# into a column panel, one store per element into a row panel. The closure of
# the columns is inlined: compiled as a function, it was called once per
# column with the accumulators on the stack, which took 30 ns of every tile on
# a Xeon W-2145, 2.8 times the time of a tile of `kc = 1`. The complex store
# below inlines it for real `α` and `β` only.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::Panel{T}, accs::Tuple,
                         rows) where {W,R,NR,T<:Real} =
    column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
@inline function column_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::Panel{T},
                               accs::Tuple, rows) where {W,R,NR,T<:Real}
    lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
    ntuple(Val(NR)) do j
        @inline
        col = tile_column(c, j)
        ntuple(@inline(r -> store_rows!(lay, Val(W), α, β, col, (r - 1) * W + 1,
                                        vector_rows(column_rows(rows, j), Val(R), r, W), accs[j][r])), Val(R))
        return nothing
    end
    return nothing
end

# The store of a vector of the tile (`store_block!`), and with `rows` of its
# first `rows` elements only: by a masked load and store into a column, one
# element at a time with the operations of the lanes otherwise.
@inline store_rows!(lay::Layout, ::Val{W}, α, β, y, i::Int, ::Nothing, acc::Vec) where {W} =
    store_block!(lay, Val(W), α, β, y, i, acc)
@inline store_rows!(lay::Layout, ::Val{W}, α, β, y, i::Int, ::Nothing, sr::Vec,
                    si::Vec) where {W} = store_block!(lay, Val(W), α, β, y, i, sr, si)
@inline function store_rows!(::UnitStride, ::Val{W}, α::Real, β::Real, y, i::Int,
                             rows::Int, acc::Vec{W,T}) where {W,T}
    V = Vec{W,T}
    mask = lane_mask(Val(W), rows)
    q = pointer(y, i)
    t = iszero(β) ? V(-zero(T)) : V(β) * vload(V, q, mask)
    vstore(fma(V(α), acc, t), q, mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Real, β::Real, y, i::Int, rows::Int,
                             acc::Vec{W,T}) where {W,T}
    for l in 1:rows
        t = iszero(β) ? -zero(T) : β * y[i + l - 1]
        y[i + l - 1] = fma(α, acc[l], t)
    end
    return nothing
end
@inline function store_rows!(::UnitStride, ::Val{W}, α::Number, β::Number, y, i::Int,
                             rows::Int, sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    V = Vec{W,R}
    mask = lane_mask(Val(2W), 2rows)
    q = Ptr{R}(pointer(y, i))
    if iszero(β)
        tr = ti = V(-zero(R))
    else
        tr, ti = split_scale(β, deinterleave(vload(Vec{2W,R}, q, mask))...)
    end
    vstore(interleave(split_axpy(α, sr, si, tr, ti)...), q, mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                             rows::Int, sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    for l in 1:rows
        t = iszero(β) ? complex(-zero(R), -zero(R)) : scale(β, y[i + l - 1])
        y[i + l - 1] = fma_axpy(α, complex(sr[l], si[l]), t)
    end
    return nothing
end
# The store of the lanes `first, ..., last` of a vector: into a column by a
# masked load and store, into a row one element at a time
# (`gemm_tile_lanes!`).
@inline function store_rows!(::UnitStride, ::Val{W}, α::Real, β::Real, y, i::Int,
                             (first, last)::Tuple{Int,Int}, acc::Vec{W,T}) where {W,T}
    V = Vec{W,T}
    mask = lane_range(Val(W), first, last)
    q = pointer(y, i)
    t = iszero(β) ? V(-zero(T)) : V(β) * vload(V, q, mask)
    vstore(fma(V(α), acc, t), q, mask)
    return nothing
end
@inline function store_rows!(::UnitStride, ::Val{W}, α::Number, β::Number, y, i::Int,
                             (first, last)::Tuple{Int,Int}, sr::Vec{W,R},
                             si::Vec{W,R}) where {W,R}
    V = Vec{W,R}
    mask = lane_range(Val(2W), 2first - 1, 2last)
    q = Ptr{R}(pointer(y, i))
    if iszero(β)
        tr = ti = V(-zero(R))
    else
        tr, ti = split_scale(β, deinterleave(vload(Vec{2W,R}, q, mask))...)
    end
    vstore(interleave(split_axpy(α, sr, si, tr, ti)...), q, mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Real, β::Real, y, i::Int,
                             (first, last)::Tuple{Int,Int}, acc::Vec{W,T}) where {W,T}
    for l in first:last
        t = iszero(β) ? -zero(T) : β * y[i + l - 1]
        y[i + l - 1] = fma(α, acc[l], t)
    end
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                             (first, last)::Tuple{Int,Int}, sr::Vec{W,R},
                             si::Vec{W,R}) where {W,R}
    for l in first:last
        t = iszero(β) ? complex(-zero(R), -zero(R)) : scale(β, y[i + l - 1])
        y[i + l - 1] = fma_axpy(α, complex(sr[l], si[l]), t)
    end
    return nothing
end
@inline function lane_range(::Val{W}, first::Int, last::Int) where {W}
    l = Vec{W,Int}(ntuple(identity, Val(W)))
    return (l >= first) & (l <= last)
end

@inline tile_column(c::ColumnPanel{T}, j::Int) where {T} = Contiguous{T}(pointer(c, 1, j))
@inline tile_column(c::RowPanel{T}, j::Int) where {T} = Strided{T}(pointer(c, 1, j), c.rs)

# The store into a row panel, the rows of `C` of the form `transpose(C) = B*A`
# of `gemm!`: the NR elements of a row of the tile are contiguous, so a
# transpose of blocks of P × P lanes in registers (`transpose_square`), with
# P = min(W, nextpow2(NR)), gives each row as vectors of P elements, which
# `store_masked!` stores under a mask of the elements of the row that `rows`
# keeps. Each element receives the operations of `store_rows!`, so the bits
# are those of the store of one element at a time, which took 2 to 3.8 times
# as long per tile on a Xeon W-2145.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::RowPanel{T},
                         accs::Tuple, rows) where {W,R,NR,T<:Real} =
    row_store!(Val(W), Val(R), Val(NR), transposed_lanes(Val(W), Val(NR)), α, β, c, accs,
               rows)
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                         c::RowPanel{<:Complex}, accs::Tuple, rows) where {W,R,NR} =
    row_store!(Val(W), Val(R), Val(NR), transposed_lanes(Val(W), Val(NR)), α, β, c, accs,
               rows)
# The store of one element at a time where the transpose costs more than it
# saves: rows of parts of fewer than 32 bytes, P sizeof(real(T)) < 32, which
# the tiles of fewer columns than `NR` of products with few rows of `C` have;
# a complex tile of P < 8 that splits its vectors, P < W; and fewer than P / 2
# rows or columns to store, of products with few columns of `C` and of the
# last tile of a row, which stores the columns after the groups. On a Xeon
# W-2145 the transposed store took 2.5 to 5 times as long with rows of 4 to
# 16 bytes and 0.35 to 0.8 of the time with 32 and 64, 1.6 times as long for
# ComplexF64 with P = 4 of W = 8, and up to 1.35 times as long with 1 to 3
# rows of Float64 and 1.18 with one column stored.
@inline function row_store!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, α, β, c::RowPanel{T},
                            accs::Tuple, rows) where {W,R,NR,P,T}
    if P * sizeof(real(T)) < 32 || (T <: Complex && P < W && P < 8) ||
       2last_row(rows, R * W) < P || 2stored_columns(rows, NR) < P
        column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
    else
        transposed_store!(Val(W), Val(R), Val(NR), Val(P), α, β, c, accs, rows)
    end
    return nothing
end
@inline transposed_lanes(::Val{W}, ::Val{NR}) where {W,NR} =
    Val(min(W, NR <= 1 ? 1 : NR <= 2 ? 2 : NR <= 4 ? 4 : NR <= 8 ? 8 : NR <= 16 ? 16 :
                       NR <= 32 ? 32 : 64))

@inline transposed_store!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, α, β, c::RowPanel{T},
                          accs::Tuple, rows) where {W,R,NR,P,T<:Real} =
    transposed_blocks!(Val(W), Val(R), Val(NR), Val(P), Val(1), α, β, c, rows,
                       (j, r) -> accs[j][r],
                       (j, r, q) -> vector_lanes(accs[j][r], Val(P), q), zero(Vec{P,T}))
# A complex type with real `α` and `β`, whose operations are those of each
# part: the parts of each column interleaved, and blocks of P × P elements of
# two lanes transposed. With a complex `α` or `β`, the operations combine the
# parts, and the store of `Panel{<:Complex}` stores one element at a time:
# transposed by parts and split again for each row, the store took up to 1.13
# times as long.
@inline transposed_store!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, α::Real, β::Real,
                          c::RowPanel{Complex{F}}, (res, ims)::Tuple,
                          rows) where {W,R,NR,P,F} =
    transposed_blocks!(Val(W), Val(R), Val(NR), Val(P), Val(2), α, β, c, rows,
                       (j, r) -> (res[j][r], ims[j][r]),
                       (j, r, q) -> interleave(vector_lanes(res[j][r], Val(P), q),
                                               vector_lanes(ims[j][r], Val(P), q)),
                       zero(Vec{2P,F}))

# The rows of the tile in pieces of P: piece q of vector r, rows t0 + 1, ...,
# t0 + P, as the rows of blocks of P columns, block b holding the columns
# (b - 1) P + 1, ..., b P, `piece(j, r, q)` of each and `padding` after NR,
# for elements of D lanes. Only the rows up to the last that `rows` keeps are
# stored, and fewer than P / 2 of them one element at a time
# (`element_rows!`): a transpose costs about as much, and with 1 to 4 columns
# of `C` (rows of the tile), the transposed store took up to 1.5 times as
# long as one element at a time on a Xeon W-2145.
@inline function transposed_blocks!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, ::Val{D}, α, β,
                                    c::RowPanel, rows, column::C, piece::Q,
                                    padding) where {W,R,NR,P,D,C,Q}
    RW = R * W
    last = last_row(rows, RW)
    ntuple(Val(R)) do r
        @inline
        ntuple(Val(W ÷ P)) do q
            @inline
            t0 = (r - 1) * W + (q - 1) * P
            count = min(last - t0, P)
            if 2count >= P
                ntuple(Val(cld(NR, P))) do b
                    @inline
                    block = ntuple(Val(P)) do l
                        @inline
                        j = (b - 1) * P + l
                        j <= NR ? piece(j, r, q) : padding
                    end
                    transposed_rows!(Val(P), Val(NR), Val(D), α, β, c, rows, RW, t0, b,
                                     count, transpose_square(Val(P), Val(D), block))
                    return nothing
                end
            elseif count > 0
                element_rows!(Val(NR), α, β, c, rows, RW, t0, count, (q - 1) * P,
                              j -> column(j, r))
            end
            return nothing
        end
    end
    return nothing
end

# The number of columns of the tile that `rows` stores.
@inline stored_columns(::Union{Nothing,Int}, NR::Int) = NR
@inline stored_columns(lanes::Tuple, NR::Int) = count(((f, l),) -> f <= l, lanes)

# The last row of the tile that `rows` keeps.
@inline last_row(::Nothing, RW::Int) = RW
@inline last_row(rows::Int, RW::Int) = rows
@inline last_row(lanes::Tuple, RW::Int) = mapreduce(last, max, lanes)

# Rows t0 + 1, ..., t0 + count of the tile, one element at a time with the
# operations of `store_rows!`: element (t, j) is lane `lane0 + t - t0` of
# `column(j)`, a vector or the vectors of the parts.
@inline function element_rows!(::Val{NR}, α, β, c::RowPanel, rows, RW::Int, t0::Int,
                               count::Int, lane0::Int, column::C) where {NR,C}
    for l in 1:count
        t = t0 + l
        ntuple(Val(NR)) do j
            @inline
            first, last = row_bounds(rows, j, RW)
            first <= t <= last && element_store!(α, β, pointer(c, t, j), column(j), lane0 + l)
            return nothing
        end
    end
    return nothing
end
@inline function element_store!(α::T, β::T, p::Ptr{T}, v::Vec, l::Int) where {T<:Real}
    t = iszero(β) ? -zero(T) : β * unsafe_load(p)
    unsafe_store!(p, fma(α, v[l], t))
    return nothing
end
@inline function element_store!(α::F, β::F, p::Ptr{Complex{F}}, (sr, si)::Tuple,
                                l::Int) where {F}
    t = iszero(β) ? complex(-zero(F), -zero(F)) : scale(β, unsafe_load(p))
    unsafe_store!(p, fma_axpy(α, complex(sr[l], si[l]), t))
    return nothing
end

# Lanes (q - 1) P + 1, ..., q P of `v`.
@inline vector_lanes(v::Vec{W}, ::Val{W}, q::Int) where {W} = v
@generated function vector_lanes(v::Vec{W,T}, ::Val{P}, q::Int) where {W,T,P}
    branches = [:(q == $q && return shufflevector(v, Val($(Tuple((q - 1) * P .+ (0:(P - 1)))))))
                for q in 1:(W ÷ P)]
    return quote
        $(Expr(:meta, :inline))
        $(branches...)
        return zero(Vec{P,T})
    end
end

# Rows t0 + 1, ..., t0 + count of the tile in the columns of block b, from the
# transposed block `rows_b` of elements of D lanes, under the mask of the
# elements that `rows` keeps: element l of row t for column j = (b - 1) P + l
# <= NR and t in `row_bounds(rows, j, RW)`.
@inline function transposed_rows!(::Val{P}, ::Val{NR}, ::Val{D}, α, β, c::RowPanel, rows,
                                  RW::Int, t0::Int, b::Int, count::Int,
                                  rows_b::Tuple) where {P,NR,D}
    bounds = ntuple(Val(P)) do l
        @inline
        j = (b - 1) * P + l
        j <= NR ? row_bounds(rows, j, RW) : (1, 0)
    end
    first = Vec{D * P,Int}(ntuple(l -> bounds[cld(l, D)][1], Val(D * P)))
    last = Vec{D * P,Int}(ntuple(l -> bounds[cld(l, D)][2], Val(D * P)))
    ntuple(Val(P)) do l
        @inline
        l <= count || return nothing
        t = t0 + l
        store_masked!(α, β, pointer(c, t, (b - 1) * P + 1), (first <= t) & (t <= last),
                      rows_b[l])
        return nothing
    end
    return nothing
end
@inline row_bounds(::Nothing, j::Int, RW::Int) = (1, RW)
@inline row_bounds(rows::Int, j::Int, RW::Int) = (1, rows)
@inline row_bounds(lanes::Tuple, j::Int, RW::Int) = lanes[j]

# The operations of `store_rows!` on the lanes of `mask`, which are contiguous
# elements at `p`.
@inline function store_masked!(α::T, β::T, p::Ptr{T}, mask::Vec{P,Bool},
                               acc::Vec{P,T}) where {P,T<:Real}
    V = Vec{P,T}
    t = iszero(β) ? V(-zero(T)) : V(β) * vload(V, p, mask)
    vstore(fma(V(α), acc, t), p, mask)
    return nothing
end
@inline store_masked!(α::F, β::F, p::Ptr{Complex{F}}, mask::Vec{N,Bool},
                       v::Vec{N,F}) where {N,F} = store_masked!(α, β, Ptr{F}(p), mask, v)

# The complex store, with the store of the kind of `α` and of `β` chosen once
# for the tile, and then by column as the real one (`store_block!`). Each of
# the four stores is straight-line code; with the branches in the store of
# each vector, the code of the tile doubled, and so did its time with
# `kc = 16`.
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::ScalarParts,
                                  β::ScalarParts, c::Panel{<:Complex}, accs::Tuple,
                                  rows) where {W,R,NR}
    if α.complex
        gemm_tile_store!(Val(W), Val(R), Val(NR), complex(α.re, α.im), β, c, accs, rows)
    else
        gemm_tile_store!(Val(W), Val(R), Val(NR), α.re, β, c, accs, rows)
    end
    return nothing
end
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Number, β::ScalarParts,
                                  c::Panel{<:Complex}, accs::Tuple,
                                  rows) where {W,R,NR}
    if β.complex
        gemm_tile_store!(Val(W), Val(R), Val(NR), α, complex(β.re, β.im), c, accs, rows)
    else
        gemm_tile_store!(Val(W), Val(R), Val(NR), α, β.re, c, accs, rows)
    end
    return nothing
end
# With real `α` and `β`, the closure of the columns is inlined, as for a real
# type; with a complex one, it is a call per column. With calls, complex
# products of `k = 1` took up to 1.7 times as long on a Xeon W-2145; inlined
# for all four kinds of scalars, the store added 6.9 MB to the package image
# of 56 MB, and for the real kind only, 2.7 MB.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                         c::Panel{<:Complex}, accs::Tuple, rows) where {W,R,NR} =
    column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
@inline function column_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                               c::Panel{<:Complex}, accs::Tuple, rows) where {W,R,NR}
    res, ims = accs
    lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
    ntuple(Val(NR)) do j
        @inline
        col = tile_column(c, j)
        ntuple(@inline(r -> store_rows!(lay, Val(W), α, β, col, (r - 1) * W + 1,
                                        vector_rows(column_rows(rows, j), Val(R), r, W), res[j][r], ims[j][r])),
               Val(R))
        return nothing
    end
    return nothing
end
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Number, β::Number,
                                  c::Panel{<:Complex}, accs::Tuple,
                                  rows) where {W,R,NR}
    res, ims = accs
    lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
    ntuple(Val(NR)) do j
        col = tile_column(c, j)
        ntuple(@inline(r -> store_rows!(lay, Val(W), α, β, col, (r - 1) * W + 1,
                                        vector_rows(column_rows(rows, j), Val(R), r, W), res[j][r], ims[j][r])),
               Val(R))
        return nothing
    end
    return nothing
end
