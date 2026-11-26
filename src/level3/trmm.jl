"""
    InnerBLAS.trmm!(side, uplo, transA, diag, α, A, B[, ws][, alg]) -> B

Overwrite `B` with `α*op(A)*B` for `side = 'L'` or `α*B*op(A)` for
`side = 'R'`.

`A` is triangular of order `size(B, 1)` on the left or `size(B, 2)` on
the right. `uplo = 'U'` or `'L'` selects its stored triangle; the other
triangle is not read. `transA = 'N'`, `'T'` or `'C'` selects the stored
matrix, transpose or adjoint. `diag = 'U'` supplies an implicit unit
diagonal that is not read; `'N'` reads it. Lowercase flags are accepted.
`A` must not alias `B`.

The compute type `T` promotes the element types of `A` and `B`; `α`
converts as in [`gemv!`](@ref). Each sum is scaled by `α` in `T` and
stored once, so narrower output storage receives one rounding. With
`α == 0` after conversion, write zeros without reading either operand.
An empty `B` is untouched.

[`Reference`](@ref) accumulates each inner product from the diagonal
outward, using `fma_dot` with the element of `op(A)` as the first factor.
For `'C'`, conjugation follows conversion to `T`. The in-place traversal
keeps every required input available until its last use.

A call without an algorithm runs [`Fast`](@ref). The reproducible default is the algorithm of [`trmv!`](@ref). On the left, real
Vectorized products use TRMV's reference order for stored A. For transposed
A they use the reference order at the sizes of `TRMM_TRANSPOSED_TILES` for
Float32 and Float64, and TRMV's lane-based inner products otherwise, so the
bits of such a product depend on its dimensions. Complex left products and all
right products use the reference order. Register tiles group independent
sums without changing that order.

With a workspace, Vectorized packs large products where packing preserves
its bits: right products, and left products with stored A of order above 64
for a real type and from 2048 for a complex one. Explicit
[`Packed`](@ref) requires a workspace and uses reference order for every side
and flag, independent of block and tile sizes; layouts
without unit stride down columns use reference loops. [`BySize`](@ref) keeps the
default Vectorized arithmetic while selecting its tiles and packing blocks.
[`Tuned`](@ref) resolves the profile's BySize algorithm.

[`Widened{F}`](@ref Widened) over Reference computes in
`promote_type(F, T)` and stores each result once. Over
`Vectorized{W,U}`, it requires a workspace containing compute-type copies
of the stored triangle and all of `B`, runs the unit-stride vectorized
product, then rounds once to `eltype(B)`. This form supports one storage
type among Float16, ComplexF16 and the BLAS types, with a BLAS compute
type; `W` counts lanes of that compute type.

[`Fast`](@ref) can change the association of real transposed left products
by selecting reference-order register tiles or packing. Its bounds cover
both workspace and no-workspace paths.

Size the byte workspace with [`trmm_workspace_size`](@ref). It must be
exclusive to the call and must not alias either operand. A missing required
workspace or a short supplied one raises `ArgumentError` before output is
written. Algorithms that do not use a workspace ignore it.

Raises `DimensionMismatch` for incompatible dimensions, and `ArgumentError`
for invalid flags, offset axes, nonconcrete element types, an unsupported
algorithm, a complex scalar with a nonzero imaginary part in a real
computation, or an output type that cannot represent the result's kind.
"""
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix, alg::Algorithm)
    if alg isa Fast
        dims = (side, size(B)...)
        takes_task_workspace(trmm!, alg, dims, A, B) &&
            return with_task_workspace(trmm!, alg, eltype(B), dims, side, uplo, transA,
                                       diag, α, A, B)
    end
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix)
    a = plain_scalar(:trmm!, :α, α, A, B)
    plain_kernel_wide(trmm!, nothing, (side, plain_transposed(transA), size(B)...), A, B) &&
        return plain_wide!(trmm!, eltype(B), side, uplo, transA, diag, a, A, B)
    return trmm!(side, uplo, transA, diag, a, A, B, PLAIN_FAST)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:trmm!, :α, α, A, B)
    plain_kernel_wide(trmm!, ws, (side, plain_transposed(transA), size(B)...), A, B) &&
        return plain_wide!(trmm!, eltype(B), side, uplo, transA, diag, a, A, B, ws)
    return trmm!(side, uplo, transA, diag, a, A, B, ws, PLAIN_FAST)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm)
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, ws, alg)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    m, n = check_trmm_dims(left, A, B)
    check_triangular_algorithm(:trmm!, alg, A, B)
    T = compute_type(alg, A, B)
    check_result_type(:trmm!, T, B, :B)
    αT = convert_scalar(:trmm!, :α, T, α)
    alg isa Union{WidenedTriangular,Packed} && ws === nothing &&
        throw_triangular_workspace(:trmm!, :trmm_workspace_size, alg)
    ws === nothing ||
        check_workspace(:trmm!, ws, trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    (m == 0 || n == 0) && return B
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B)
        GC.@preserve A B begin
            a, b = canonical_matrix(A), canonical_matrix(B)
            trmm_arrays!(alg, left, upper, fa, unit, αT, a, b, m, n, ws, T)
        end
    else
        @inline trmm_arrays!(alg, left, upper, fa, unit, αT, A, B, m, n, ws, T)
    end
    return B
end

# The quick path and the products of `trmm_checked!` after its checks.
function trmm_arrays!(alg::Algorithm, left::Bool, upper::Bool, fa::OpFlag, unit::Bool,
                      αT, A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int,
                      ws::Union{Workspace,Nothing}, ::Type{T}) where {T}
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return nothing
    end
    if alg isa WidenedTriangular
        trmm_widened!(alg, left, upper, fa, unit, αT, A, B, m, n, ws)
    elseif alg isa Packed
        if layout(A, B) isa UnitStride
            trmm_packed!(alg, default_triangular(T), left, upper, fa, unit, αT, A, B, m, n,
                         ws)
        elseif left
            trmm_left!(Reference(), upper, fa, unit, αT, A, B, m, n)
        else
            trmm_right!(Reference(), upper, fa, unit, αT, A, B, m, n)
        end
    elseif ws !== nothing && alg isa Union{Vectorized,BySize} && layout(A, B) isa UnitStride &&
           trmm_packs(eltype(B), left, fa, m, n, column_bytes(layout(B), B),
                      column_bytes(layout(A), A), columns_aligned(layout(B), B))
        trmm_packed!(trmm_gemm(alg, eltype(B)).packed, trmm_lanes(alg, eltype(B)), left, upper,
                     fa, unit, αT, A, B, m, n, ws)
    elseif left
        trmm_left!(alg, upper, fa, unit, αT, A, B, m, n)
    else
        trmm_right!(alg, upper, fa, unit, αT, A, B, m, n)
    end
    return nothing
end

"""
    trmm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `trmm!` with the algorithm `alg`
needs for `B` of size `m × n` and element type `T`, with `A` of order `m`
for `side = 'L'` and `n` for `side = 'R'`: for
[`Widened{F}`](@ref Widened)`(Vectorized{W,U}())`, the copies of `A` and of
`B` in the compute type `promote_type(F, T)`, each at a 64-byte boundary;
for [`Packed`](@ref), its packed blocks of `op(A)` and `B` and for
`side = 'L'` a copy of a diagonal block of 64 columns; for `Vectorized`,
those of the default `gemm!` for the products that it packs, and 0 for the
others. For [`Fast`](@ref), the query covers every path that its thresholds
can select at these dimensions, including paths for other transpose flags
or layouts. Other algorithms need no workspace. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the
default algorithm for arrays of element type `T`. Negative dimensions, an
invalid side, or a byte count that does not fit `Int` raise an
`ArgumentError`, and an algorithm that `trmm!` rejects for arrays of
element type `T` raises the `ArgumentError` of `trmm!`.
"""
trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer) where {T} =
    plain_products_bytes(alg -> trmm_workspace_size(T, side, m, n, alg), T)
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    check_triangular_algorithm(:trmm!, alg, NoElements{T}())
    left = side_flag(side)
    if alg isa Packed || (alg isa Union{Vectorized,BySize} && trmm_packs_some(T, left, m, n))
        total = trmm_packed_bytes(T, alg isa Packed ? alg : trmm_gemm(alg, T).packed, left, m, n)
        total <= typemax(Int) || throw_trmm_workspace_dims(side, m, n)
        return Int(total)
    end
    alg isa WidenedTriangular || return 0
    S = widened(alg, T)
    total = 63 + cld(bytes_product(k, k, sizeof(S)), 64) * 64 + bytes_product(m, n, sizeof(S))
    total <= typemax(Int) || throw_trmm_workspace_dims(side, m, n)
    return Int(total)
end

@noinline throw_trmm_workspace_dims(side, m, n) =
    throw(ArgumentError("trmm_workspace_size: dimensions must be nonnegative and the byte " *
                        "count must fit Int; got side=$side, m=$m, n=$n"))

# The size of B, with A square of the order of its rows (left) or columns.
function check_trmm_dims(left::Bool, A::AbstractMatrix, B::AbstractMatrix)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    return m, n
end
@noinline throw_trmm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trmm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))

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

# The groups of NR columns of B by the inner products of trmv! with op(A)
# transposed, in blocks of elements of the columns, each for all the groups,
# so that the columns of A of a block stay in cache across the groups; returns
# the first column after them.
function trmm_column_groups!(::Val{W}, ::Val{NR}, lower::Bool, unit::Bool, fa::OpFlag,
                             A::AbstractMatrix, B::AbstractMatrix{S}, m::Int,
                             n::Int) where {W,NR,S}
    groups = (n ÷ NR) * NR
    rows = trmm_dot_rows(S, m)
    GC.@preserve A B for s0 in 1:rows:m
        s1 = min(s0 + rows - 1, m)
        for j in 1:NR:groups
            trmm_dots!(Val(W), Val(2), S, lower, unit, fa, ColumnAddress(A),
                       column_addresses(Val(NR), B, j), m, s0, s1)
        end
    end
    return groups + 1
end

# The elements of a block of the inner products: columns of A of at most
# `TRMM_DOT_BYTES` together, at least 8.
trmm_dot_rows(::Type{S}, m::Int) where {S} = max(8, TRMM_DOT_BYTES ÷ (max(m, 1) * sizeof(S)))
const TRMM_DOT_BYTES = 512 * 1024

# Evaluate real transposed TRMV sums for several columns of B together.
# Each vector of A serves every column in the group. Lane reduction and
# scalar remainders still follow `dot_finish` separately for each output,
# so grouping does not change the result of TRMV on that column.
@inline function trmm_dots!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                            fa::OpFlag, a::ColumnAddress, xs::Tuple, n::Int, s0::Int,
                            s1::Int) where {W,C,S}
    s = s0
    while s + C - 1 <= s1
        trmm_dot_group!(Val(W), Val(C), S, lower, unit, fa, a, xs, n, s)
        s += C
    end
    while s <= s1
        trmm_dot_group!(Val(W), Val(1), S, lower, unit, fa, a, xs, n, s)
        s += 1
    end
    return nothing
end
@inline function trmm_dot_group!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                                 fa::OpFlag, a::ColumnAddress,
                                 xs::Tuple{Contiguous,Vararg{Contiguous}}, n::Int,
                                 s::Int) where {W,C,S}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    firsts = map(c -> lower ? 1 : c + 1, cols)
    lengths = map(c -> lower ? c - 1 : n - c, cols)
    sums = trmm_dot_sums(Val(W), fa, a, xs, cols, firsts, lengths, S)
    for r in 1:length(xs)
        trmv_dot_store!(fa, unit, a, xs[r], cols, sums[r])
    end
    return nothing
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T}) where {W,T<:Real}
    V = Vec{W,T}
    vectors = map(m -> m ÷ W, lengths)
    accs = map(_ -> map(_ -> zero(V), cols), xs)
    k = 0
    kmax = minimum(vectors)
    # Parts that start at one row, those of a lower op(A), share the vectors
    # of each column of B.
    if all(==(first(firsts)), firsts)
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(true), a, xs, cols, firsts, k, accs)
            k += 1
        end
    else
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(false), a, xs, cols, firsts, k, accs)
            k += 1
        end
    end
    return trmm_dot_finish(Val(W), a, xs, cols, firsts, lengths, vectors, k, accs)
end
# Step k of the accumulators of the columns `cols` of A and the columns `xs`
# of B, as straight-line code: each vector of A loaded once for all the
# columns of B, and with `shared` each vector of B once for all the columns
# of A.
@generated function trmm_dot_step(::Val{W}, ::Val{shared}, a::ColumnAddress{T},
                                  xs::NTuple{R,Any}, cols::NTuple{C,Int},
                                  firsts::NTuple{C,Int}, k::Int,
                                  accs::NTuple{R,NTuple{C,Vec{W,T}}}) where {W,shared,T<:Real,
                                                                           R,C}
    body = Expr[]
    av = [Symbol(:a, c) for c in 1:C]
    for c in 1:C
        push!(body, :($(av[c]) = aget(UnitStride(), Vec{W,T}, a, firsts[$c] + k * W,
                                      cols[$c])))
    end
    rows = Expr[]
    for r in 1:R
        if shared
            xv = Symbol(:x, r)
            push!(body, :($xv = vget(UnitStride(), Vec{W,T}, xs[$r], firsts[1] + k * W)))
            push!(rows, :(($([:(fma($(av[c]), $xv, accs[$r][$c])) for c in 1:C]...),)))
        else
            push!(rows, :(($([:(fma($(av[c]),
                                    vget(UnitStride(), Vec{W,T}, xs[$r], firsts[$c] + k * W),
                                    accs[$r][$c])) for c in 1:C]...),)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(rows...),)
    end
end
# Finish each output as `dot_finish` does: consume the remaining vectors,
# reduce its lanes, then add its scalar remainder. `trmm_dot_tails` groups
# the independent scalar remainders without changing their order.
@inline function trmm_dot_finish(::Val{W}, a::ColumnAddress, xs::Tuple, cols::Tuple,
                                 firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                                 accs::Tuple) where {W}
    if tail_lanes(Val(length(xs) * length(cols))) > W
        return map((x, acc) -> dot_finish(Val(W), UnitStride(), a, x, cols, firsts, lengths,
                                          vectors, k, acc), xs, accs)
    end
    sums = map((x, acc) -> dot_lane_sums(Val(W), UnitStride(), a, x, cols, firsts, vectors,
                                         k, acc), xs, accs)
    tails = trmm_dot_tails(Val(W), a, xs, cols, firsts, lengths, vectors)
    return map((s, t) -> map(+, s, t), sums, tails)
end
# Accumulate each scalar remainder from zero in increasing inner-index
# order. Masked loads and register transposes put one step of each output
# in separate lanes. Padding A with -0.0 makes unused steps add -0.0,
# preserving even a negative-zero accumulator.
@inline function trmm_dot_tails(::Val{W}, a::ColumnAddress{T}, xs::NTuple{R,Contiguous},
                                cols::NTuple{C,Int}, firsts::NTuple{C,Int},
                                lengths::NTuple{C,Int},
                                vectors::NTuple{C,Int}) where {W,T,R,C}
    E = tail_lanes(Val(R * C))
    V = Vec{W,T}
    lanes = Vec{W,Int}(ntuple(identity, Val(W)))
    parts = ntuple(Val(E)) do e
        @inline
        e > R * C && return (V(-zero(T)), zero(V))
        r, q = (e - 1) ÷ C + 1, (e - 1) % C + 1
        i = firsts[q] + vectors[q] * W
        mask = lanes <= lengths[q] - vectors[q] * W
        av = vload(V, pointer(a, i, cols[q]), mask)
        return (vifelse(mask, av, V(-zero(T))), vload(V, pointer(xs[r], i), mask))
    end
    t = tail_chain(Val(W), transpose_square(Val(E), map(first, parts)),
                   transpose_square(Val(E), map(last, parts)))
    return ntuple(@inline(r -> ntuple(@inline(q -> t[(r - 1) * C + q]), Val(C))), Val(R))
end
@inline tail_lanes(::Val{E}) where {E} = nextpow(2, E)
# The W - 1 steps of the transposed parts: step s = j + E b in lanes
# E b, ..., E b + E - 1 of vector j + 1.
@generated function tail_chain(::Val{W}, as::Tuple{Vec{W,T},Vararg{Vec{W,T}}},
                               xs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T}
    E = fieldcount(as)
    body = Expr[:(t = zero(Vec{$E,$T}))]
    for s in 0:(W - 2)
        j, b = s % E, s ÷ E
        lanes = Tuple((b * E):(b * E + E - 1))
        push!(body, :(t = fma(shufflevector(as[$(j + 1)], Val($lanes)),
                              shufflevector(xs[$(j + 1)], Val($lanes)), t)))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{Complex{F}}) where {W,F}
    V = Vec{W,F}
    conj_a = Val(fa isa ConjTrans)
    vectors = map(m -> m ÷ W, lengths)
    parts = map(_ -> (map(_ -> zero(V), cols), map(_ -> zero(V), cols)), xs)
    k = 0
    @inbounds while k < minimum(vectors)
        parts = trmm_dot_step(Val(W), conj_a, a, xs, cols, firsts, k, parts)
        k += 1
    end
    return trmm_dot_finish(Val(W), fa, a, xs, cols, firsts, lengths, vectors, k, parts)
end
# A function of its own: a closure over the loop's k would box it.
@inline trmm_dot_finish(::Val{W}, fa::OpFlag, a::ColumnAddress, xs::Tuple, cols::Tuple,
                        firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                        parts::Tuple) where {W} =
    map((x, p) -> dot_finish(Val(W), UnitStride(), fa, a, x, cols, firsts, lengths, vectors,
                             k, p[1], p[2]), xs, parts)
@inline function trmm_dot_step(::Val{W}, conj_a::Val, a::ColumnAddress{Complex{F}},
                               xs::Tuple, cols::Tuple, firsts::Tuple, k::Int,
                               parts::Tuple) where {W,F}
    V = Vec{W,F}
    as = map((c, f) -> asget(UnitStride(), V, a, f + k * W, c), cols, firsts)
    return map((x, p) -> trmm_dot_parts(conj_a, V, x, as, firsts, k, p[1], p[2]), xs, parts)
end
@inline function trmm_dot_parts(conj_a::Val, ::Type{Vec{W,F}}, x::Contiguous, as::Tuple,
                                firsts::Tuple, k::Int, res::Tuple, ims::Tuple) where {W,F}
    new = map((ap, f, sr, si) -> trmm_dot_part(conj_a, Vec{W,F}, x, ap[1], ap[2],
                                               f + k * W, sr, si), as, firsts, res, ims)
    return (map(first, new), map(last, new))
end
@inline function trmm_dot_part(conj_a::Val, ::Type{V}, x::Contiguous, ar::V, ai::V, i::Int,
                               sr::V, si::V) where {V<:Vec}
    xr, xi = sget(UnitStride(), V, x, i)
    return split_fma(conj_a, sr, si, ar, ai, xr, xi)
end
# The addresses of the NR columns of B from column j; a function of its own,
# since a closure over the loop's j would box it.
@inline column_addresses(::Val{NR}, B::AbstractMatrix, j::Int) where {NR} =
    ntuple(@inline(r -> Contiguous(view(B, :, j + r - 1))), Val(NR))

# Rows first, ..., last of each column of `xs` plus the columns cols of A
# times its values `vals`, as `columns_update!` for one column: each vector
# of A loads once for all the columns of `xs`.
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Real},
                                 vals::Tuple{Tuple{S,Vararg{S}},Vararg{Tuple{S,Vararg{S}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,S<:Real}
    NR = length(xs)
    V = Vec{W,S}
    lay = UnitStride()
    bs = map(v -> map(V, v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        accs = columns_step(lay, a, i, cols, bs, column_vectors(V, xs, i))
        for r in 1:NR
            yput!(lay, xs[r], i, accs[r])
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(S, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(S, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Complex},
                                 vals::Tuple{Tuple{Complex{F},Vararg{Complex{F}}},
                                             Vararg{Tuple{Complex{F},Vararg{Complex{F}}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,F}
    NR = length(xs)
    V = Vec{W,F}
    lay = UnitStride()
    brs = map(v -> map(z -> V(real(z)), v), vals)
    bis = map(v -> map(z -> V(imag(z)), v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        parts = columns_step(lay, a, i, cols, brs, bis, column_parts(V, xs, i))
        for r in 1:NR
            ysput!(lay, xs[r], i, parts[r]...)
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(F, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(F, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end

# The vectors, or the vectors of parts, of the columns `xs` at row i;
# functions of their own, since a closure over the loop's i would box it.
@inline column_vectors(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> vget(UnitStride(), V, xs[r], i)), Val(NR))
@inline column_parts(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> sget(UnitStride(), V, xs[r], i)), Val(NR))

# A vector of each column of `xs` at row i plus the columns cols of A at row
# i times the broadcasts of that column, by the columns in their order, each
# vector of A loaded once, as straight-line code.
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, bs::Tuple,
                                 accs::Tuple{V,Vararg{V,M}}) where {C,M,V<:Vec}
    NR = M + 1
    acc(r) = Symbol(:acc_, r)
    body = Expr[:($(acc(r)) = accs[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :(av = aget(lay, V, a, i, cols[$q])))
        append!(body, [:($(acc(r)) = fma(av, bs[$r][$q], $(acc(r)))) for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($((acc(r) for r in 1:NR)...),)
    end
end
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, brs::Tuple, bis::Tuple,
                                 parts::Tuple{Tuple{V,V},Vararg{Tuple{V,V},M}}) where {C,M,
                                                                                    V<:Vec}
    NR = M + 1
    re(r) = Symbol(:re_, r)
    im(r) = Symbol(:im_, r)
    body = Expr[:(($(re(r)), $(im(r))) = parts[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :((ar, ai) = asget(lay, V, a, i, cols[$q])))
        append!(body, [:(($(re(r)), $(im(r))) = split_fma(Val(false), $(re(r)), $(im(r)), ar,
                                                         ai, brs[$r][$q], bis[$r][$q]))
                       for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(((:(($(re(r)), $(im(r))))) for r in 1:NR)...),)
    end
end

# Side 'R' with a vectorized algorithm: the column form of the same order.
# Column j of the product accumulates `op(A)[p, j]` times column p of B for
# p from the diagonal outward, each element from positive zero with
# `fma_dot`, the operations of the reference trmv! on the rows; the
# columns run from the last for an upper op(A) and from the first for a
# lower one, so that every input column is still unread, and the diagonal
# term is accumulated first, in place. A real type takes the kernel of
# axpy! for the off-diagonal terms, whose element is the same `fma`; the
# kernel, unlike the entry point, has no quick return for a zero element of
# A, so that a zero times an infinity of B gives NaN, as in the reference.
# For B of unit stride, groups of `trmm_columns(T)` output columns in this order
# run first (`trmm_right_group!`): blocks of rows of the group accumulate all
# their terms in registers, in the order of the column form, and are stored
# after them, so that the columns of the group that are inputs of the others
# are read before they are written, and each column of B is read once per
# block of rows of a group instead of once per output column.
@noinline function trmm_right!(alg::Vectorized{W}, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int) where {W}
    T = eltype(B)
    R = real(T)
    opupper = !op_lower(upper, fa)
    g = 0
    if layout(B) isa UnitStride
        g = trmm_right_groups!(Val(W), trmm_columns(T), opupper, fa, unit, A, B, m, n)
        if !exact_one(α)
            for q in 1:g
                y = view(B, :, opupper ? n - q + 1 : q)
                scal_kernel!(alg, layout(y), α, y, m)
            end
        end
    end
    @inbounds for j in (opupper ? ((n - g):-1:1) : ((g + 1):n))
        d = unit ? one(R) : op_widened(fa, R, A, j, j)
        y = view(B, :, j)
        @simd for i in 1:m
            y[i] = fma_dot(zero(T), d, y[i])
        end
        for p in (opupper ? ((j - 1):-1:1) : ((j + 1):n))
            a = op_widened(fa, R, A, p, j)
            x = view(B, :, p)
            if T <: Real
                axpy_kernel!(alg, layout(x, y), a, x, y, m)
            else
                @simd for i in 1:m
                    y[i] = fma_dot(y[i], a, x[i])
                end
            end
        end
        exact_one(α) || scal_kernel!(alg, layout(y), α, y, m)
    end
    return nothing
end

# The elements of op(A) for the right groups, which read A by its address.
@inline op_widened(::NoTrans, ::Type{R}, A::ColumnAddress, i::Integer,
                   j::Integer) where {R} = widen_to(R, A[i, j])
@inline op_widened(flag::Union{Trans,ConjTrans}, ::Type{R}, A::ColumnAddress, i::Integer,
                   j::Integer) where {R} = op_conj(flag, widen_to(R, A[j, i]))

# The groups of NR output columns of the right product, in the order of the
# columns; returns the number of columns they cover. The groups read A by its
# address and strides, so that its array types share the group kernels; an
# A of the generic layout leaves every column to the column form.
function trmm_right_groups!(::Val{W}, ::Val{NR}, opupper::Bool, fa::OpFlag, unit::Bool,
                            A::AbstractMatrix, B::AbstractMatrix{T}, m::Int,
                            n::Int) where {W,NR,T}
    layout(A) isa GenericLayout && return 0
    groups = (n ÷ NR) * NR
    GC.@preserve A B trmm_right_blocks!(Val(W), Val(NR), opupper, fa, unit, ColumnAddress(A),
                                        ColumnAddress(B), m, n, groups)
    return groups
end
function trmm_right_blocks!(::Val{W}, ::Val{NR}, opupper::Bool, fa::OpFlag, unit::Bool,
                            a::ColumnAddress, b::ColumnAddress, m::Int, n::Int,
                            groups::Int) where {W,NR}
    for i0 in 1:TRMM_RIGHT_ROWS:m
        i1 = min(i0 + TRMM_RIGHT_ROWS - 1, m)
        for g in 0:NR:(groups - 1)
            js = group_columns(Val(NR), opupper, n, g)
            if unit
                trmm_right_group!(Val(W), Val(true), opupper, fa, a, b, i0, i1, js, n)
            else
                trmm_right_group!(Val(W), Val(false), opupper, fa, a, b, i0, i1, js, n)
            end
        end
    end
    return nothing
end
# The rows of B that the groups take before the next rows: blocks of rows
# stay in cache across the groups of columns.
const TRMM_RIGHT_ROWS = 256
@inline group_columns(::Val{NR}, opupper::Bool, n::Int, g::Int) where {NR} =
    ntuple(@inline(r -> opupper ? n - g - r + 1 : g + r), Val(NR))

# The output columns js of the right product, in the order of the columns:
# for each block of R W rows, then a block of the full vectors left, then a
# vector of the rows left by masked loads and stores, the diagonal term of
# each column, then the terms of the columns p from the diagonal outward,
# those of column js[r] for p before it in the order (`trmm_term`), with the
# operations of the column form, then the stores. A block of R vectors of
# rows shares each element of op(A) among R vectors. The lanes after the
# rows left compute on zeros and are not stored.
@noinline function trmm_right_group!(::Val{W}, unit::Val, opupper::Bool, fa::OpFlag,
                                     A::ColumnAddress, b::ColumnAddress{T}, i0::Int,
                                     i1::Int, js::NTuple{NR,Int}, n::Int) where {W,NR,T}
    R = real(T)
    VR = trmm_right_vectors(T)
    ds = ntuple(@inline(r -> trmm_diagonal(unit, fa, R, A, js[r])), Val(NR))
    ps = opupper ? ((js[1] - 1):-1:1) : ((js[1] + 1):n)
    i = i0
    while i + VR * W - 1 <= i1
        trmm_right_block!(Val(W), Val(VR), opupper, fa, A, b, i, ps, js, ds)
        i += VR * W
    end
    # The full vectors left, fewer than VR, in one block, which loads each
    # element of op(A) once for all of them.
    k = (i1 - i + 1) ÷ W
    if VR > 3 && k == 3
        trmm_right_block!(Val(W), Val(3), opupper, fa, A, b, i, ps, js, ds)
    elseif VR > 2 && k == 2
        trmm_right_block!(Val(W), Val(2), opupper, fa, A, b, i, ps, js, ds)
    elseif k == 1
        trmm_right_block!(Val(W), Val(1), opupper, fa, A, b, i, ps, js, ds)
    end
    i += k * W
    i <= i1 && trmm_right_block!(Val(W), Val(1), opupper, fa, A, b, i, ps, js, ds, i1 - i + 1)
    return nothing
end
# The vectors of rows per block: 4 for a real and 2 for a complex type, so
# that the accumulators of 4 columns and the loads of a step fit 32 vector
# registers. Their number changes the speed and not the bits.
trmm_right_vectors(::Type{T}) where {T} = T <: Complex ? 2 : 4

# With `rows`, a block of one vector of which only the first `rows` lanes
# are rows of B.
@inline function trmm_right_block!(::Val{W}, ::Val{VR}, opupper::Bool, fa::OpFlag,
                                   A::ColumnAddress, b::ColumnAddress, i::Int,
                                   ps::AbstractRange, js::NTuple{NR,Int}, ds::Tuple,
                                   rows::Union{Nothing,Int}=nothing) where {W,VR,NR}
    accs = ntuple(@inline(s -> trmm_block_start(Val(W), b, i + (s - 1) * W, js, ds, rows)),
                  Val(VR))
    # The first NR - 1 steps have terms for only part of the column group.
    # Advance p by the range step explicitly; every later step updates the
    # whole group without indexing the range again.
    head = min(NR - 1, length(ps))
    p, δ = first(ps), step(ps)
    for _ in 1:head
        accs = trmm_block_steps(Val(W), opupper, fa, A, b, i, p, js, accs, rows)
        p += δ
    end
    for _ in (head + 1):length(ps)
        accs = trmm_block_steps(Val(W), nothing, fa, A, b, i, p, js, accs, rows)
        p += δ
    end
    for s in 1:VR
        trmm_block_store!(b, i + (s - 1) * W, js, accs[s], rows)
    end
    return nothing
end
@inline trmm_diagonal(::Val{true}, fa::OpFlag, ::Type{R}, A::ColumnAddress, j::Int) where {R} =
    one(R)
@inline trmm_diagonal(::Val{false}, fa::OpFlag, ::Type{R}, A::ColumnAddress, j::Int) where {R} =
    op_widened(fa, R, A, j, j)
# Whether column j has the term of column p: p before j in the order, for
# every column with `nothing`.
@inline trmm_term(opupper::Bool, p::Int, j::Int) = opupper ? p < j : p > j
@inline trmm_term(::Nothing, p::Int, j::Int) = true

# The vectors of rows i, ..., i + W - 1 of the columns js: the diagonal
# terms from zero, the terms of a step, and the stores. A step loads each
# element of op(A) once for the R vectors of a block. With `rows`, the loads
# read the first `rows` lanes and give zeros in the others, and the stores
# write those lanes only.
@inline right_rows(::Type{V}, b::ColumnAddress{<:Real}, i::Int, j::Int, ::Nothing) where {V} =
    aget(UnitStride(), V, b, i, j)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Real}, i::Int, j::Int, rows::Int) where {V} =
    aget_partial(V, b, i, j, rows)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Complex}, i::Int, j::Int,
                   ::Nothing) where {V} = asget(UnitStride(), V, b, i, j)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Complex}, i::Int, j::Int,
                   rows::Int) where {V} = asget_partial(V, b, i, j, rows)
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                  ds::Tuple, rows::Union{Nothing,Int}) where {W,NR,T<:Real}
    V = Vec{W,T}
    return ntuple(@inline(r -> fma(V(ds[r]), right_rows(V, b, i, js[r], rows), zero(V))),
                  Val(NR))
end
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{Complex{F}}, i::Int,
                                  js::NTuple{NR,Int}, ds::Tuple,
                                  rows::Union{Nothing,Int}) where {W,NR,F}
    V = Vec{W,F}
    return ntuple(Val(NR)) do r
        @inline
        xr, xi = right_rows(V, b, i, js[r], rows)
        d = ds[r]
        d isa Real && return (fma(V(d), xr, zero(V)), fma(V(d), xi, zero(V)))
        return split_fma(Val(false), zero(V), zero(V), V(real(d)), V(imag(d)), xr, xi)
    end
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::ColumnAddress, b::ColumnAddress{T}, i::Int, p::Int,
                                  js::NTuple{NR,Int}, accs::NTuple{VR,Tuple},
                                  rows::Union{Nothing,Int}) where {W,NR,VR,T<:Real}
    V = Vec{W,T}
    xs = ntuple(@inline(s -> right_rows(V, b, i + (s - 1) * W, p, rows)), Val(VR))
    as = ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                             V(@inbounds(op_widened(fa, T, A, p, js[r]))) : zero(V)), Val(NR))
    return ntuple(@inline(s -> ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                                                   fma(as[r], xs[s], accs[s][r]) :
                                                   accs[s][r]), Val(NR))), Val(VR))
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::ColumnAddress, b::ColumnAddress{Complex{F}}, i::Int,
                                  p::Int, js::NTuple{NR,Int}, accs::NTuple{VR,Tuple},
                                  rows::Union{Nothing,Int}) where {W,NR,VR,F}
    V = Vec{W,F}
    xs = ntuple(@inline(s -> right_rows(V, b, i + (s - 1) * W, p, rows)), Val(VR))
    as = ntuple(Val(NR)) do r
        @inline
        trmm_term(opupper, p, js[r]) || return (zero(V), zero(V))
        a = @inbounds op_widened(fa, F, A, p, js[r])
        return (V(real(a)), V(imag(a)))
    end
    return ntuple(Val(VR)) do s
        @inline
        ntuple(Val(NR)) do r
            @inline
            trmm_term(opupper, p, js[r]) || return accs[s][r]
            return split_fma(Val(false), accs[s][r][1], accs[s][r][2], as[r][1], as[r][2],
                             xs[s][1], xs[s][2])
        end
    end
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, ::Nothing) where {NR,T<:Real}
    for r in 1:NR
        yput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r])
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, ::Nothing) where {NR,T<:Complex}
    for r in 1:NR
        ysput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r]...)
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, rows::Int) where {NR,T<:Real}
    for r in 1:NR
        store_rows(accs[r], pointer(b, i, js[r]), rows)
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, rows::Int) where {NR,T<:Complex}
    for r in 1:NR
        store_rows(interleave(accs[r]...), Ptr{real(T)}(pointer(b, i, js[r])), 2rows)
    end
    return nothing
end
@inline store_rows(v::Vec{N}, p::Ptr, rows::Int) where {N} =
    store_lanes(v, p, lane_mask(Val(N), rows))

# The widened vectorized product: the vectorized product in the compute type
# `S` on copies of the triangle of `A` and of `B` in the workspace, converted
# exactly, with columns with unit stride for every layout of `A` and `B`; the
# copy of `B` is then stored into `B`, each element rounded once. The bits
# are those of `Vectorized` in `S` on arrays with unit stride of the converted
# values, rounded to the element type of `B`.
@noinline function trmm_widened!(alg::Widened{F,<:Vectorized}, left::Bool, upper::Bool,
                                 fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
                                 B::AbstractMatrix, m::Int, n::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B)
    k = left ? m : n
    GC.@preserve ws begin
        base = UInt(pointer(ws, firstindex(ws)))
        offset_a = aligned_offset(base, 64)
        offset_b = offset_a + cld(k * k * sizeof(S), 64) * 64
        Ac = workspace_matrix(S, ws, offset_a, k, k)
        Bc = workspace_matrix(S, ws, offset_b, m, n)
        copy_triangle_converted!(Ac, A, !upper, unit, k)
        copy_converted!(Bc, B, m, n)
        if left
            trmm_left!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        else
            trmm_right!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        end
        copy_converted!(B, Bc, m, n)
    end
    return nothing
end

default_algorithm(::typeof(trmm!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_triangular(T)

# The depth and the underflow weight: those of trmv! for the order of A,
# plus the scaling by α, one rounding, which multiplies the earlier ones;
# `Packed` has the bits, and so the bounds, of `Reference`.
rounding_depth(::typeof(trmm!), ::Packed, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, Reference(), T, k)
underflow_weight(::typeof(trmm!), ::Packed, ::Type{T}, α::Number, k::Integer) where {T<:Number} =
    underflow_weight(trmm!, Reference(), T, α, k)
rounding_depth(::typeof(trmm!), ::BySize, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, default_triangular(T), T, k)
underflow_weight(::typeof(trmm!), ::BySize, ::Type{T}, α::Number,
                 k::Integer) where {T<:Number} =
    underflow_weight(trmm!, default_triangular(T), T, α, k)
function rounding_depth(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                        k::Integer) where {T<:Number}
    check_dims(k)
    k == 0 && return 0
    return rounding_depth(trmv!, alg, T, k) + 1
end
function underflow_weight(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                          α::Number, k::Integer) where {T<:Number}
    check_dims(k)
    αT = convert_scalar(:trmm!, :α, T, α)
    k == 0 && return 0
    w = Float64(underflow_weight(trmv!, alg, T, k))
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        return add_up(mul_up(mul_up(SQRT2_UP, a), w), mul_up(2.0, SQRT2_UP))
    end
    return add_up(mul_up(up(abs(αT)), w), 1.0)
end
