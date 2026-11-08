# Reference kernel of `syr!` and `her!`.
#
# Evaluation: for j = 1, ..., n and the rows i of column j in the triangle
# (`triangle_rows`), with `t = op(x[j])` widened to the real type of the
# compute type and conjugated for `her!`,
# `A[i, j] = fma_axpy(α, scale(t, x[i]), A[i, j])`: the element formula of
# the reference `ger!` (src/reference/ger.jl), so each element of the
# triangle receives the operations of `ger!` and its bits. For a complex
# `her!` the diagonal is then made real (`real_diagonal!`): its imaginary
# part holds the rounding error of the two real products of
# `conj(x[j]) x[j]`, which the Hermitian update replaces by a positive zero,
# as `herk!` does.
#
# Rounding depth and underflow weight: those of `ger!` on an `n × n` matrix,
# `D = 2` for a real type and `D = 4` for a complex one; the real diagonal
# rounds nothing.

function syr_kernel!(alg::ReferenceAlgorithm, ::Layout, uplo::UpLo, herm::Val, α::Number,
                     x::AbstractVector, A::AbstractMatrix, n::Int)
    R = real(compute_type(alg, x, A))
    @inbounds for j in 1:n
        t = widen_to(R, x[j])
        herm === Val(true) && (t = conj(t))
        for i in triangle_rows(uplo, j, n)
            v = fma_axpy(α, scale(t, widen_to(R, x[i])), A[i, j])
            A[i, j] = store_value(eltype(A), v)
        end
    end
    herm === Val(true) && eltype(A) <: Complex && real_diagonal!(A, n)
    return nothing
end

rounding_depth(::SyrKernel, alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(ger!, alg, T, n, n)
underflow_weight(::SyrKernel, alg::Algorithm, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(ger!, alg, T, α, n, n)

# Reference kernel of `syr2!` and `her2!`: for j = 1, ..., n and the rows i
# of column j in the triangle, the two rank-one updates one after the other,
# each the element formula of `ger!`: first with `t = op(y[j])` and `x[i]`,
# then with `t = op(x[j])` and `y[i]` and the scalar `α'`. Each element thus
# receives the operations of two calls of `ger!` and their bits; the
# diagonal of a complex `her2!` is then made real.
#
# Rounding depth: twice that of `ger!`, since the roundings of the first
# update pass through the `fma` of the second, `D = 4` for a real type and
# `D = 8` for a complex one; the underflow weight is twice that of `ger!`.
function syr2_kernel!(alg::ReferenceAlgorithm, ::Layout, uplo::UpLo, herm::Val, α::Number,
                      x::AbstractVector, y::AbstractVector, A::AbstractMatrix, n::Int)
    R = real(compute_type(alg, x, y, A))
    α2 = herm === Val(true) ? conj(α) : α
    @inbounds for j in 1:n
        ty = widen_to(R, y[j])
        tx = widen_to(R, x[j])
        if herm === Val(true)
            ty, tx = conj(ty), conj(tx)
        end
        for i in triangle_rows(uplo, j, n)
            a = fma_axpy(α, scale(ty, widen_to(R, x[i])), A[i, j])
            A[i, j] = store_value(eltype(A), fma_axpy(α2, scale(tx, widen_to(R, y[i])), a))
        end
    end
    herm === Val(true) && eltype(A) <: Complex && real_diagonal!(A, n)
    return nothing
end

rounding_depth(::Syr2Kernel, alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number} =
    2 * rounding_depth(ger!, alg, T, n, n)
underflow_weight(::Syr2Kernel, alg::Algorithm, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} =
    mul_up(2.0, up(underflow_weight(ger!, alg, T, α, n, n)))
