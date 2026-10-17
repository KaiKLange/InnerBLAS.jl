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

# A symmetric or Hermitian matrix given by one triangle (refactoring plan,
# step E1): the stored triangle holds the values, the other triangle NaN,
# and for a complex type the diagonal has a nonzero imaginary part, which a
# Hermitian kernel must not read, since its diagonal rule takes the real
# part; a symmetric kernel reads it as it is.
function symmetric_matrix(rng, ::Type{T}, uplo, n) where {T}
    A = fill(T(NaN), n, n)
    for j in 1:n, i in 1:n
        if i == j
            A[i, i] = (1 + rand(rng, real(T))) * (-1, 1)[rand(rng, 1:2)] +
                      (T <: Complex ? im * (1 + rand(rng, real(T))) : 0)
        elseif (uplo == 'U') == (i < j)
            A[i, j] = triangular_normal(rng, T) / max(n, 1)
        end
    end
    return A
end

# A Hermitian positive definite matrix given by one triangle (refactoring
# plan, step E4): `B B^H / n + I` for a normal `B`, whose eigenvalues lie in
# [1, 5] with high probability; the stored triangle holds the values, the
# other triangle NaN, and for a complex type the diagonal carries a nonzero
# imaginary part, which the factorization must not read.
function spd_matrix(rng, ::Type{T}, uplo, n) where {T}
    B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:n]
    M = B * B'
    A = fill(T(NaN), n, n)
    for j in 1:n, i in 1:n
        if i == j
            A[i, i] = real(M[i, i]) / max(n, 1) + 1 +
                      (T <: Complex ? im * (1 + rand(rng, real(T))) : 0)
        elseif (uplo == 'U') == (i < j)
            A[i, j] = M[i, j] / max(n, 1)
        end
    end
    return A
end

# The dense symmetric or Hermitian matrix of the stored triangle of `A`, in
# the precision of `to`: the other triangle is the transpose, or the
# conjugate transpose with a real diagonal when `hermitian`.
function op_symmetric(to, A, uplo, hermitian::Bool)
    k = size(A, 1)
    stored(i, j) = i == j || (uplo == 'U') == (i < j)
    M = [stored(i, j) ? to(A[i, j]) : (hermitian ? conj(to(A[j, i])) : to(A[j, i]))
         for i in 1:k, j in 1:k]
    hermitian && foreach(i -> (M[i, i] = real(M[i, i])), 1:k)
    return M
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
