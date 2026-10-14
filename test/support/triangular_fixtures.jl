# Shared triangular input storage and dense reference form. The including
# setup module imports Random and LinearAlgebra.
# Off-diagonal entries are scaled by the order to keep typical conditioning
# moderate. Unused triangles and unit diagonals contain NaNs.
# Scalar normal samples use explicit real components so an explicit StableRNG
# also fixes complex inputs independently of Julia's complex sampler.
triangular_normal(rng, ::Type{T}) where {T<:Real} = randn(rng, T)
function triangular_normal(rng, ::Type{Complex{R}}) where {R}
    return complex(randn(rng, R), randn(rng, R)) / sqrt(R(2))
end

function triangular_matrix(rng, ::Type{T}, uplo, diag, n) where {T}
    A = fill(T(NaN), n, n)
    for j in 1:n, i in 1:n
        if i == j
            diag == 'N' && (A[i, i] = (1 + rand(rng, real(T))) * (-1, 1)[rand(rng, 1:2)] +
                                      (T <: Complex ? im * randn(rng, real(T)) : 0))
        elseif (uplo == 'U') == (i < j)
            A[i, j] = triangular_normal(rng, T) / max(n, 1)
        end
    end
    return A
end

# op(A) as a dense matrix in the precision of `to`, with zeros in the other
# triangle and ones on a unit diagonal.
function op_triangle(to, A, uplo, trans, diag)
    k = size(A, 1)
    M = [(uplo == 'U') == (i <= j) || i == j ? to(A[i, j]) : zero(to(A[1, 1])) for i in 1:k,
         j in 1:k]
    diag == 'U' && foreach(i -> (M[i, i] = one(eltype(M))), 1:k)
    return trans == 'N' ? M : trans == 'T' ? transpose(M) : adjoint(M)
end
