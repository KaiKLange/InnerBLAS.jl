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
            A[i, j] = fma_axpy(α, scale(t, widen_to(R, x[i])), A[i, j])
        end
    end
    herm === Val(true) && eltype(A) <: Complex && real_diagonal!(A, n)
    return nothing
end

rounding_depth(::SyrKernel, alg::Algorithm, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(ger!, alg, T, n, n)
underflow_weight(::SyrKernel, alg::Algorithm, ::Type{T}, α::Number,
                 n::Integer) where {T<:Number} = underflow_weight(ger!, alg, T, α, n, n)
