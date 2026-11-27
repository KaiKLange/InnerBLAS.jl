# Reference kernel of `geqrf!`: the stated order of the Householder QR
# factorization, column by column, with scalar loops that reproduce the
# composition of the reference kernels of nrm2, scal!, gemv!('C') and gerc!
# that `Unblocked` runs.
#
# Evaluation of column j: `alpha = A[j, j]`, `xnorm` the reference nrm2 of
# the column below the diagonal, and the reflector of `householder`:
# `tau = 0` for a zero tail and a real `alpha`, which leaves the column;
# otherwise `beta = -copysign(hypot(real(alpha), imag(alpha), xnorm),
# real(alpha))`, `hypot(alpha, xnorm)` for a real type, `tau = (beta -
# alpha) / beta` with the parts divided separately, the tail scaled by
# `scale(divide(1, alpha - beta), x)`, the element of the reference scal!,
# and `A[j, j] = beta`. For each column c to the right: `w = conj(A[j, c])`,
# the term of the leading one of the reflector; when the tail is nonempty,
# the sum over the rows below the diagonal of `fma_dot(s, conj(A[i, c]),
# v_i)` from zero, added as `fma_axpy(1, s, w)`, the store of the reference
# gemv!('C') with `α = β = 1`; then `A[j, c] = fma_axpy(-conj(tau), conj(w),
# A[j, c])` and `A[i, c] = fma_axpy(-conj(tau), scale(conj(w), v_i), A[i,
# c])` below, the elements of the reference gerc!. The leading one is never
# written into the storage of the reflector.
#
# Accuracy test model: the columnwise residual uses a depth of
# `4 k (m + 4)` roundings for a real type and `8 k (m + 4)` for a complex
# one, `k = min(m, n)`, and an underflow weight equal to the depth.
# Counting the product, scaling and update of each reflector motivates
# these constants but does not prove them: reflector construction,
# departure from unitarity and propagation of absolute underflow errors
# also need bounds for the selected panel and block schedules. The theory's
# QR section states this scope; the implementation plan records the
# remaining a priori derivation. Exact a posteriori residual and
# orthogonality certificates are tested separately. Higham's general
# Householder stability theorem
# does not by itself establish these exact constants for this code.

function geqrf_kernel!(::Reference, A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int,
                       ::Union{Workspace,Nothing})
    return geqrf_reference!(A, tau, m, n)
end

function geqrf_reference!(A::AbstractMatrix, tau::AbstractVector, m::Int, n::Int)
    T = eltype(A)
    R = real(T)
    @inbounds for j in 1:min(m, n)
        xnorm = m > j ? nrm2(view(A, (j + 1):m, j), Reference()) : zero(R)
        beta, t, s = householder(A[j, j], xnorm)
        tau[j] = t
        iszero(t) && continue
        for i in (j + 1):m
            A[i, j] = scale(s, A[i, j])
        end
        A[j, j] = beta
        ct = conj(t)
        for c in (j + 1):n
            # The reflector's leading one is implicit: A[j, j] already holds
            # beta, so the leading contribution comes directly from A[j, c].
            w = conj(A[j, c])
            if m > j
                acc = zero(T)
                for i in (j + 1):m
                    acc = fma_dot(acc, conj(A[i, c]), A[i, j])
                end
                w = fma_axpy(one(R), acc, w)
            end
            cw = conj(w)
            A[j, c] = fma_axpy(-ct, cw, A[j, c])
            for i in (j + 1):m
                A[i, c] = fma_axpy(-ct, scale(cw, A[i, j]), A[i, c])
            end
        end
    end
    return nothing
end

# The reflector of a column: `(beta, tau, s)` for the diagonal element
# `alpha` and the norm `xnorm` of the tail, with `s` the scale of the tail.
# `tau = 0` for a zero tail and a real `alpha`: the reflector is the
# identity and the column is unchanged.
@inline function householder(alpha::T, xnorm::Real) where {T<:Number}
    R = real(T)
    if iszero(xnorm) && iszero(imag(alpha))
        return (alpha, zero(T), zero(T))
    end
    # Opposite signs keep alpha - beta away from cancellation when scaling
    # the reflector tail. For complex alpha, beta is still real.
    beta = T <: Complex ? -copysign(hypot(real(alpha), imag(alpha), xnorm), real(alpha)) :
           -copysign(hypot(alpha, xnorm), alpha)
    t = T <: Complex ? T((beta - real(alpha)) / beta, -imag(alpha) / beta) :
        (beta - alpha) / beta
    s = divide(one(T), alpha - beta)
    return (T(beta), t, s)
end

default_algorithm(::typeof(geqrf!), ::AbstractMatrix, ::AbstractVector) = Reference()

function rounding_depth(::typeof(geqrf!), ::Union{Reference,Unblocked,Blocked}, ::Type{T},
                        m::Integer, n::Integer) where {T<:Number}
    check_dims(m, n)
    k = min(Int(m), Int(n))
    k == 0 && return 0
    return checked_depth((T <: Complex ? 8 : 4) * Int128(k) * (Int(m) + 4))
end
function underflow_weight(f::typeof(geqrf!), alg::Union{Reference,Unblocked,Blocked},
                          ::Type{T}, m::Integer, n::Integer) where {T<:Number}
    return rounding_depth(f, alg, T, m, n)
end
