@testitem "Widened Fast triangular batches: column contract and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261101)
    alg = IB.Widened{Float64}(IB.Fast())
    ref = IB.Widened{Float64}(IB.Reference())
    for T in (Float16, Float32, ComplexF16, ComplexF64), n in ((0:24)..., 65),
        b in (0, 1, 3), u in ('U', 'L'), t in ('N', 'T', 'C'), d in ('N', 'U')
        A = randn(rng, T, n, n, b) ./ T(max(n, 1))
        X = randn(rng, T, n, b)
        for k in 1:b, j in 1:n, i in 1:n
            if (u == 'U' ? i > j : i < j) || (i == j && d == 'U')
                A[i, j, k] = T(NaN)
            elseif i == j
                A[i, j, k] += 3
            end
        end
        expected = copy(X)
        for k in 1:b
            IB.trsv!(u, t, d, view(A, :, :, k), view(expected, :, k), ref)
        end
        @test isequal(IB.trsv_batch!(u, t, d, A, copy(X), alg), expected)
    end
    strided(M) = view(repeat(M; inner=ntuple(_ -> 2, ndims(M))),
                      ntuple(i -> 1:2:2size(M, i), ndims(M))...)
    A = reshape(Float16[3, NaN, 1, 4], 2, 2, 1)
    X = reshape(Float32[2, 3], 2, 1)
    @test IB.trsv_batch!('U', 'C', 'N', strided(A), strided(copy(X)), alg) ==
          IB.trsv_batch!('U', 'C', 'N', A, copy(X), ref)
    @test IB.trsv_batch!('U', 'N', 'N', BigFloat.(A), BigFloat.(X), alg) ==
          IB.trsv_batch!('U', 'N', 'N', BigFloat.(A), BigFloat.(X), ref)
    out = copy(X)
    @test_throws ArgumentError IB.trsv_batch!('Q', 'N', 'N', A, out, alg)
    @test out == X
    @test_throws DimensionMismatch IB.trsv_batch!('U', 'N', 'N', A[:, 1:1, :], out, alg)
    @test out == X
    for T in (Float16, Float64, ComplexF16, ComplexF64)
        @test isempty(allocations(IB.trsv_batch!, Char, Char, Char, Array{T,3},
                                 Matrix{T}, typeof(alg)))
    end
end

@testitem "Enzyme rules: widened Fast triangular batch precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261102)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        A = reshape(Float32[1 0 0 0; 0 1 0 0; 0 0 1 0; 1e8 1 -1e8 1], 4, 4, 1)
        X = reshape(Float32[1, 1, 1, 0], 4, 1)
        dX = copy(X)
        autodiff(Forward, IB.trsv_batch!, Const('L'), Const('N'), Const('N'),
                 Const(A), Duplicated(X, dX), Const(alg))
        @test X == dX == reshape(Float32[1, 1, 1, -1], 4, 1)
        X = zeros(Float32, 4, 1)
        dX = reshape(Float32[1, 1, 1, 0], 4, 1)
        autodiff(Reverse, IB.trsv_batch!, Const, Const('L'), Const('T'), Const('N'),
                 Const(A), Duplicated(X, dX), Const(alg))
        @test dX == reshape(Float32[1, 1, 1, -1], 4, 1)
        for T in (Float64, ComplexF64), t in ('N', 'T', 'C'), d in ('N', 'U')
            A = reshape(T[3 1; 0.2 4], 2, 2, 1)
            X = reshape(T[2, 3], 2, 1)
            test_forward(IB.trsv_batch!, Duplicated, ('U', Const), (t, Const), (d, Const),
                         (A, Duplicated), (X, Duplicated), (alg, Const); rng)
            test_reverse(IB.trsv_batch!, Duplicated, ('U', Const), (t, Const), (d, Const),
                         (A, Duplicated), (X, Duplicated), (alg, Const); rng)
        end
    end
end
