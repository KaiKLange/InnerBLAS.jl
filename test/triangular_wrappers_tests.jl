# Tests of the forms of trsv!, trmv!, trsm! and trmm! whose flags come from
# the triangular wrappers of LinearAlgebra: the bits of the flag form on the
# parent for every wrapper, parent operation and outer operation, the values
# of LinearAlgebra, the conjugate-only error, workspace and allocation.

@testitem "triangular wrappers: the bits of the flag form" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3101)
    wrappers = ((UpperTriangular, 'U', 'N'), (LowerTriangular, 'L', 'N'),
                (UnitUpperTriangular, 'U', 'U'), (UnitLowerTriangular, 'L', 'U'))
    other(u) = u == 'U' ? 'L' : 'U'
    # The flags of op(W(inner(P))): the wrapper's triangle of P, flipped by a
    # transposed parent, and the composed operation.
    function expected_flags(T, u, inner, outer)
        t = inner === identity ? 'N' : inner === transpose ? 'T' : (T <: Real ? 'T' : 'C')
        uplo = t == 'N' ? u : other(u)
        o = outer === identity ? 'N' : outer in (transpose, Transpose) ? 'T' :
            (T <: Real ? 'T' : 'C')
        o == 'N' && return (uplo, t)
        t == 'N' && return (uplo, o)
        t == o && return (uplo, 'N')
        return T <: Real ? (uplo, 'N') : nothing
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 5, 17)
        P = test_randn(rng, T, n, n) ./ n
        for i in 1:n
            P[i, i] = T(2)
        end
        x = test_randn(rng, T, n)
        B = test_randn(rng, T, n, 3)
        Br = test_randn(rng, T, 3, n)
        # LinearAlgebra rewraps transpose and adjoint of a wrapper as the
        # other wrapper of the transposed parent; the constructors Transpose
        # and Adjoint keep the outer operation.
        for (W, u, d) in wrappers, inner in (identity, transpose, adjoint),
            outer in (identity, transpose, adjoint, Transpose, Adjoint)

            A = outer(W(inner(P)))
            flags = expected_flags(T, u, inner, outer)
            if flags === nothing
                @test_throws ArgumentError IB.trsv!(A, copy(x))
                @test_throws ArgumentError IB.trsm!('L', 1, A, copy(B))
                continue
            end
            uplo, t = flags
            @test bits_equal(IB.trsv!(A, copy(x)), IB.trsv!(uplo, t, d, P, copy(x)))
            @test bits_equal(IB.trmv!(A, copy(x)), IB.trmv!(uplo, t, d, P, copy(x)))
            @test bits_equal(IB.trsm!('L', 0.5, A, copy(B)),
                             IB.trsm!('L', uplo, t, d, 0.5, P, copy(B)))
            @test bits_equal(IB.trsm!('R', 0.5, A, copy(Br)),
                             IB.trsm!('R', uplo, t, d, 0.5, P, copy(Br)))
            @test bits_equal(IB.trmm!('L', 0.5, A, copy(B)),
                             IB.trmm!('L', uplo, t, d, 0.5, P, copy(B)))
            @test bits_equal(IB.trmm!('R', 0.5, A, copy(Br)),
                             IB.trmm!('R', uplo, t, d, 0.5, P, copy(Br)))
            # The values of LinearAlgebra for the wrapper as a matrix.
            M = Matrix(A)
            tol = 64 * n * eps(real(T))
            @test IB.trsv!(A, copy(x)) ≈ M \ x rtol = tol
            @test IB.trmm!('R', 0.5, A, copy(Br)) ≈ 0.5 * Br * M rtol = tol
            # An explicit algorithm and a workspace.
            for alg in (IB.Reference(), IB.Vectorized{4,2}())
                @test bits_equal(IB.trsv!(A, copy(x), alg), IB.trsv!(uplo, t, d, P, copy(x), alg))
            end
            pk = IB.Packed{4,1,3,1}(8, 4, 6)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', n, 3, pk))
            @test bits_equal(IB.trsm!('L', 0.5, A, copy(B), ws, pk),
                             IB.trsm!('L', uplo, t, d, 0.5, P, copy(B)))
        end
    end
end

@testitem "triangular wrappers: allocation and errors" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{T}
        for W in (UpperTriangular{T,M}, UnitLowerTriangular{T,Adjoint{T,M}},
                  Transpose{T,LowerTriangular{T,M}})
            @test isempty(allocations(IB.trsv!, W, V))
            @test isempty(allocations(IB.trmv!, W, V))
            # Without a workspace the level 3 forms can take that of the task.
            @test isempty(allocations(IB.trsm!, Char, real(T), W, M, Vector{UInt8}))
            @test isempty(allocations(IB.trmm!, Char, real(T), W, M, Vector{UInt8}))
        end
        A = UpperTriangular(ones(T, 3, 3))
        @test_throws DimensionMismatch IB.trsv!(A, ones(T, 4))
        @test_throws DimensionMismatch IB.trsm!('L', 1, A, ones(T, 4, 2))
        @test_throws ArgumentError IB.trsm!('X', 1, A, ones(T, 3, 2))
        @test_throws ArgumentError IB.trmm!('L', 1, A, ones(T, 3, 2), IB.Blocked(8, IB.Reference(),
                                                                                 IB.Reference()))
    end
    # A transpose of an adjoint of a complex matrix is the conjugate alone.
    C = ComplexF64[2 1im; 0 3]
    @test_throws ArgumentError("conjugation without transposition is not supported; " *
                               "pass the conjugated matrix instead") IB.trsv!(
        transpose(UpperTriangular(C')), ones(ComplexF64, 2))
end
