# The symmetric and Hermitian fixture of the structured kernels (refactoring
# plan, step E1): one stored triangle, NaN in the other, and a complex
# diagonal with a nonzero imaginary part.

@testitem "symmetric fixture: one triangle stored, the other NaN, the diagonal complex" setup = [
    TestUtils, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    rng = StableRNG(2101)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, BigFloat), uplo in ('U', 'L'),
        n in (0, 1, 2, 5, 13)
        A = symmetric_matrix(rng, T, uplo, n)
        @test size(A) == (n, n) && eltype(A) === T
        for j in 1:n, i in 1:n
            stored = i == j || (uplo == 'U') == (i < j)
            @test stored ? isfinite(A[i, j]) : isnan(A[i, j])
            if i == j
                @test abs(real(A[i, i])) >= 1
                T <: Complex && @test imag(A[i, i]) >= 1
            end
        end
        for hermitian in (false, true)
            to = T <: Complex ? ComplexF64 : Float64
            M = op_symmetric(to, A, uplo, hermitian)
            @test all(isfinite, M)
            @test hermitian ? ishermitian(M) : issymmetric(M)
            # The stored triangle is kept, the diagonal made real for the
            # Hermitian form, and the other triangle mirrored.
            for j in 1:n, i in 1:n
                stored = i == j || (uplo == 'U') == (i < j)
                if stored && (i != j || !hermitian)
                    @test M[i, j] == to(A[i, j])
                elseif stored
                    @test M[i, i] == real(to(A[i, i]))
                else
                    @test M[i, j] == (hermitian ? conj(to(A[j, i])) : to(A[j, i]))
                end
            end
            # The LinearAlgebra wrappers of the stored triangle agree with it.
            W = hermitian ? Hermitian(to.(replace(A, T(NaN) => zero(T))), Symbol(uplo)) :
                Symmetric(to.(replace(A, T(NaN) => zero(T))), Symbol(uplo))
            @test Matrix(W) == M
        end
    end
end
