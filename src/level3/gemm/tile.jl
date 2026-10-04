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
# tiles of 18 to 24 accumulators reach 0.88-0.94. Real types only.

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
    RowPanel{T}(p, rs)

The address of a matrix with unit-stride rows: element `(i, j)` is at
`p + ((i - 1) rs + (j - 1)) sizeof(T)`. A packed panel of `B`, whose rows of
`NR` elements follow each other, has this layout with `rs = NR`, and so has
`B` given as the transpose of a matrix stored by columns. The caller keeps the
array alive with `GC.@preserve` while the address is used.
"""
struct RowPanel{T}
    p::Ptr{T}
    rs::Int
end
@inline Base.pointer(a::RowPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1)) * sizeof(T)
@inline Base.getindex(a::RowPanel, i::Integer, j::Integer) = unsafe_load(pointer(a, i, j))

const Panel{T} = Union{ColumnPanel{T},RowPanel{T}}

"""
    RegisterTile{W,R,NR,KU}()

The register tile of the matrix product: `R` vectors of `W` lanes by `NR`
columns, `R W × NR` elements in `R NR` vector accumulators, and `KU` steps
of the loop over the inner index per iteration. Every parameter changes the
speed only: each element of the tile receives the same operations in the
same order for every tile (`gemm_tile!`).

`W` is a power of two of at most `MAX_VECTOR_LANES`, `R W` at most
`MAX_ITERATION_LANES`, `R` and `NR` at least 1 with at most 64 accumulators,
and `KU` in `1:8`; other parameters raise an `ArgumentError`. These are
several times the registers of any register file, and keep the tuples of
accumulators short enough for Base to unroll their operations.
"""
struct RegisterTile{W,R,NR,KU}
    function RegisterTile{W,R,NR,KU}() where {W,R,NR,KU}
        (W isa Int && ispow2(W) && W <= MAX_VECTOR_LANES && R isa Int && R >= 1 &&
         R * W <= MAX_ITERATION_LANES && NR isa Int && NR >= 1 && R * NR <= 64 &&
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
    gemm_tile!(tile::RegisterTile{W,R,NR}, kc, α, a, b, β, c)

Overwrite the `R W × NR` tile at `c` with `α*A*B + β*C`, where `A` is the
`R W × kc` panel at `a` and `B` the `kc × NR` panel at `b`, in the order of
`gemm_tile_reference!`. Each of `a`, `b` and `c` is a `ColumnPanel` or a
`RowPanel`: a column of `A` in a row panel is loaded one element at a time,
and a column of the tile in a row panel is stored one element at a time.
Every element of the panels and of the tile must be readable, and the tile
writable. With `β == 0`, `C` is not read. `T` is
`Float32` or `Float64`, and `α` and `β` are of type `T`. Nothing is checked:
the caller is a driver that has checked its arguments.
"""
@noinline function gemm_tile!(::RegisterTile{W,R,NR,KU}, kc::Int, α::T, a::Panel{T},
                              b::Panel{T}, β::T,
                              c::Panel{T}) where {W,R,NR,KU,T<:Union{Float32,Float64}}
    accs = gemm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), kc, a, b)
    gemm_tile_store!(Val(W), Val(R), Val(NR), α, β, c, accs)
    return nothing
end

# The accumulators of the tile after `kc` steps, `NR` columns of `R` vectors:
# `KU` steps per iteration, then the remaining steps one at a time.
@inline function gemm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, kc::Int,
                                      a::Panel{T}, b) where {W,R,NR,KU,T}
    V = Vec{W,T}
    accs = ntuple(_ -> ntuple(_ -> zero(V), Val(R)), Val(NR))
    p = 1
    while p + KU - 1 <= kc
        for q in 0:(KU - 1)
            accs = gemm_tile_step(Val(W), Val(R), Val(NR), accs, a, b, p + q)
        end
        p += KU
    end
    while p <= kc
        accs = gemm_tile_step(Val(W), Val(R), Val(NR), accs, a, b, p)
        p += 1
    end
    return accs
end

# Step `p`: column `p` of `A`, then each column of the tile with its element
# of row `p` of `B`.
@inline function gemm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, accs::Tuple, a::Panel{T}, b,
                                p::Int) where {W,R,NR,T}
    V = Vec{W,T}
    as = ntuple(@inline(r -> panel_column(V, a, (r - 1) * W + 1, p)), Val(R))
    return ntuple(@inline(j -> gemm_tile_column(accs[j], as, V(b[p, j]))), Val(NR))
end
@inline gemm_tile_column(acc::Tuple, as::Tuple, bj::Vec) =
    map(@inline((s, ar) -> fma(ar, bj, s)), acc, as)

# `W` elements of column `p` of `A` from row `i` on: one vector load from a
# column, one load per element from a row panel, at the stride of its rows.
@inline panel_column(::Type{V}, a::ColumnPanel, i::Int, p::Int) where {V<:Vec} =
    vload(V, pointer(a, i, p))
@inline panel_column(::Type{Vec{W,T}}, a::RowPanel{T}, i::Int, p::Int) where {W,T} =
    Vec{W,T}(ntuple(@inline(l -> unsafe_load(pointer(a, i + l - 1, p))), Val(W)))

# The store of the tile, column by column (`store_block!`): vector stores
# into a column panel, one store per element into a row panel.
@inline function gemm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, α::T, β::T, c::Panel{T},
                                  accs::Tuple) where {W,R,NR,T}
    lay = c isa ColumnPanel ? UnitStride() : NonUnitStride()
    ntuple(Val(NR)) do j
        col = tile_column(c, j)
        ntuple(@inline(r -> store_block!(lay, Val(W), α, β, col, (r - 1) * W + 1,
                                         accs[j][r])), Val(R))
        return nothing
    end
    return nothing
end
@inline tile_column(c::ColumnPanel{T}, j::Int) where {T} = Contiguous{T}(pointer(c, 1, j))
@inline tile_column(c::RowPanel{T}, j::Int) where {T} = Strided{T}(pointer(c, 1, j), c.rs)
