@testitem "Widened Fast GEMV batch: column contract and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261028)
    alg = IB.Widened{Float64}(IB.Fast())
    for T in (Float16, Float32, ComplexF16, ComplexF64), trans in ('N', 'T', 'C'),
        k in (0, 1, 7, 49, 65), b in (0, 1, 3), beta in (0, 0.3)
        A = T.(randn(rng, 7, k))
        T <: Complex && (A .+= T(im) .* T.(randn(rng, 7, k)))
        m, n = trans == 'N' ? (7, k) : (k, 7)
        X = T.(randn(rng, n, b))
        Y = iszero(beta) ? fill(T(NaN), m, b) : T.(randn(rng, m, b))
        bytes = IB.gemv_workspace_size(T, m, n, alg)
        for ws in (nothing, zeros(UInt8, bytes))
            args = ws === nothing ? (alg,) : (ws, alg)
            expected = copy(Y)
            for j in 1:b
                IB.gemv!(trans, 0.7, A, view(X, :, j), beta, view(expected, :, j), args...)
            end
            @test isequal(IB.gemv_batch!(trans, 0.7, A, X, beta, copy(Y), args...), expected)
        end
        out = copy(Y)
        @test_throws ArgumentError IB.gemv_batch!(trans, 1, A, X, beta, out,
                                                 zeros(UInt8, bytes - 1), alg)
        @test isequal(out, Y)
    end
    A, X, Y = Float16[1 2; 3 4], ones(Float32, 2, 3), zeros(Float32, 2, 3)
    ref = IB.Widened{Float64}(IB.Reference())
    @test IB.gemv_batch!('N', 1, A, X, 0, copy(Y), alg) ==
          IB.gemv_batch!('N', 1, A, X, 0, copy(Y), ref)
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    @test IB.gemv_batch!('C', 1, strided(A), strided(X), 0, strided(Y), alg) ==
          IB.gemv_batch!('C', 1, A, X, 0, copy(Y), ref)
    out = copy(Y)
    @test_throws DimensionMismatch IB.gemv_batch!('N', 1, A, X[:, 1:2], 0, out, alg)
    @test out == Y
    for T in (Float16, Float64, ComplexF16, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.gemv_batch!, Char, Int, M, M, Int, M, typeof(alg)))
        @test isempty(allocations(IB.gemv_batch!, Char, Int, M, M, Int, M,
                                 Vector{UInt8}, typeof(alg)))
    end
end

@testitem "Enzyme rules: widened Fast GEMV batch precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261029)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        A = reshape(Float32[1e8, 1, -1e8], 1, 3)
        X, Y, dY = ones(Float32, 3, 2), zeros(Float32, 1, 2), zeros(Float32, 1, 2)
        autodiff(Forward, IB.gemv_batch!, Const('N'), Const(1), Const(A),
                 Duplicated(X, ones(Float32, 3, 2)), Const(0), Duplicated(Y, dY), Const(alg))
        @test Y == dY == ones(Float32, 1, 2)
        for T in (Float64, ComplexF64), trans in ('N', 'T', 'C')
            A, X, Y = T[1 2; 3 4], T[2 3; 4 5], T[0.5 0.7; 0.2 0.4]
            test_forward(IB.gemv_batch!, Duplicated, (trans, Const), (0.7, Duplicated),
                         (A, Duplicated), (X, Duplicated), (0.2, Duplicated),
                         (Y, Duplicated), (alg, Const); rng)
            test_reverse(IB.gemv_batch!, Duplicated, (trans, Const), (0.7, Active),
                         (A, Duplicated), (X, Duplicated), (0.2, Active),
                         (Y, Duplicated), (alg, Const); rng)
        end
    end
end
