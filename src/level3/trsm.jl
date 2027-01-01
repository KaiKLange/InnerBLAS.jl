"""
    InnerBLAS.trsm!(side, uplo, transA, diag, α, A, B[, ws][, alg]) -> B

Overwrite `B` with `X` solving `op(A)*X = α*B` for `side = 'L'`, or
`X*op(A) = α*B` for `side = 'R'`.

`A` is triangular of order `size(B, 1)` on the left or `size(B, 2)` on
the right. `uplo = 'U'` or `'L'` selects its stored triangle; the other
triangle is not read. `transA = 'N'`, `'T'` or `'C'` selects the stored
matrix, transpose or adjoint. `diag = 'U'` supplies an implicit unit
diagonal that is not read; `'N'` reads it. Lowercase flags are accepted.

The compute type `T` promotes the element types of `A` and `B` and must
have floating-point components. Real `α` converts to `real(T)` and complex
`α` to `T`. With `α == 0` after conversion, write zeros without reading
`A` or `B`. An empty `B` is untouched. A read zero pivot produces the
infinities or NaNs of division by zero; there is no singularity check.
`B` must not alias `A`.

For a lower left solve, each element starts at `α*B[i,j]` (at `B[i,j]`
when `α == 1`), subtracts `op(A)[i,p]*X[p,j]` for increasing `p < i`
with explicit `fma` on real components, and divides by the diagonal unless
it is implicit. An upper left solve visits rows and terms in decreasing
order. Right solves visit columns: increasing for an upper `op(A)`,
decreasing for a lower one, subtracting `X[i,p]*op(A)[p,j]` in that order.
Complex division uses Smith's formula with fused operations. It is not
fully scaled: extreme finite or infinite divisors can overflow intermediates
or produce NaN even when a finite quotient exists.

Each solved value rounds to the storage type of `B`; later substitutions
use that stored value. Reference and the reproducible tiled algorithms
preserve this substitution order and give the same bits, apart from the
unspecified sign and payload of NaNs. [`Fast`](@ref) may instead select a
blocked association while preserving compute precision and exceptional-value
handling.

[`Unpacked`](@ref) solves register tiles directly from the operands.
[`Packed`](@ref) requires a byte workspace, solves blocks of `kc` unknowns,
and subtracts the solved terms with GEMM tiles. [`BySize`](@ref) selects
between these paths using [`TRSM_THRESHOLDS`](@ref). A left solve of
`Float32` arrays by the unpacked tiles or by BySize runs a right tile on
the rows of `B` for the shapes of [`TRSM_LEFT_ROWS`](@ref). On x86-64 a
BySize whose packed algorithm has the first `:avx512` tile runs that tile
in this form for the shapes that `TRSM_LEFT_ROWS` states, and solves the
`Float64` shapes of [`TRSM_PROFILE_ROWS`](@ref) in the same form, so an
explicit BySize states the tile of this form with its packed tile. The bits
are those of the reference with every tile. A call without an algorithm runs [`Fast`](@ref). The reproducible default for arrays
of one BLAS element type is a [`Sided`](@ref) pair of BySize algorithms;
other arrays use [`Reference`](@ref). On the unpacked path, single
right-hand sides use TRSV, with factor order adjusted for complex right
solves; BySize with a workspace packs them when its thresholds select the
packed path. Layouts unsupported
by a tiled path use reference loops.

[`Widened{F}`](@ref Widened) over Unpacked, Packed, BySize or a Sided pair
copies the stored triangle and right-hand side into
`promote_type(F, T)` in the workspace. Every solved unknown still rounds
to `eltype(B)` before reuse, matching widened Reference. Unpacked and
Packed require this workspace; widened BySize without one uses widened
Reference.

Size the workspace with [`trsm_workspace_size`](@ref). It must be exclusive
to the call and must not alias either operand. A missing required workspace
or one below the mandatory minimum raises `ArgumentError` before `B` is written.
Raises `DimensionMismatch` for incompatible dimensions, and `ArgumentError`
for invalid flags, offset axes, nonconcrete or unsupported element types,
a complex scalar with a nonzero imaginary part in a real computation, an
unsupported algorithm, or an output type that cannot represent the result's
real or complex kind.
"""
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix, alg::Algorithm)
    fast = task_algorithm(alg, A, B)
    if fast isa Fast
        dims = (side, size(B)...)
        takes_task_workspace(trsm!, fast, dims, A, B) &&
            return with_task_workspace(trsm!, fast, eltype(B), dims, side, uplo, transA,
                                       diag, α, A, B)
    end
    upper = uplo_flag(uplo) isa Upper
    return trsm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix)
    a = plain_scalar(:trsm!, :α, α, A, B)
    return trsm!(side, uplo, transA, diag, a, A, B, plain_algorithm(trsm!, A, B))
end
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace)
    a = plain_scalar(:trsm!, :α, α, A, B)
    return trsm!(side, uplo, transA, diag, a, A, B, ws, plain_algorithm(trsm!, A, B))
end
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm)
    upper = uplo_flag(uplo) isa Upper
    return trsm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, ws, alg)
end

"""
    trsm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `trsm!` with the algorithm `alg` needs
for `B` of size `m × n` in the compute type `T`, with `A` of order `m` for
`side = 'L'` and `n` for `side = 'R'`: for [`Packed`](@ref), that of
`gemm!` for an `m × n` product with inner dimension the order of `A`,
[`gemm_workspace_size`](@ref)`(T, m, n, k, alg)`, and a copy of the diagonal
block of `op(A)` (side 'L') or of a block of `B` (side 'R'), at a
64-byte boundary. With `kb = min(kc, k)` and `rows = kb` on the left or
`min(mc, m)` on the right, this copy uses `(8*cld(rows, 8) + 8)*kb`
elements. For [`BySize`](@ref), that
of its packed algorithm when it takes it with some flag of `op(A)` and some
layout of `B` (`trsm_packs`), and 0 otherwise; for [`Sided`](@ref), that of
its algorithm for `side`; 0 for the reference and the unpacked algorithms.
With [`Fast`](@ref) on x86-64 and the first `:avx512` packed tile, the query
includes optional buffers for thin complex left solves with diagonal blocks
of 64 unknowns. The minimum for these solves is the query of the profile's
`BySize` algorithm. With less than the optional size they run unpacked.
For [`Widened{F}`](@ref Widened) of `Unpacked` or `Packed`, that of the
inner algorithm in the compute type and the copies of `A` and `B` in it,
each at a 64-byte boundary; of `BySize`, that of its widened packed
algorithm when it packs for some flag and layout, and of its widened
unpacked algorithm otherwise.
Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`.
Negative dimensions, an invalid side, or a required byte count that does
not fit `Int` raise an `ArgumentError`, and an algorithm that `trsm!`
rejects for arrays of element type `T` raises the `ArgumentError` of
`trsm!`.
"""
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=plain_algorithm()) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trsm_workspace_dims(side, m, n)
    alg isa Sided &&
        return trsm_workspace_size(T, side, m, n,
            side_flag(side) ? trsm_side_algorithm(alg, Val(true)) :
                              trsm_side_algorithm(alg, Val(false)))
    check_trsm_algorithm(alg, NoElements{T}())
    alg isa BySize &&
        return trsm_packs_some(alg, T, side_flag(side), m, n) ?
               trsm_workspace_size(T, side, m, n, alg.packed) : 0
    alg isa Packed || return 0
    total = Int128(product_workspace_size(:trsm_workspace_size, T, m, n, k, alg)) +
            trsm_diagonal_bytes(T, alg, side_flag(side), m, n) + 63
    total <= typemax(Int) || throw_trsm_workspace_dims(side, m, n)
    return Int(total)
end

# A `Sided` algorithm runs the algorithm of the side of the call, with the
# side as a type; its algorithm for that side may itself be a `Sided` one, or
# `Tuned` (`src/tuned.jl`), which resolve the same way before the checks.
const SidedSolve = Union{Sided,Widened{F,<:Sided} where F}
trsm_checked!(left::Bool, upper::Bool, fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
              B::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::SidedSolve) =
    left ? trsm_checked!(Val(true), upper, fa, unit, α, A, B, ws, alg) :
           trsm_checked!(Val(false), upper, fa, unit, α, A, B, ws, alg)
trsm_checked!(side::Union{Val{true},Val{false}}, upper::Bool, fa::OpFlag, unit::Bool,
              α::Number, A::AbstractMatrix, B::AbstractMatrix, ws::Union{Workspace,Nothing},
              alg::SidedSolve) =
    trsm_checked!(side, upper, fa, unit, α, A, B, ws, trsm_side_algorithm(alg, side))

# The checks of the entry point before the workspace, as `gemm_entry`, with
# the support of the solve by the compute type (`solve_supported`).
function trsm_entry(left::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                    alg::Union{Algorithm,Nothing})
    check_arrays(:trsm!, A, B)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trsm_dims(left, size(A), size(B))
    alg === nothing || check_trsm_algorithm(alg, A, B)
    T = alg === nothing ? compute_type(A, B) : compute_type(alg, A, B)
    solve_supported(T) || throw_solve_type(:trsm!, T)
    check_result_type(:trsm!, T, B, :B)
    αT = convert_scalar(:trsm!, :α, T, α)
    return (m, n, T, αT)
end

function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    return trsm_checked!(side, upper, fa, unit, α, A, B, ws, alg, false)
end
# With `sized`, the caller has checked `ws` against the query of this call
# with `alg`, as `potrs!` and `getrs!` do once for their two solves.
function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm, sized::Bool)
    left = side isa Bool ? side : side === Val(true)
    m, n, T, αT = trsm_entry(left, α, A, B, alg)
    trsm_requires_workspace(alg) && ws === nothing && throw_trsm_workspace(alg)
    (ws === nothing || sized) ||
        check_workspace(:trsm!, ws, trsm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    (m == 0 || n == 0) && return B
    # Views and matrices in a workspace run on canonical matrices
    # (`runs_canonical`), so that they share one compiled driver.
    if runs_canonical(A, B)
        GC.@preserve A B begin
            a, b = canonical_matrix(A), canonical_matrix(B)
            trsm_arrays!(alg, side, upper, fa, unit, αT, a, b, m, n, ws)
        end
    else
        @inline trsm_arrays!(alg, side, upper, fa, unit, αT, A, B, m, n, ws)
    end
    return B
end

# The quick path and the solve of `trsm_checked!` after its checks.
function trsm_arrays!(alg::Algorithm, side::Union{Bool,Val{true},Val{false}},
                      upper::Bool, fa::OpFlag, unit::Bool, αT, A::AbstractMatrix,
                      B::AbstractMatrix, m::Int, n::Int, ws::Union{Workspace,Nothing})
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return nothing
    end
    left = side isa Bool ? side : side === Val(true)
    flags = TrsmFlags(side, op_lower(upper, fa) == left, unit)
    trsm_kernel!(alg, layout(A, B), flags, fa, αT, A, B, m, n, ws)
    return nothing
end

# The widened unpacked solve also requires a workspace, for its copies of A
# and B in the compute type.
trsm_requires_workspace(alg::Algorithm) = requires_workspace(alg)
trsm_requires_workspace(::Widened{F,<:Unpacked}) where {F} = true

@noinline throw_trsm_workspace(alg::Algorithm) =
    throw(ArgumentError("trsm!: $(nameof(typeof(alg))) needs a workspace of trsm_workspace_size bytes"))

@noinline throw_trsm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trsm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))


# The algorithms of `trsm!`; `Checked` and `Saturating` are not among them,
# since a solve needs floating-point components (`solve_supported`).
check_trsm_algorithm(::Union{Reference,Widened{<:AbstractFloat,Reference}},
                     arrays::AbstractArray...) = nothing
check_trsm_algorithm(::Union{Unpacked,Packed,BySize}, arrays::AbstractArray...) =
    check_vectorized(:trsm!, arrays...)
check_trsm_algorithm(alg::Widened{<:AbstractFloat,<:Union{Unpacked,Packed,BySize}},
                     arrays::AbstractArray...) =
    check_vectorized(:trsm!, compute_type(alg, arrays...), arrays...)
check_trsm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(:trsm!, alg)

"""
    trsm_kernel!(alg, layout, flags::TrsmFlags, fa, α, A, B, m, n, ws)

Overwrite nonempty `B` of size `m × n` with the solution of
`op(A)*X = α*B` (`is_left(flags)`) or `X*op(A) = α*B` for the triangle of `A`
that `flags.forward` and `fa` give, with nonzero `α` converted to the
compute type. `ws` is a checked workspace of `trsm_workspace_size` bytes or
`nothing`. Methods are defined per algorithm.
"""
function trsm_kernel! end

@noinline throw_trsm_workspace_dims(side, m, n) =
    throw(ArgumentError("trsm_workspace_size: dimensions must be nonnegative and the byte count must fit Int; got side=$side, m=$m, n=$n"))
