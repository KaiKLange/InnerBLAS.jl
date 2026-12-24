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
stored once, so narrower output storage receives one rounding. The depth
of scaling is one for real `T` and up to two for complex `T`. With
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
    fast = task_algorithm(alg, A, B)
    if fast isa Fast
        dims = (side, size(B)...)
        takes_task_workspace(trmm!, fast, dims, A, B) &&
            return with_task_workspace(trmm!, fast, eltype(B), dims, side, uplo, transA,
                                       diag, α, A, B)
    end
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix)
    a = plain_scalar(:trmm!, :α, α, A, B)
    return trmm!(side, uplo, transA, diag, a, A, B, plain_algorithm(trmm!, A, B))
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:trmm!, :α, α, A, B)
    return trmm!(side, uplo, transA, diag, a, A, B, ws, plain_algorithm(trmm!, A, B))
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
        trmm_packed!(trmm_packed_algorithm(trmm_gemm(alg, eltype(B)), eltype(B), left, m, n),
                     trmm_lanes(alg, eltype(B)), left, upper, fa, unit, αT, A, B, m, n, ws)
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
those of the default `gemm!`, and for [`BySize`](@ref), those of its own
packed algorithm, for the products that they pack, and 0 for the
others. For `side = 'L'` the blocks are those of the rule `left_blocks` of
that `BySize` where the rule applies to `m` and `n`
([`PackedBlocks`](@ref)): the call runs these blocks, and the query returns
their bytes, which are the least that the call accepts and no more than
those of the packed algorithm. With a rule the query is not monotone in the
dimensions, since a product of more columns can take smaller blocks: a
workspace for calls of several sizes takes the largest of their queries.
For [`Fast`](@ref), the query covers every path that its thresholds
can select at these dimensions, including paths for other transpose flags
or layouts. [`Reference`](@ref) needs no workspace. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the
default algorithm for arrays of element type `T`. Negative dimensions, an
invalid side, or a byte count that does not fit `Int` raise an
`ArgumentError`, and an algorithm that `trmm!` rejects for arrays of
element type `T` raises the `ArgumentError` of `trmm!`.
"""
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=plain_algorithm()) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    check_triangular_algorithm(:trmm!, alg, NoElements{T}())
    left = side_flag(side)
    if alg isa Packed || (alg isa Union{Vectorized,BySize} && trmm_packs_some(T, left, m, n))
        p = alg isa Packed ? alg : trmm_packed_algorithm(trmm_gemm(alg, T), T, left, m, n)
        total = trmm_packed_bytes(T, p, left, m, n)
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

# A bound on `trmm_workspace_size` with `alg` for `B` of `m × n` and of every
# smaller size: the query with the blocks of the packed algorithm in place of
# those of a rule `left_blocks`. The query with a rule is no such bound,
# since the rule can give a product of fewer columns larger blocks.
function trmm_shapes_bound(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                           alg::Algorithm) where {T}
    bytes = trmm_workspace_size(T, side, m, n, alg)
    (bytes > 0 && alg isa Union{Vectorized,BySize}) || return bytes
    return trmm_workspace_size(T, side, m, n, trmm_gemm(alg, T).packed)
end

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
