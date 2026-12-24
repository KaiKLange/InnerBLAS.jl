# Side 'L' with a vectorized algorithm. For op(A) = A and arrays of unit
# stride, the blocks and register tiles of the packed driver read A and B in
# place (`trmm_left_tiles!`), with the tile of `trmm_left_tile` from its
# order (`trmm_wide_tile`) and of the unpacked default `gemm!` below it, or,
# from `BySize`, of its unpacked `u`: each element receives the terms of the
# reference order, as the column form of trmv! gives them; for a complex type
# with op(A) transposed the groups of `trmm_left_groups!`, or below their
# order the same blocks and tiles, read op(A) from A (`TransposedA`), with the
# bits of the reference, and other layouts run the reference loops.
# Otherwise the vectorized trmv! on each column of B,
# for a real type with op(A) transposed by groups of `trmm_columns(T)` columns
# (`trmm_column_groups!`), which give each element the operations of trmv!
# on its column; then the scaling by α with the kernel of scal!. The arrays
# have the compute type, so the stores before the scaling are exact. The
# reference kernels of both sides are in src/reference/trmm.jl.
@noinline function trmm_left!(alg::Vectorized{W,U}, upper::Bool, fa::OpFlag, unit::Bool,
                              α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                              n::Int, u::Union{Unpacked,Nothing}=nothing) where {W,U}
    lower = op_lower(upper, fa)
    j = 1
    if layout(A, B) isa UnitStride && fa isa NoTrans
        if u === nothing && trmm_wide_tile(eltype(B), fa, m)
            GC.@preserve A B trmm_left_tiles!(trmm_left_tile(eltype(B), fa), lower, unit,
                                              ColumnAddress(A), ColumnAddress(B), 1, m, n,
                                              trmm_tile_steps(A))
        else
            tile = register_tile(u === nothing ? default_gemm(eltype(B)).unpacked : u)
            GC.@preserve A B trmm_left_tiles!(tile, lower, unit, ColumnAddress(A),
                                              ColumnAddress(B), 1, m, n, trmm_tile_steps(A))
        end
        exact_one(α) || scale_columns!(alg, B, α, m, n)
        return nothing
    elseif trmm_transposed_tiles(eltype(B))
        if layout(A, B) isa UnitStride && trmm_wide_tile(eltype(B), fa, m)
            GC.@preserve A B trmm_left_groups!(trmm_left_tile(eltype(B), fa), lower, unit,
                                               TransposedA(ColumnAddress(A), fa),
                                               ColumnAddress(B), m, n)
            exact_one(α) || scale_columns!(alg, B, α, m, n)
        elseif layout(A, B) isa UnitStride
            trmm_transposed_tiles!(default_gemm(eltype(B)).unpacked, alg, lower, unit, fa, α,
                                   A, B, m, n)
        else
            # Other layouts: the reference loops, with the bits of the tiles.
            trmm_left!(Reference(), upper, fa, unit, α, A, B, m, n)
        end
        return nothing
    elseif trmm_real_tiles(eltype(B), lower, m, n)
        if layout(A, B) isa UnitStride
            tiles = u === nothing ? default_gemm(eltype(B)).unpacked : u
            trmm_transposed_tiles!(tiles, alg, lower, unit, fa, α, A, B, m, n)
        else
            # Other layouts: the reference loops, with the bits of the tiles.
            trmm_left!(Reference(), upper, fa, unit, α, A, B, m, n)
        end
        return nothing
    elseif layout(A, B) isa UnitStride && eltype(B) <: Real
        j = trmm_column_groups!(Val(W), trmm_columns(eltype(B)), lower, unit, fa, A, B, m, n)
        if !exact_one(α)
            for q in 1:(j - 1)
                x = view(B, :, q)
                scal_kernel!(alg, layout(x), α, x, m)
            end
        end
    end
    @inbounds for q in j:n
        x = view(B, :, q)
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, m)
        exact_one(α) || scal_kernel!(alg, layout(x), α, x, m)
    end
    return nothing
end

# Side 'L' with op(A) transposed and arrays of unit stride by the tiles of
# the unpacked `u` reading op(A) from A (`TransposedA`), with the bits of the
# reference, then the scaling by α with the kernel of scal! of `alg`.
function trmm_transposed_tiles!(u::Unpacked, alg::Vectorized, lower::Bool, unit::Bool,
                                fa::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                m::Int, n::Int)
    GC.@preserve A B trmm_left_tiles!(register_tile(u), lower, unit,
                                      TransposedA(ColumnAddress(A), fa), ColumnAddress(B), 1,
                                      m, n, trmm_tile_steps(A))
    exact_one(α) || scale_columns!(alg, B, α, m, n)
    return nothing
end

# BySize preserves the default Vectorized arithmetic. Stored left products
# use its unpacked register tile, and packed products use its packed tile.
# Complex transposed left products take the groups or tiles of the default.
trmm_left!(alg::BySize, upper::Bool, fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
           B::AbstractMatrix, m::Int, n::Int) =
    trmm_left!(trmm_lanes(alg, eltype(B)), upper, fa, unit, α, A, B, m, n, alg.unpacked)
trmm_right!(alg::BySize, upper::Bool, fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
            B::AbstractMatrix, m::Int, n::Int) =
    trmm_right!(trmm_lanes(alg, eltype(B)), upper, fa, unit, α, A, B, m, n)
# The lanes of the inner products and the algorithm of `gemm!` whose tile and
# packed blocks a vectorized product takes.
trmm_lanes(alg::Vectorized, ::Type) = alg
trmm_lanes(::BySize, ::Type{T}) where {T} = default_triangular(T)
trmm_gemm(::Vectorized, ::Type{T}) where {T} = default_gemm(T)
trmm_gemm(alg::BySize, ::Type) = alg
# The packed algorithm of a product of `m × n` that packs with the algorithm
# `g` of `trmm_gemm`: its packed algorithm, on the left with the blocks of
# its rule `left_blocks` when both dimensions of `B` lie in the orders of the
# rule (`block_packed`). The workspace query takes the same algorithm, so it
# sizes the blocks that the call runs.
@inline function trmm_packed_algorithm(g::BySize, ::Type{T}, left::Bool, m::Integer,
                                       n::Integer) where {T}
    (left && max(m, n) <= typemax(Int)) || return g.packed
    return block_packed(g.packed, g.left_blocks, T, Int(n), Int(min(m, n)), Int(max(m, n)))
end

# Complex transposed left products use TransposedA tiles in place. Each
# sum follows the reference order; only independent sums are grouped.
trmm_transposed_tiles(::Type{T}) where {T} = T <: Complex

"""
    TRMM_TRANSPOSED_TILES = (upper=384, lower=256, lower_columns=12, narrow=64,
                             narrow_columns=4)

Largest orders at which the vectorized left `trmm!` of Float32 or Float64
arrays of unit stride with a transposed `op(A)` runs the GEMM register tiles
reading `op(A)` from `A`, in the reference order of each sum. An upper
triangular `op(A)` takes the tiles through order `upper`; a lower triangular
one through `lower` with at least `lower_columns` columns of `B`, and through
`narrow` from `narrow_columns` columns. Other sizes take the inner products
in lanes of `trmv!` by groups of columns, which are faster there. The two
schedules give different bits, so the result of a call depends on its
dimensions as stated here. Measured on a Xeon with AVX-512: the tiles take
0.3 to 0.95 of the time of the column groups inside these bounds.
"""
const TRMM_TRANSPOSED_TILES = (upper=384, lower=256, lower_columns=12, narrow=64,
                               narrow_columns=4)
function trmm_real_tiles(::Type{T}, lower::Bool, m::Integer, n::Integer) where {T}
    T === Float32 || T === Float64 || return false
    c = TRMM_TRANSPOSED_TILES
    lower || return m <= c.upper
    return (m <= c.lower && n >= c.lower_columns) ||
           (m <= c.narrow && n >= c.narrow_columns)
end

"""
    trmm_left_tile(T, fa) -> RegisterTile

The register tile of the default vectorized `trmm!` on the left of a complex
type without the packed driver, from the order of `trmm_wide_tile`: vectors
of 64 bytes of each part, `default_width(T)` complex elements, 2 vectors by 4
columns for `op(A) = A`, in the blocks of `trmm_left_tiles!`, and 1 vector by
6 columns for `op(A)` transposed, in the groups of `trmm_left_groups!`. The
tiles exceed the nominal register budget of 384 bytes: their accumulators take
1024 and 768 bytes, 16 and 12 of the 32 vector registers of AVX-512. On the
Xeon W-2145 they took 0.41-0.91 (`op(A) = A`) and 0.47-1.02 (transposed) of
the time of the 32-byte tile of the default `gemm!` at orders 16-768, the
smaller ratios at the larger orders. Smaller orders keep that tile, whose
whole vectors cover more of their rows. The tile changes the speed and not
the bits.
"""
trmm_left_tile(::Type{T}, ::NoTrans) where {T<:Complex} = RegisterTile{default_width(T),2,4,1}()
trmm_left_tile(::Type{T}, ::Union{Trans,ConjTrans}) where {T<:Complex} =
    RegisterTile{default_width(T),1,6,1}()
# Whether the left product of order m takes the tile of `trmm_left_tile`: a
# complex type from two vectors of rows for op(A) = A and from four with
# op(A) transposed, whose rows after the last whole vector load one element
# per lane in the triangle.
trmm_wide_tile(::Type{T}, ::NoTrans, m::Int) where {T} =
    T <: Complex && m >= 2 * default_width(T)
trmm_wide_tile(::Type{T}, ::OpFlag, m::Int) where {T} =
    T <: Complex && m >= 4 * default_width(T)

"""
    trmm_columns(T) -> Val(4)

The columns of `B` that the vectorized `trmm!` multiplies at once by the
inner products of `trmv!` on the left with `op(A)` transposed, for a real
type, and by the blocks of rows of the right side, 4: their number changes
the speed and not the bits.
"""
trmm_columns(::Type{T}) where {T} = Val(4)
