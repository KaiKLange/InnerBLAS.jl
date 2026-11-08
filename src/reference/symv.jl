# Reference kernel of `symv!` and `hemv!`: the reference `gemv!` with `'N'`
# on the symmetric or Hermitian matrix given by one triangle.
#
# Evaluation: for each output element i, the sum `s` over j = 1, ..., n in
# increasing order, accumulated from zero with `fma_dot` on real components
# as in the reference `gemv!`, of `M[i, j] x[j]`, where `M[i, j]` is the
# stored element `A[i, j]` in the triangle, and the stored element `A[j, i]`
# of the other triangle, conjugated for `hemv!` after the conversion to the
# real type of the compute type; the diagonal of `hemv!` with a complex `A`
# is the real part of `A[i, i]` with a zero imaginary part, a complex number
# as the dense Hermitian matrix holds it, whose product takes the zero terms
# of a complex product. A real `A` is symmetric, and its diagonal stays real.
# The store is that of the reference `gemv!`. Each element thus receives the
# operations of the reference `gemv!` on the dense matrix, and its bits.
#
# Rounding depth and underflow weight: those of `gemv!` with k = n columns.

function symv_kernel!(alg::ReferenceAlgorithm, ::Layout, uplo::UpLo, herm::Val, α::Number,
                      A::AbstractMatrix, x::AbstractVector, β::Number, y::AbstractVector,
                      n::Int, ::Union{Workspace,Nothing})
    S = widened(alg, accumulator_type(eltype(A), eltype(x), eltype(y)))
    R = real(S)
    upper = uplo isa Upper
    negzero = beta_zero_term(α, S, typeof(scale(β, zero(eltype(y)))))
    @inbounds for i in 1:n
        s = zero(S)
        for j in 1:n
            s = fma_dot(s, symmetric_element(R, herm, upper, A, i, j), widen_to(R, x[j]))
        end
        t = exact_zero(β) ? negzero : scale(β, y[i])
        y[i] = store_value(eltype(y), fma_axpy(α, s, t))
    end
    return nothing
end

# Element (i, j) of the symmetric or Hermitian matrix in the real type `R`:
# the stored element of the triangle, the stored element of the other
# triangle conjugated for the Hermitian case, and in that case the real part
# of a complex diagonal with a positive-zero imaginary part. A real stored
# element is returned as it is.
@inline function symmetric_element(::Type{R}, herm::Val, upper::Bool, A::AbstractMatrix,
                                   i::Int, j::Int) where {R}
    stored = upper ? i <= j : i >= j
    # Select the stored address before loading; the opposite triangle need
    # not contain valid values or accessible memory.
    a = widen_to(R, stored ? @inbounds(A[i, j]) : @inbounds(A[j, i]))
    (herm === Val(true) && !(a isa Real)) || return a
    i == j && return complex(real(a), zero(R))
    return stored ? a : conj(a)
end

rounding_depth(::SymvKernel, alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(gemv!, Reference(), T, n, n)
underflow_weight(::SymvKernel, alg::Algorithm, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(gemv!, Reference(), T, α, n, n)
