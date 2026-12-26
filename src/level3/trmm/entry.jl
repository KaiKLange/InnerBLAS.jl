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
for a real type and from 2048 for a complex one. On x86-64 a `BySize` whose
packed tile is the first of the register file `:avx512`, as that of
`gemm_profile(T, :avx512)`, also packs the complex left products of the
orders of `TRMM_LEFT_TILE_PACK`, with `op(A)` stored, transposed or
conjugated: all of them use the reference order. Explicit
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
                       ws::Union{Workspace,Nothing}, alg::Algorithm,
                       ::Val{Arch}=Val(Sys.ARCH)) where {Arch}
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
        check_workspace(:trmm!, ws, trmm_workspace_bytes(T, left ? 'L' : 'R', m, n, alg, Arch))
    (m == 0 || n == 0) && return B
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B)
        GC.@preserve A B begin
            a, b = canonical_matrix(A), canonical_matrix(B)
            trmm_arrays!(alg, left, upper, fa, unit, αT, a, b, m, n, ws, T, Arch)
        end
    else
        @inline trmm_arrays!(alg, left, upper, fa, unit, αT, A, B, m, n, ws, T, Arch)
    end
    return B
end

# The quick path and the products of `trmm_checked!` after its checks.
function trmm_arrays!(alg::Algorithm, left::Bool, upper::Bool, fa::OpFlag, unit::Bool,
                      αT, A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int,
                      ws::Union{Workspace,Nothing}, ::Type{T},
                      arch::Symbol=Sys.ARCH) where {T}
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
           trmm_packs(trmm_gemm(alg, eltype(B)).packed, eltype(B), left, fa, m, n,
                      column_bytes(layout(B), B), column_bytes(layout(A), A),
                      columns_aligned(layout(B), B), arch)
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
others. The products that a `BySize` packs depend on its packed tile and
on the architecture of the host (`TRMM_LEFT_TILE_PACK`). For `side = 'L'` the blocks are those of the rule `left_blocks` of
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
trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                    alg::Algorithm=plain_algorithm()) where {T} =
    trmm_workspace_bytes(T, side, m, n, alg, Sys.ARCH)

# The query of `trmm_workspace_size` for the architecture `arch`, by which
# the packing rules of a profile tile hold (`trmm_tile_packs`).
function trmm_workspace_bytes(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Algorithm, arch::Symbol) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    check_triangular_algorithm(:trmm!, alg, NoElements{T}())
    left = side_flag(side)
    if alg isa Packed ||
       (alg isa Union{Vectorized,BySize} &&
        trmm_packs_some(trmm_gemm(alg, T).packed, T, left, m, n, arch))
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

# The same query for a caller whose calls all have the flag `fa` of op(A).
# On the left, a `Vectorized` or a `BySize` packs by the flag (`trmm_packs`):
# the query is 0 where no product with `fa` packs, which such a caller runs
# without the workspace, and the bytes of the query without the flag
# otherwise, which `trmm!` requires of every workspace. On the right, and
# for the other algorithms, it is the query without the flag.
function trmm_workspace_bytes(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Algorithm, arch::Symbol, fa::OpFlag) where {T}
    bytes = trmm_workspace_bytes(T, side, m, n, alg, arch)
    (bytes > 0 && side_flag(side) && alg isa Union{Vectorized,BySize}) || return bytes
    return trmm_packs(trmm_gemm(alg, T).packed, T, true, fa, m, n, 0, 0, true, arch) ? bytes : 0
end
# Whether a left product with the flag `fa` takes the workspace of a caller
# that sizes it by the query with the flag: every product but that of a
# `Vectorized` or a `BySize` that packs none with `fa` at this size, whose
# query is 0 and which runs the same route without a workspace.
trmm_takes_workspace(::Type{T}, m::Integer, n::Integer, alg::Algorithm,
                     fa::OpFlag) where {T} =
    !(alg isa Union{Vectorized,BySize}) ||
    trmm_workspace_bytes(T, 'L', m, n, alg, Sys.ARCH, fa) > 0

@noinline throw_trmm_workspace_dims(side, m, n) =
    throw(ArgumentError("trmm_workspace_size: dimensions must be nonnegative and the byte " *
                        "count must fit Int; got side=$side, m=$m, n=$n"))

# A bound on `trmm_workspace_size` with `alg` for `B` of `m × n` and of every
# smaller size: the query with the blocks of the packed algorithm in place of
# those of a rule `left_blocks`. The query with a rule is no such bound,
# since the rule can give a product of fewer columns larger blocks. Nor is
# a query of 0 where a rule by the tile (`trmm_tile_packs`) packs a product
# of fewer rows: with `n` columns it packs one of `min(m, 4n)` or of
# `min(m, n)` rows if any.
function trmm_shapes_bound(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                           alg::Algorithm) where {T}
    bytes = trmm_workspace_size(T, side, m, n, alg)
    alg isa Union{Vectorized,BySize} || return bytes
    p = trmm_gemm(alg, T).packed
    if bytes == 0
        rows = n >= cld(m, 4) ? m : 4n
        (side_flag(side) && (trmm_tile_packs(p, T, true, NoTrans(), rows, n) ||
                             trmm_tile_packs(p, T, true, Trans(), rows, n) ||
                             trmm_tile_packs(p, T, true, Trans(), min(m, n), n))) ||
            return bytes
    end
    return trmm_workspace_size(T, side, m, n, p)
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
