"""
    InnerBLAS.trsm!(side, uplo, transA, diag, α, A, B[, ws][, alg]) -> B

Overwrite `B` with the solution `X` of `op(A)*X = α*B` (`side = 'L'`) or
`X*op(A) = α*B` (`side = 'R'`), where `A` is triangular.

`uplo` is `'U'` if `A` is upper triangular and `'L'` if it is lower
triangular; only that triangle of `A` is read. `transA` is `'N'`, `'T'` or
`'C'` for `op(A)` equal to `A`, its transpose or its adjoint, and `diag` is
`'U'` for a unit diagonal, which is not read, or `'N'` otherwise. Lowercase
letters are accepted. `A` is `m × m` for `side = 'L'` and `n × n` for
`side = 'R'`, where `B` is `m × n`.

The kernel computes in `T`, the promotion of the element types of `A` and
`B`, which must have floating-point components. `α` is converted to `real(T)`
if real and to `T` otherwise. Each element of `X` is computed by
substitution: with `op(A)` lower triangular and `side = 'L'`, the element
`(i, j)` starts from `t = α*B[i, j]`, then subtracts `op(A)[i, p]*X[p, j]`
for `p = 1, ..., i - 1` in this order, each with explicit `fma` on real
components (`fma_dot` with the negated first factor), and is then `t` divided
by `op(A)[i, i]` (`divide`), or `t` itself for a unit diagonal. An upper
triangular `op(A)` takes the rows from the last, and subtracts the terms
`p = m, ..., i + 1`. For `side = 'R'` the columns take the same roles: the
element `(i, j)` subtracts `X[i, p]*op(A)[p, j]` over the columns `p` before
`j` in the order of the substitution, from the first column for an upper
triangular `op(A)` and from the last for a lower triangular one. With
`α == 1` the start is `B[i, j]` itself. Complex division takes Smith's
algorithm with explicit `fma` (`divide`), not Base's.

If the output element type is narrower than `T`, each solved value is
rounded on storage and later substitutions use that stored value. Complex
division uses Smith's formula with fused operations. It is not fully scaled:
extreme finite or infinite divisors can produce intermediate overflow or NaN
even when a finite quotient exists.

These are the operations of every algorithm: [`Reference`](@ref) evaluates
them element by element, and a blocked driver keeps the order of the terms of
every element and so its bits.

With `α == 0`, `B` is set to zero without being read, and `A` is not read. If
`B` is empty, nothing is read or written. A zero on a diagonal that is read
gives infinite or NaN elements, as division by zero does; it is not checked.
`B` must not alias `A`. A supplied workspace must not alias either operand
and must be exclusive to this call.

Raises a `DimensionMismatch` if `A` is not square or does not have the order
that `side` requires, and an `ArgumentError` for an invalid flag, for arrays
with offset axes, with element types that are not concrete or a compute type
whose components are not floating-point numbers, for a complex `α` with a
nonzero imaginary part when `T` is real, and for a `B` that cannot hold
values of `T`. `alg` defaults to [`default_algorithm(trsm!, A, B)`](@ref
default_algorithm): for arrays of one BLAS element type a [`Sided`](@ref) of
two [`BySize`](@ref), on the left that of `gemm!` and on the right one with
the same accumulators as 2 vectors of rows by 3 columns, whose packed
algorithm for a complex type holds the same rows in one vector of 64 bytes.
Each runs its
[`Packed`](@ref) algorithm with a workspace `ws` of
[`trsm_workspace_size`](@ref) bytes for a `B` that reaches its
[`TrsmThreshold`](@ref) for the flag of `op(A)` ([`TRSM_THRESHOLDS`](@ref)):
by its size, by the stride of its columns, by their alignment, or on the
left by its size with an order of `A` above the `kc` of the packed
algorithm. On the right it also runs it for an order of `A` above `kc` with
`B` of at least 32 rows and [`TRSM_RIGHT_ORDER_ELEMENTS`](@ref) elements.
Other calls run its [`Unpacked`](@ref) tile; other arrays take
[`Reference`](@ref). A short workspace raises an `ArgumentError` before `B` is written.

Every algorithm gives the bits of `Reference`, except for the sign and
payload of NaN results: each subtracts the terms of every element one at a
time in the order of the substitution. `Unpacked{W,R,NR,KU}` solves tiles of
`R W` rows and `NR` columns of `B`, each of which subtracts the terms of the
unknowns solved before it with the register tile of `gemm!` and then solves
its own unknowns; with `op(A)` transposed on the left, a tile over a whole
block of rows reads `W` steps of `W` rows as vectors and transposes them in
registers, as `trsv!` does; its remaining steps and a partial last block read
one element at a time. A `B` of one column on the left, and of one row on
the right, takes the vectorized kernel of `trsv!` instead,
whose elements receive the same operations; for a complex row, with the
factors of each product in the order of `trsm!`. Two or more columns on the
left with `op(A) = A` take the column form of `trsv!` on groups of up to four
of them from an order of `A` that depends on the element type and the
number of columns, with the same operations; so do the columns that remain
after the groups of `NR` columns of the tiles, one column at every order and
more from the order for that many columns, except below order 64 for more
than one column of a real type or of a unit diagonal, and for one column of
a real type with a unit diagonal. On the right, the complex tile
of two vectors of 32 bytes by at most 3 columns, the default one, holds its
rows in one vector of 64 bytes from an order of `A` of
[`TRSM_RIGHT_WIDE_ORDER`](@ref), and at every order with a unit diagonal.
`Packed{W,R,NR,KU}(mc, kc, nc)`, which requires
a workspace, solves blocks of `kc` rows (side 'L') or columns (side 'R') of
`B` with these tiles, and subtracts each solved block from the rest of `B`
with the tiles of `gemm!` on operands copied into micro-panels, blocks of
`mc` rows and `nc` columns. A `B` with unit-stride columns takes these
algorithms with an `A` of any layout on the left, with `Packed` (`BySize`
with a workspace packs at every size, the unpacked solve running the loops
of `Reference`), and with a strided `A` on the right, whose elements the
tiles read one at a time in every case. A strided `B` without unit-stride
columns takes the tiles of `Unpacked` with either algorithm when `A` has
unit-stride columns, loading and storing its elements one at a time; on the
right they solve the rows of `B` as the columns of `transpose(B)`, with the
factors of each product in the order of `trsm!`. Other arrays run the loops
of `Reference`. [`Widened{F}`](@ref Widened) over `Unpacked`, `Packed`,
`BySize` or a `Sided` of them solves copies of the triangle of `A` and of
`B` in `promote_type(F, T)` in a workspace, required for `Unpacked` and
`Packed`, and rounds each
unknown to the element type of `B` as it solves it, with the bits of
`Widened{F}(Reference())`; `BySize` without a workspace runs
`Widened{F}(Reference())`.
"""
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               alg::Algorithm=default_algorithm(trsm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trsm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trsm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm=default_algorithm(trsm!, A, B))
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
For [`Widened{F}`](@ref Widened) of `Unpacked` or `Packed`, that of the
inner algorithm in the compute type and the copies of `A` and `B` in it,
each at a 64-byte boundary; of `BySize`, that of its widened packed
algorithm when it packs for some flag and layout, and of its widened
unpacked algorithm otherwise.
`alg` defaults to the default algorithm for arrays of element type `T`.
Negative dimensions, an invalid side, or a required byte count that does
not fit `Int` raise an `ArgumentError`, and an algorithm that `trsm!`
rejects for arrays of element type `T` raises the `ArgumentError` of
`trsm!`.
"""
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=default_trsm(T)) where {T}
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
    left = side isa Bool ? side : side === Val(true)
    m, n, T, αT = trsm_entry(left, α, A, B, alg)
    trsm_requires_workspace(alg) && ws === nothing && throw_trsm_workspace(alg)
    ws === nothing ||
        check_workspace(:trsm!, ws, trsm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    (m == 0 || n == 0) && return B
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return B
    end
    flags = TrsmFlags(side, op_lower(upper, fa) == left, unit)
    trsm_kernel!(alg, layout(A, B), flags, fa, αT, A, B, m, n, ws)
    return B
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
