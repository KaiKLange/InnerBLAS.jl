# Tests of the generalized-eigenproblem reductions `sygst!` and `hegst!`:
# comparison with the LAPACK `sygst` and `hegst` through libblastrampoline,
# the bits of the composition of two calls of `trsm!` or `trmm!`, the
# untouched other triangle, the real diagonal, the errors and allocation.

@testsetup module GeneralizedCases
using LinearAlgebra
using LinearAlgebra: BlasInt
export lapack_gst!
# The LAPACK reduction, which Julia's LAPACK module does not wrap.
for (fname, T) in ((:dsygst_, Float64), (:ssygst_, Float32), (:zhegst_, ComplexF64),
                   (:chegst_, ComplexF32))
    @eval function lapack_gst!(itype::Integer, uplo::Char, A::Matrix{$T}, B::Matrix{$T})
        n = size(A, 1)
        info = Ref{BlasInt}()
        ccall((BLAS.@blasfunc($fname), BLAS.libblastrampoline), Cvoid,
              (Ref{BlasInt}, Ref{UInt8}, Ref{BlasInt}, Ptr{$T}, Ref{BlasInt}, Ptr{$T},
               Ref{BlasInt}, Ptr{BlasInt}, Clong), itype, uplo, n, A, max(1, n), B, max(1, n),
              info, 1)
        info[] == 0 || error("$($(string(fname))): info = $(info[])")
        return A
    end
end
end

@testitem "sygst!, hegst!: LAPACK and the bits of trsm! or trmm!" setup = [
    TestUtils, GeneralizedCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    BLAS.set_num_threads(1)
    rng = StableRNG(4901)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 2, 5, 17, 64, 150),
        itype in 1:3, uplo in ('U', 'L')

        G = test_randn(rng, T, n, n)
        Bm = G * G' / n + I
        F = first(IB.potrf!(uplo, copy(Bm)))
        H = test_randn(rng, T, n, n)
        As = H + H'
        # A NaN in the triangle that is not read.
        A = copy(As)
        n > 1 && (uplo == 'U' ? (A[n, 1] = T(NaN)) : (A[1, n] = T(NaN)))
        f = T <: Complex ? IB.hegst! : IB.sygst!
        d = IB.default_algorithm(IB.gemm!, T)
        # For itype 2 and 3, d selects the default algorithm of trmm!.
        for alg in (IB.Reference(), d)
            ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, n, alg))
            Ac = copy(A)
            got = f(itype, uplo, Ac, F, ws, alg)
            @test got === Ac
            # The other triangle is not written.
            other = uplo == 'U' ? 'L' : 'U'
            strict(X) = triangle(X, other) - Diagonal(diag(X))
            @test isequal(strict(got), strict(A))
            @test all(i -> iszero(imag(got[i, i])), 1:n)
            # The composition.
            Y = copy(As)
            inner = zeros(UInt8, length(ws))
            t = T <: Complex ? 'C' : 'T'
            if itype == 1
                IB.trsm!('L', uplo, uplo == 'L' ? 'N' : t, 'N', 1, F, Y, inner, alg)
                IB.trsm!('R', uplo, uplo == 'L' ? t : 'N', 'N', 1, F, Y, inner, alg)
            else
                p = alg isa IB.Vectorized || alg isa IB.Reference ? alg :
                    IB.default_algorithm(IB.trmm!, T)
                IB.trmm!('R', uplo, uplo == 'L' ? 'N' : t, 'N', 1, F, Y, p)
                IB.trmm!('L', uplo, uplo == 'L' ? t : 'N', 'N', 1, F, Y, p)
            end
            T <: Complex && for i in 1:n
                Y[i, i] = real(Y[i, i])
            end
            @test bits_equal(triangle(got, uplo), triangle(Y, uplo))
            # LAPACK.
            ref = lapack_gst!(itype, uplo, copy(As), copy(F))
            κ = itype == 1 ? opnorm(inv(Bm)) : opnorm(Bm)
            err = maximum(abs.(triangle(got .- ref, uplo)))
            @test err <= 50 * n * eps(real(T)) * κ * maximum(abs.(triangle(ref, uplo)))
        end
    end
end

@testitem "sygst!, hegst!: errors and allocation" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    A, B = [2.0 1.0; 1.0 3.0], [2.0 0.5; 0.0 1.5]
    ws = zeros(UInt8, IB.hegst_workspace_size(Float64, 1, 2))
    @test IB.sygst!(1, 'U', zeros(0, 0), zeros(0, 0), ws) == zeros(0, 0)
    for itype in (0, 4)
        @test_throws ArgumentError IB.sygst!(itype, 'U', copy(A), B, ws)
        @test_throws ArgumentError IB.hegst_workspace_size(Float64, itype, 2)
    end
    @test_throws DimensionMismatch IB.sygst!(1, 'U', copy(A), ones(3, 3), ws)
    @test_throws ArgumentError IB.sygst!(1, 'U', copy(A), B, ws[1:(end - 1)])
    @test_throws ArgumentError IB.sygst!(1, 'X', copy(A), B, ws)
    # Vectorized is an algorithm of trmm!, not of trsm!.
    @test_throws ArgumentError IB.sygst!(1, 'U', copy(A), B, ws, IB.Vectorized{4,2}())
    got = IB.sygst!(2, 'U', copy(A), B, ws, IB.Vectorized{4,2}())
    E = B * A * B'
    @test [got[1, 1], got[1, 2], got[2, 2]] ≈ [E[1, 1], E[1, 2], E[2, 2]] && got[2, 1] == A[2, 1]
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.hegst!, Int, Char, M, M, V))
        @test isempty(allocations(IB.sygst!, Int, Char, M, M, V))
    end
end

@testitem "sygst!, hegst!: the reduced problem has the eigenvalues of the represented one" setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4911)
    full_of(C, uplo, herm) = herm ? Matrix(Hermitian(C, uplo == 'L' ? :L : :U)) :
                             Matrix(Symmetric(C, uplo == 'L' ? :L : :U))
    for n in (1, 4, 9), uplo in ('L', 'U'), itype in (1, 2)
        ws = zeros(UInt8, IB.hegst_workspace_size(ComplexF64, itype, n))
        # hegst!: the Hermitian A and the Cholesky factor of potrf!.
        X = test_randn(rng, ComplexF64, n, n)
        A = full_of(test_randn(rng, ComplexF64, n, n), uplo, true)
        B = X * X' + n * I
        F = copy(B)
        @test IB.potrf!(uplo, F)[2] == 0
        C = full_of(IB.hegst!(itype, uplo, copy(A), F, ws), uplo, true)
        expected = itype == 1 ? eigvals(Hermitian(A), Hermitian(B)) : eigvals(A * B)
        @test sort(real.(eigvals(Hermitian(C)))) ≈ sort(real.(expected)) rtol = 1e-9
        # sygst!: the complex symmetric A and a factor of B = L Lᵀ or Uᵀ U,
        # which potrf! does not give.
        A = full_of(test_randn(rng, ComplexF64, n, n), uplo, false)
        L = tril(test_randn(rng, ComplexF64, n, n), -1) + 3I
        G = uplo == 'L' ? L : Matrix(transpose(L))
        B = uplo == 'L' ? G * transpose(G) : transpose(G) * G
        C = full_of(IB.sygst!(itype, uplo, copy(A), G, ws), uplo, false)
        expected = itype == 1 ? eigvals(A, B) : eigvals(A * B)
        bykey(v) = sort(v; by = z -> (real(z), imag(z)))
        @test bykey(eigvals(C)) ≈ bykey(expected) rtol = 1e-8
    end
end
