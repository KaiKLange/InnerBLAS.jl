# The register tile of the matrix product (doc/design.md, section 6):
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
# vectors without spills in the 16 registers of AVX2. With AVX-512 code it
# leaves arithmetic throughput unused, which the tiles of 24 accumulators of
# the `:avx512` profile recover.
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
# with AVX2 are those of the real budget tile. With AVX-512 code that tile
# leaves most of the arithmetic throughput unused; the tiles of 64-byte
# vectors of parts with 16 to 24 accumulators of the `:avx512` profile
# recover it.
#
# The register type of the tile is the element type of its panels, which is
# the compute type: a packed micro-panel holds the compute representation
# (the packed workspace size queries), and the unpacked drivers read their operands in
# the element type of the arrays. The stores into `C` convert the lanes to
# its element type when that differs from the register type (`lanes`), and
# the loaders of `finish` convert the loaded lanes to the register type.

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
larger than hardware register files and bound generated-code size. Tuple
operations are explicitly unrolled. `KU` does not change the row-block path,
whose inner grouping is set by the row panel's `KB`.
"""
struct RegisterTile{W,R,NR,KU}
    function RegisterTile{W,R,NR,KU}() where {W,R,NR,KU}
        check_tile_parameters(:RegisterTile, W, R, NR, KU)
        return new{W,R,NR,KU}()
    end
end

function check_tile_parameters(algorithm::Symbol, W, R, NR, KU)
    # Divisions, not products: a product of large parameters wraps.
    (W isa Int && ispow2(W) && W <= MAX_VECTOR_LANES && R isa Int && R >= 1 &&
     R <= MAX_ITERATION_LANES ÷ W && NR isa Int && NR >= 1 && NR <= 64 ÷ R &&
     KU isa Int && 1 <= KU <= 8) || throw_tile_parameters(algorithm, W, R, NR, KU)
    return nothing
end

@noinline throw_tile_parameters(algorithm::Symbol, W, R, NR, KU) =
    throw(ArgumentError("$algorithm{W,R,NR,KU} needs Int parameters: W a power of " *
                        "two in 1:$MAX_VECTOR_LANES, R*W <= $MAX_ITERATION_LANES, " *
                        "R >= 1, NR >= 1, R*NR <= 64 and KU in 1:8; got W = $W, " *
                        "R = $R, NR = $NR, KU = $KU"))

"""
    gemm_tile!(tile::RegisterTile{W,R,NR}, form::TileProduct, kc, α, a, b, β, c)

Overwrite the `R W × NR` tile at `c` with `α*A*B + β*C`, where `A` is the
`R W × kc` panel at `a` and `B` the `kc × NR` panel at `b`, in the order of
`gemm_tile_reference!`. Operands use `ColumnPanel` or `RowPanel`; complex
`a` may also be a `SplitPanel`. Row-panel A uses transposed register blocks
when its `KB`, shape and type permit them, and scalar lane loads otherwise.
Row-panel C uses register transposes and masked row stores where supported,
with elementwise stores as a fallback; `C` may also be a `ColumnAddress` of
any strides, stored one element at a time (`OutputPanel`).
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
                              c::OutputPanel{<:Real}) where {W,R,NR,KU,T<:Union{Float32,Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, nothing)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, nothing)
    return nothing
end
@noinline function gemm_tile!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                              α::ScalarParts{F}, a::Union{Panel{T},SplitPanel{F}},
                              b::Panel{T}, β::ScalarParts{F},
                              c::OutputPanel{<:Complex}) where {W,R,NR,KU,F,T<:Complex{F}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, nothing)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, nothing)
    return nothing
end

"""
    gemm_tile_edge!(tile::RegisterTile{W,R,NR}, form, kc, α, a, b, β, c, rows)

`gemm_tile!` for the first `rows` rows of a tile, `(R - 1) W < rows <= R W`,
with `A` by columns (a `ColumnPanel` or a `SplitPanel`): the loads of the
columns of `A` and the stores of `C` cover only those rows, by masks in the
last vector. Row-panel C uses transposed masked stores where supported and
elementwise stores otherwise, so that
nothing after them is read or written. Each of the `rows` elements receives
the operations of `gemm_tile!`, so the bits are the same. One such tile of
`cld(rows, W)` vectors covers the rows after the last tile of `R` vectors,
where tiles of fewer vectors and of halving width need a pass over `B` each.
"""
@noinline function gemm_tile_edge!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                   α::T, a::ColumnLike{T}, b::Panel{T}, β::T, c::OutputPanel{<:Real},
                                   rows::Int) where {W,R,NR,KU,T<:Union{Float32,Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
    return nothing
end
@noinline function gemm_tile_edge!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                   α::ScalarParts{F},
                                   a::Union{ColumnLike{T},SplitPanel{F}}, b::Panel{T},
                                   β::ScalarParts{F}, c::OutputPanel{<:Complex}, rows::Int) where {W,R,NR,KU,F,T<:Complex{F}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows)
    return nothing
end

"""
    gemm_tile_lanes!(tile::RegisterTile{W,R,NR}, form, kc, α, a, b, β, c, lanes[, rows])

`gemm_tile!` that stores, in column `q` of the tile, only its rows
`lanes[q][1], ..., lanes[q][2]`, counted over its `R` vectors, by masks; an
empty range stores nothing in that column, and on x86-64 the store into
columns with unit stride executes no load and no store at the addresses of
the columns after the last column whose range is not empty, which can lie
outside `C` (`skips_dead_columns`). All `R W` rows of `A` and `NR`
columns of `B` are read, or with `rows`, `(R - 1) W < rows <= R W`, only the
first `rows` rows of `A`: by masked loads of the last vector from a column
panel, and from a row panel by loading row `rows` of a vector again in the
lanes after them. Each stored element receives the operations of
`gemm_tile!`, so the bits are the same.
`gemm!` stores the last columns of `C` with it from a tile that reads the
zeros of a partial micro-panel, and `syrk!`
the diagonal blocks of a triangle, whose columns start or end at different
rows.
"""
@noinline function gemm_tile_lanes!(::RegisterTile{W,R,NR,KU}, form::TileProduct, kc::Int,
                                    α::T, a::Panel{T}, b::Panel{T}, β::T, c::OutputPanel{<:Real},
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
                                    b::Panel{T}, β::ScalarParts{F}, c::OutputPanel{<:Complex},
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
# Whether a store covers an element of column `j` of the tile: a range of
# lanes can be empty.
@inline stores_column(::Union{Nothing,Int}, j::Int) = true
@inline stores_column(lanes::Tuple, j::Int) = lanes[j][1] <= lanes[j][2]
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
    b = broadcast_operand(Val(NR), b)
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

# Cache the column addresses of a real broadcast panel once per tile.
# Each inner step then needs only a scalar offset. Complex panels keep the
# column stride instead, limiting the address state carried by edge tiles.
struct ColumnBroadcasts{T,NR}
    ps::NTuple{NR,Ptr{T}}
end
@inline Base.getindex(b::ColumnBroadcasts{T}, p::Integer, j::Integer) where {T} =
    unsafe_load(b.ps[j], p)
@inline broadcast_operand(::Val{NR}, b::ColumnPanel{T}) where {NR,T<:Real} =
    ColumnBroadcasts{T,NR}(ntuple(@inline(j -> opaque_pointer(pointer(b, 1, j))), Val(NR)))
# The address itself, through an empty assembly statement that the compiler
# cannot see through: otherwise it derives the addresses of the columns from
# one another again, at each step.
@inline function opaque_pointer(p::Ptr{T}) where {T}
    u = Base.llvmcall(("""
        define i64 @entry(i64 %x) #0 {
          %y = call i64 asm "", "=r,0"(i64 %x)
          ret i64 %y
        }
        attributes #0 = { alwaysinline }
        """, "entry"), UInt64, Tuple{UInt64}, UInt64(UInt(p)))
    return Ptr{T}(UInt(u))
end
@inline broadcast_operand(::Val{NR}, b) where {NR} = b

# RowPanel{T,KB} loads H = min(KB,W) consecutive steps from each row and
# transposes H-row groups in registers. The resulting vectors receive the same
# operations in the same order as scalar row loads. A partial row tile repeats
# its last valid row in unused lanes, which are not stored.
#
# Scalar row loads handle fewer than H steps and complex tiles with R > 1,
# vectors of complex elements wider than 64 bytes, or elements of at least 16 bytes.
# These fallbacks limit transpose temporaries and register pressure.
@inline function gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, kc::Int, a::RowPanel{T,KB}, b,
                                      rows::Union{Nothing,Int}) where {W,R,NR,KU,T,KB}
    H = min(KB, W)
    if H == 1 || kc < H ||
       (T <: Complex && (R > 1 || W * sizeof(T) > 64 || sizeof(T) >= 16))
        return step_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, kc, a, b, rows)
    end
    b = broadcast_operand(Val(NR), b)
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
# of the steps. Handling one vector's block at a time bounds the live
# transpose temporaries alongside the accumulators.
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
            block = :(tuple_map(deinterleave, transpose_square(Val($H), Val(2), ($(loads...),))))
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
    return ntuple(@inline(j -> tuple_replace(accs[j], fma(v, V(b[p, j]), accs[j][r]), r)),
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
    return (ntuple(@inline(j -> tuple_replace(res[j], cols[j][1], r)), Val(NR)),
            ntuple(@inline(j -> tuple_replace(ims[j], cols[j][2], r)), Val(NR)))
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
    tuple_map(@inline((s, ar) -> fma(ar, bj, s)), acc, as)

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
    return (tuple_map(first, cols), tuple_map(last, cols))
end
@inline function gemm_tile_column(form::TileProduct, res::Tuple, ims::Tuple, as::Tuple,
                                  ur::V, ui::V) where {V<:Vec}
    parts = tuple_map(@inline((sr, si, v) -> tile_fma(form, sr, si, v[1], v[2], ur, ui)), res,
                ims, as)
    return (tuple_map(first, parts), tuple_map(last, parts))
end

# The order of the loads and stores of a tile with masked vectors on columns
# with unit stride. A masked store covers the bytes of its whole vector,
# which reach into the next columns when the tile ends at the last row, and
# x86-64 does not forward it to a load that overlaps them: stored column by
# column, each column of an update (`β != 0`) waited for the store of the
# column before it (6.4 ns in place of 1.9 ns per column of 12 Float64 rows
# on a Xeon W-2145). The value of a vector, which reads `C` with `β != 0`,
# therefore precedes the stores that can cover its bytes
# (`masked_column_store`). The masked vector of a tile of several vectors
# ends in the first vector of the next column: the stores of a column
# follow the values of the next one. A masked vector of a tile of one
# vector can cover several columns: every value precedes the first store.
# A complex tile of several vectors keeps the order of the columns: with
# the values of two columns the tile of 2 vectors of 8 ComplexF64 elements
# by 6 columns no longer fits 32 registers. So does the store with a
# complex scalar, whose column stores are calls: values held across them
# would pass through memory. Other architectures keep the order of the
# columns, which is not measured there. `parts` states a complex tile,
# whose accumulators are vectors of real and of imaginary parts.
orders_masked_stores(R::Int, parts::Bool) = Sys.ARCH === :x86_64 && (R == 1 || !parts)
# Whether a store by ranges of lanes into columns with unit stride executes
# no load and no store at the addresses of the columns after the last column
# whose range is not empty. A tile that pads the last columns of `C` has
# such columns after the last column of `C`, and their addresses lie outside
# `C`. A masked load or store without a lane reads and writes nothing and
# raises nothing, but on x86-64 it takes 11 to 13 ns on a Xeon W-2145 when no
# memory backs the page at its address or the page is inaccessible, and 5 to
# 6 ns when the page is marked free (`MADV_FREE`), against 0.3 to 1.1 ns
# otherwise. The store then tests the last column of the tile: if it has
# lanes, the store is the one that executes every column, whose columns
# without lanes lie inside `C` (the columns before a diagonal block); if
# not, a second store ends at the last column with lanes
# (`padded_column_store`). With the tests of the second store in the one
# store of a tile, rank-k products of small orders take longer: most of
# their tiles have lanes in the last column. A skipped column stores
# nothing, so the bits do not depend on the choice.
# Other architectures keep the masked operations of every column: LLVM
# expands them into a test per lane there, and the choice is not measured.
skips_dead_columns(arch::Symbol=Sys.ARCH) = arch === :x86_64
# The values and the stores of the columns of a tile by masked vectors: the
# elements and their operations are those of `store_rows!`.
function masked_column_statements(W::Int, R::Int, NR::Int, parts::Bool)
    values, stores = Expr[], Expr[]
    for j in 1:NR
        finishes, puts = Expr[], Expr[]
        for r in 1:R
            v = Symbol(:v_, j, :_, r)
            acc = parts ? (:(accs[1][$j][$r]), :(accs[2][$j][$r])) : (:(accs[$j][$r]),)
            place = (:(tile_column(c, $j)), (r - 1) * W + 1,
                     :(vector_rows(column_rows(rows, $j), Val(R), $r, W)))
            push!(finishes, :($v = finish_rows(Val(W), α, β, $(place...), $(acc...))))
            push!(puts, :(put_rows!(Val(W), $(place...), $v)))
        end
        push!(values, Expr(:block, finishes...))
        push!(stores, Expr(:block, puts...))
    end
    return values, stores
end
# The statements of `column_store!` in the order of `orders_masked_stores`.
# With `skip`, the statements end at the last column whose range of lanes is
# not empty (`padded_column_store`).
function masked_column_store(W::Int, R::Int, NR::Int, parts::Bool, skip::Bool)
    values, stores = masked_column_statements(W, R, NR, parts)
    skip && return padded_column_store(values, stores, R > 1)
    body = Expr[]
    if R == 1
        append!(body, values, stores)
    else
        for j in 1:NR
            push!(body, values[j])
            j > 1 && push!(body, stores[j - 1])
        end
        push!(body, stores[NR])
    end
    return Expr(:block, body...)
end
# The statements of `masked_column_store` that execute the columns up to the
# last one with lanes, in the order of the statements of every column, and
# nothing for the columns after it. `tail_j` states that column `j` or a
# later one has lanes (`stores_column`). The test of `tail_j` precedes the
# values of column `j`, and each of its two branches holds the stores that
# are due there: with `lagged` the stores of the column before, and without
# it, after the last value, the stores of every column. A store thus follows
# the values of its column on one path and uses their masks. With one test
# before the values of a column and another before its stores, the masks
# are computed twice, which costs 3 to 10% of a Float32 product of 16 or 17
# columns by the tile of 4 vectors of 16 lanes on a Xeon W-2145.
function padded_column_store(values::Vector{Expr}, stores::Vector{Expr}, lagged::Bool)
    NR = length(values)
    tail(j) = Symbol(:tail_, j)
    tails = Expr[:($(tail(NR)) = stores_column(rows, $NR))]
    for j in (NR - 1):-1:1
        push!(tails, :($(tail(j)) = stores_column(rows, $j) | $(tail(j + 1))))
    end
    # The statements after the values of the columns before `j`.
    function rest(j::Int)
        due = lagged ? stores[max(j - 1, 1):(j - 1)] : stores[1:(j - 1)]
        j > NR && return Expr(:block, due...)
        after = lagged ? due : Expr[]
        return Expr(:if, tail(j), Expr(:block, values[j], after..., rest(j + 1)),
                    Expr(:block, due...))
    end
    return Expr(:block, tails..., rest(1))
end
# The statements of `column_store!` column by column, each vector by
# `store_rows!`. With `skip`, a column whose range of lanes is empty
# executes nothing.
function column_store_body(W::Int, R::Int, NR::Int, parts::Bool, skip::Bool)
    columns = map(1:NR) do j
        stores = map(1:R) do r
            acc = parts ? (:(accs[1][$j][$r]), :(accs[2][$j][$r])) : (:(accs[$j][$r]),)
            :(store_rows!(lay, Val(W), α, β, tile_column(c, $j), $((r - 1) * W + 1),
                          vector_rows(column_rows(rows, $j), Val(R), $r, W), $(acc...)))
        end
        skip ? Expr(:if, :(stores_column(rows, $j)), Expr(:block, stores...)) :
        Expr(:block, stores...)
    end
    return quote
        lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
        $(columns...)
    end
end
# The statements of the store of a tile into the panel type `c` for the type
# `rows`: by masked vectors in the order of `orders_masked_stores` or column
# by column.
store_statements(W::Int, R::Int, NR::Int, parts::Bool, c::Type, rows::Type, skip::Bool) =
    c <: ColumnPanel && !(rows <: Nothing) && orders_masked_stores(R, parts) ?
    masked_column_store(W, R, NR, parts, skip) : column_store_body(W, R, NR, parts, skip)
# The body of `column_store!`. With `skips`, a store by ranges of lanes into
# columns with unit stride whose last column has no lanes is the store that
# executes nothing for the columns without lanes after the last column with
# lanes.
function column_store_code(W::Int, R::Int, NR::Int, parts::Bool, c::Type, rows::Type,
                           skips::Bool)
    body = store_statements(W, R, NR, parts, c, rows, false)
    if skips && c <: ColumnPanel && rows <: Tuple
        body = quote
            if stores_column(rows, $NR)
                $body
            else
                $(store_statements(W, R, NR, parts, c, rows, true))
            end
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $body
        return nothing
    end
end
# The two steps of `store_rows!` on a column with unit stride: the value of
# a vector, of its first `rows` elements or of its lanes `first, ..., last`
# (`finish_rows`), and its store (`put_rows!`).
@inline row_mask(::Val{N}, ::Val{D}, rows::Int) where {N,D} = lane_mask(Val(N), D * rows)
@inline row_mask(::Val{N}, ::Val{D}, (first, last)::Tuple{Int,Int}) where {N,D} =
    lane_range(Val(N), D * (first - 1) + 1, D * last)
@inline finish_rows(::Val{W}, α::Real, β::Real, y, i::Int, rows, acc::Vec{W}) where {W} =
    finish(α, β, acc, MaskedLoad(pointer(y, i), row_mask(Val(W), Val(1), rows)))
@inline function put_rows!(::Val{W}, y, i::Int, rows, v::Vec{W}) where {W}
    store_lanes(v, pointer(y, i), row_mask(Val(W), Val(1), rows))
    return nothing
end
@inline function finish_rows(::Val{W}, α::Real, β::Real, y, i::Int, rows, sr::Vec{W},
                             si::Vec{W}) where {W}
    q = Ptr{real(eltype(y))}(pointer(y, i))
    return finish(α, β, (sr, si), MaskedLoad(q, row_mask(Val(2W), Val(2), rows)))
end
@inline function put_rows!(::Val{W}, y, i::Int, rows, parts::Tuple{Vec{W},Vec{W}}) where {W}
    Rs = real(eltype(y))
    vstore(lanes(Vec{2W,Rs}, interleave(parts...)), Ptr{Rs}(pointer(y, i)),
           row_mask(Val(2W), Val(2), rows))
    return nothing
end

# Store the tile column by column with fixed indices to limit inference
# through tuple closures. Keep real-scalar stores inline so accumulators stay
# in registers; complex scalars use column calls to limit code duplication.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T,
                         c::Union{ColumnPanel{<:Real},ColumnAddress{<:Real}}, accs::Tuple,
                         rows) where {W,R,NR,T<:Real} =
    column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows, Val(skips_dead_columns()))
# The store of the tile by columns (`column_store_code`). `S` states whether
# a store by ranges of lanes into columns with unit stride skips the columns
# without lanes of a tile whose last column has none (`skips_dead_columns`);
# it is an argument so that both stores can run on every architecture.
@generated function column_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::OutputPanel{<:Real},
                               accs::Tuple, rows, ::Val{S}) where {W,R,NR,T<:Real,S}
    return column_store_code(W, R, NR, false, c, rows, S)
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
    mask = lane_mask(Val(W), rows)
    q = pointer(y, i)
    store_lanes(finish(α, β, acc, MaskedLoad(q, mask)), q, mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Real, β::Real, y, i::Int, rows::Int,
                             acc::Vec{W,T}) where {W,T}
    for l in 1:rows
        y[i + l - 1] = finish(α, β, acc[l], ElementLoad(y, i + l - 1))
    end
    return nothing
end
@inline function store_rows!(::UnitStride, ::Val{W}, α::Number, β::Number, y, i::Int,
                             rows::Int, sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    mask = lane_mask(Val(2W), 2rows)
    Rs = real(eltype(y))
    q = Ptr{Rs}(pointer(y, i))
    vstore(lanes(Vec{2W,Rs}, interleave(finish(α, β, (sr, si), MaskedLoad(q, mask))...)), q,
           mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                             rows::Int, sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    for l in 1:rows
        y[i + l - 1] = finish(α, β, complex(sr[l], si[l]), ElementLoad(y, i + l - 1))
    end
    return nothing
end
# The store of the lanes `first, ..., last` of a vector: into a column by a
# masked load and store, into a row one element at a time
# (`gemm_tile_lanes!`).
@inline function store_rows!(::UnitStride, ::Val{W}, α::Real, β::Real, y, i::Int,
                             (first, last)::Tuple{Int,Int}, acc::Vec{W,T}) where {W,T}
    mask = lane_range(Val(W), first, last)
    q = pointer(y, i)
    store_lanes(finish(α, β, acc, MaskedLoad(q, mask)), q, mask)
    return nothing
end
@inline function store_rows!(::UnitStride, ::Val{W}, α::Number, β::Number, y, i::Int,
                             (first, last)::Tuple{Int,Int}, sr::Vec{W,R},
                             si::Vec{W,R}) where {W,R}
    mask = lane_range(Val(2W), 2first - 1, 2last)
    Rs = real(eltype(y))
    q = Ptr{Rs}(pointer(y, i))
    vstore(lanes(Vec{2W,Rs}, interleave(finish(α, β, (sr, si), MaskedLoad(q, mask))...)), q,
           mask)
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Real, β::Real, y, i::Int,
                             (first, last)::Tuple{Int,Int}, acc::Vec{W,T}) where {W,T}
    for l in first:last
        y[i + l - 1] = finish(α, β, acc[l], ElementLoad(y, i + l - 1))
    end
    return nothing
end
@inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                             (first, last)::Tuple{Int,Int}, sr::Vec{W,R},
                             si::Vec{W,R}) where {W,R}
    for l in first:last
        y[i + l - 1] = finish(α, β, complex(sr[l], si[l]), ElementLoad(y, i + l - 1))
    end
    return nothing
end
@inline function lane_range(::Val{W}, first::Int, last::Int) where {W}
    l = Vec{W,Int}(ntuple(identity, Val(W)))
    return (l >= first) & (l <= last)
end

# Store into rows of C for transpose(C) = B*A. Transpose P × P lane blocks
# in registers, P = min(W,nextpow2(NR)), then store contiguous row vectors
# under the mask selected by rows. Each element keeps store_rows! arithmetic.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::RowPanel{T},
                         accs::Tuple, rows) where {W,R,NR,T<:Real} =
    row_store!(Val(W), Val(R), Val(NR), transposed_lanes(Val(W), Val(NR)), α, β, c, accs,
               rows)
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                         c::RowPanel{<:Complex}, accs::Tuple, rows) where {W,R,NR} =
    row_store!(Val(W), Val(R), Val(NR), transposed_lanes(Val(W), Val(NR)), α, β, c, accs,
               rows)
# Use scalar stores when a register transpose has too little useful work:
# component rows shorter than 32 bytes, complex pieces with P < 8 and P < W,
# or fewer than P/2 rows or columns to store.
@inline function row_store!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, α, β, c::RowPanel{T},
                            accs::Tuple, rows) where {W,R,NR,P,T}
    if P * sizeof(real(T)) < 32 || (T <: Complex && P < W && P < 8) ||
       2last_row(rows, R * W) < P || 2stored_columns(rows, NR) < P
        column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows, Val(false))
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
# For complex data with real alpha and beta, interleave each column's parts
# and transpose P × P blocks of two-lane elements. Complex scalars combine
# the parts and use elementwise stores to avoid extra transpose/split work.
@inline transposed_store!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, α::Real, β::Real,
                          c::RowPanel{Complex{F}}, (res, ims)::Tuple,
                          rows) where {W,R,NR,P,F} =
    transposed_blocks!(Val(W), Val(R), Val(NR), Val(P), Val(2), α, β, c, rows,
                       (j, r) -> (res[j][r], ims[j][r]),
                       (j, r, q) -> interleave(vector_lanes(res[j][r], Val(P), q),
                                               vector_lanes(ims[j][r], Val(P), q)),
                       zero(Vec{2P,F}))

# Select a fixed row group without a closure in generated store code.
struct TileColumn{R,C}
    column::C
end
TileColumn(column::C, ::Val{R}) where {C,R} = TileColumn{R,C}(column)
@inline (c::TileColumn{R})(j) where {R} = c.column(j, R)

# Split the tile into P-row pieces and P-column blocks. piece(j,r,q) supplies
# each D-lane element; padding supplies columns beyond NR. Store only rows
# selected by rows. Fewer than P/2 remaining rows use element_rows! to avoid
# a mostly unused transpose.
# Emit fixed block indices to limit inference through nested tuple closures.
@generated function transposed_blocks!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{P}, ::Val{D}, α, β,
                                       c::RowPanel, rows, column::C, piece::Q,
                                       padding) where {W,R,NR,P,D,C,Q}
    blocks = Expr[]
    for r in 1:R, q in 1:(W ÷ P)
        t0 = (r - 1) * W + (q - 1) * P
        stores = Expr[]
        for b in 1:cld(NR, P)
            pieces = [j <= NR ? :(piece($j, $r, $q)) : :padding
                      for j in ((b - 1) * P + 1):(b * P)]
            block = Expr(:tuple, pieces...)
            push!(stores, :(transposed_rows!(Val(P), Val(NR), Val(D), α, β, c, rows,
                                             $(R * W), $t0, $b, count,
                                             transpose_square(Val(P), Val(D), $block))))
        end
        push!(blocks, quote
            count = min(last - $t0, P)
            if 2count >= P
                $(stores...)
            elseif count > 0
                element_rows!(Val(NR), α, β, c, rows, $(R * W), $t0, count,
                              $((q - 1) * P), TileColumn(column, Val($r)))
            end
        end)
    end
    return quote
        $(Expr(:meta, :inline))
        last = last_row(rows, $(R * W))
        $(blocks...)
        return nothing
    end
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
@inline function element_store!(α::Real, β::Real, p::Ptr{<:Real}, v::Vec, l::Int)
    unsafe_store!(p, finish(α, β, v[l], PointerLoad(p)))
    return nothing
end
@inline function element_store!(α::Real, β::Real, p::Ptr{<:Complex}, (sr, si)::Tuple, l::Int)
    unsafe_store!(p, finish(α, β, complex(sr[l], si[l]), PointerLoad(p)))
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
@inline function store_masked!(α::Real, β::Real, p::Ptr{T}, mask::Vec{P,Bool},
                               acc::Vec{P}) where {P,T<:Real}
    store_lanes(finish(α, β, acc, MaskedLoad(p, mask)), p, mask)
    return nothing
end
@inline store_masked!(α::Real, β::Real, p::Ptr{Complex{R}}, mask::Vec{N,Bool},
                      v::Vec{N}) where {N,R} = store_masked!(α, β, Ptr{R}(p), mask, v)

# The complex store, with the store of the kind of `α` and of `β` chosen once
# for the tile, and then by column as the real one (`store_block!`). Each of
# the four stores is straight-line code; with the branches in the store of
# each vector, the code of the tile doubled, and so did its time with
# `kc = 16`.
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::ScalarParts,
                                  β::ScalarParts, c::OutputPanel{<:Complex}, accs::Tuple,
                                  rows) where {W,R,NR}
    if α.complex
        gemm_tile_store!(Val(W), Val(R), Val(NR), complex(α.re, α.im), β, c, accs, rows)
    else
        gemm_tile_store!(Val(W), Val(R), Val(NR), α.re, β, c, accs, rows)
    end
    return nothing
end
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Number, β::ScalarParts,
                                  c::OutputPanel{<:Complex}, accs::Tuple,
                                  rows) where {W,R,NR}
    if β.complex
        gemm_tile_store!(Val(W), Val(R), Val(NR), α, complex(β.re, β.im), c, accs, rows)
    else
        gemm_tile_store!(Val(W), Val(R), Val(NR), α, β.re, c, accs, rows)
    end
    return nothing
end
# Inline column stores for real alpha and beta. Complex scalars use a call
# per column to limit duplication of the four scalar-kind combinations.
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                         c::OutputPanel{<:Complex}, accs::Tuple, rows) where {W,R,NR} =
    column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows, Val(skips_dead_columns()))
@generated function column_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Real, β::Real,
                               c::OutputPanel{<:Complex}, accs::Tuple, rows,
                               ::Val{S}) where {W,R,NR,S}
    return column_store_code(W, R, NR, true, c, rows, S)
end
@inline gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Number, β::Number,
                         c::OutputPanel{<:Complex}, accs::Tuple, rows) where {W,R,NR} =
    scalar_column_store!(Val(W), Val(R), Val(NR), α, β, c, accs, rows,
                         Val(skips_dead_columns()))
# The store with a complex scalar, by a call per column. With `S`, a store by
# ranges of lanes into columns with unit stride makes no call for a column
# without lanes.
@inline function scalar_column_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::Number, β::Number,
                                      c::OutputPanel{<:Complex}, accs::Tuple, rows,
                                      ::Val{S}) where {W,R,NR,S}
    res, ims = accs
    lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
    # A type, so that the column call of the other stores keeps its code.
    skips = Val(S && c isa ColumnPanel && rows isa Tuple)
    ntuple(Val(NR)) do j
        skips isa Val{true} && !stores_column(rows, j) && return nothing
        col = tile_column(c, j)
        ntuple(@inline(r -> store_rows!(lay, Val(W), α, β, col, (r - 1) * W + 1,
                                        vector_rows(column_rows(rows, j), Val(R), r, W), res[j][r], ims[j][r])),
               Val(R))
        return nothing
    end
    return nothing
end
