"""
    InnerBLAS.trmm!(side, uplo, transA, diag, α, A, B[, alg]) -> B

Overwrite `B` with `α*op(A)*B` for `side == 'L'` or `α*B*op(A)` for
`side == 'R'`, the triangular matrix product of the BLAS `trmm`, where
`op(A)` is `A`, its transpose or its conjugate transpose for `transA` in
`'N'`, `'T'` and `'C'`, `A` is triangular of the order of the rows (`'L'`)
or the columns (`'R'`) of `B` with its stored triangle given by `uplo`,
`'U'` or `'L'`, and `diag == 'U'` gives it an implicit unit diagonal, which
is not read. The other triangle is not read. `A` must not alias `B`.

The kernel computes in `T`, the promotion of the element types of `A` and
`B`, with `α` converted as in [`gemv!`](@ref). Each column of `B` for
`side == 'L'` takes the product of [`trmv!`](@ref)`(uplo, transA, diag, A,
column, alg)`: the bits of the reference order for `transA == 'N'`, the
inner products from the diagonal outward, and for the transposed flags
those of the algorithm's inner products in lanes, as `trmv!` states them.
For `side == 'R'`, each element `B[i, j]` is the inner product of row `i`
of `B` with column `j` of `op(A)` from the diagonal outward, accumulated
from zero with `fma_dot` in the order of the reference `trmv!` on the row
with the transposed flag, for every algorithm: the vectorized algorithms
take the columns of `B` in the order that keeps the inputs of each
column unread, so the product runs in place without a workspace. Each
element is then scaled by `α` with `scale`. An explicit
[`Reference`](@ref) gives the reference order for every side and flag.

With `α == 0` after conversion, `B` is overwritten with zeros without
reading `A` or `B`. An empty `B` returns `B`. Raises a `DimensionMismatch`
if `A` is not square of the order of the rows or columns of `B`, and an
`ArgumentError` for an invalid flag, for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when `T` is real, for a `B` that cannot hold values of `T`,
and for an algorithm that `trmv!` does not accept. `alg` defaults to
[`default_algorithm(trmm!, A, B)`](@ref default_algorithm), that of
`trmv!`.
"""
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               alg::Algorithm=default_algorithm(trmm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, alg)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       alg::Algorithm)
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    check_algorithm(:trmm!, alg, A, B)
    T = compute_type(alg, A, B)
    check_result_type(:trmm!, T, B, :B)
    αT = convert_scalar(:trmm!, :α, T, α)
    (m == 0 || n == 0) && return B
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return B
    end
    if left
        trmm_left!(alg, upper, fa, unit, αT, A, B, m, n)
    else
        trmm_right!(alg, upper, fa, unit, αT, A, B, m, n)
    end
    return B
end

@noinline throw_trmm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trmm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))

# The kernel of every algorithm: the product of trmv! on each column (side
# 'L') or row (side 'R') of B, then the scaling by α with scal!, which
# converts α to the compute type of a widened algorithm. The reference
# algorithm runs the reference trmv!.
@noinline function trmm_left!(alg::Algorithm, upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                              A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int)
    lower = op_lower(upper, fa)
    @inbounds for j in 1:n
        x = view(B, :, j)
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, m)
        exact_one(α) || scal!(α, x, alg)
    end
    return nothing
end
# Side 'R' with a reference algorithm: the row times op(A) as op(A)^T
# times the row, by the reference trmv! with the transposed flag, and for
# the conjugate transpose the conjugated row with 'N', conjugated back,
# which gives the operations of the direct product with A^H.
@noinline function trmm_right!(alg::ReferenceAlgorithm, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int)
    fb = fa isa NoTrans ? Trans() : NoTrans()
    lower = op_lower(upper, fb)
    @inbounds for i in 1:m
        x = view(B, i, :)
        fa isa ConjTrans && conj_vector!(x, n)
        trmv_kernel!(alg, layout(A, x), lower, unit, fb, A, x, n)
        fa isa ConjTrans && conj_vector!(x, n)
        exact_one(α) || scal!(α, x, alg)
    end
    return nothing
end

# Side 'R' with a vectorized algorithm: the column form of the same order.
# Column j of the product accumulates `op(A)[p, j]` times column p of B for
# p from the diagonal outward, each element from positive zero with
# `fma_dot`, the operations of the reference trmv! on the rows; the
# columns run from the last for an upper op(A) and from the first for a
# lower one, so that every input column is still unread, and the diagonal
# term is accumulated first, in place. A real type takes axpy! for the
# off-diagonal terms, whose element is the same `fma`.
@noinline function trmm_right!(alg::Vectorized, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int)
    T = eltype(B)
    R = real(T)
    opupper = !op_lower(upper, fa)
    @inbounds for j in (opupper ? (n:-1:1) : (1:n))
        d = unit ? one(R) : op_widened(fa, R, A, j, j)
        y = view(B, :, j)
        @simd for i in 1:m
            y[i] = fma_dot(zero(T), d, y[i])
        end
        for p in (opupper ? ((j - 1):-1:1) : ((j + 1):n))
            a = op_widened(fa, R, A, p, j)
            x = view(B, :, p)
            if T <: Real
                axpy!(a, x, y, alg)
            else
                @simd for i in 1:m
                    y[i] = fma_dot(y[i], a, x[i])
                end
            end
        end
        exact_one(α) || scal!(α, y, alg)
    end
    return nothing
end

@inline function conj_vector!(x::AbstractVector, n::Int)
    @inbounds for i in 1:n
        x[i] = conj(x[i])
    end
    return nothing
end

default_algorithm(::typeof(trmm!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_triangular(T)

# The depth and the underflow weight: those of trmv! for the order of A,
# plus the scaling by α, one rounding, which multiplies the earlier ones.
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
