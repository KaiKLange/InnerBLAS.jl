@testitem "Fast batches: selection, layouts and validation" begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261028)
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        last_operand = args[end] isa Vector{UInt8} ? length(args) - 1 : length(args)
        @test isequal(a[1:last_operand], b[1:last_operand])
    end
    strided(A) = view(repeat(A; inner=ntuple(_ -> 2, ndims(A))),
                      ntuple(d -> 1:2:2size(A, d), ndims(A))...)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        n in ((0:49)..., 65), b in (0, 1, 3)
        A = randn(rng, T, n, n, b) ./ max(n, 1)
        for j in 1:b, i in 1:n
            A[i, i, j] += 3
        end
        X, Y = randn(rng, T, n, b), randn(rng, T, n, b)
        M = randn(rng, T, n, n)
        for f in (IB.ger_batch!, IB.gerc_batch!)
            compare_call(f, 0.7, X, Y, A)
        end
        compare_call(IB.nrm2_batch!, zeros(real(T), b), X)
        for trans in ('N', 'T', 'C')
            compare_call(IB.gemv_batch!, trans, 0.7, M, X, 0, fill(T(NaN), n, b))
            ws = zeros(UInt8, IB.gemv_workspace_size(T, n, n, IB.Fast()))
            compare_call(IB.gemv_batch!, trans, 0.7, M, X, 0.2, Y, ws)
            for uplo in ('U', 'L'), diag in ('N', 'U')
                compare_call(IB.trsv_batch!, uplo, trans, diag, A, X)
            end
        end
    end
    for T in (Float64, ComplexF64, Float16)
        A = strided(randn(rng, T, 7, 7, 3))
        for j in 1:3, i in 1:7
            A[i, i, j] += 10
        end
        X, Y = strided(randn(rng, T, 7, 3)), strided(randn(rng, T, 7, 3))
        compare_call(IB.ger_batch!, 1, X, Y, A)
        compare_call(IB.gerc_batch!, 1, X, Y, A)
        compare_call(IB.trsv_batch!, 'L', 'C', 'N', A, X)
        compare_call(IB.gemv_batch!, 'T', 1, view(A, :, :, 1), X, 0, Y)
        compare_call(IB.nrm2_batch!, strided(zeros(real(T), 3)), X)
    end
    A, X, Y = ones(Float32, 7, 5), ones(5, 3), zeros(7, 3)
    compare_call(IB.gemv_batch!, 'N', 1, A, X, 0, Y)
    bytes = IB.gemv_workspace_size(Float64, 7, 5, IB.Fast())
    @test_throws ArgumentError IB.gemv_batch!('N', 1, A, X, 0, Y,
                                             zeros(UInt8, bytes - 1), IB.Fast())
    @test Y == zeros(7, 3)
    compare_call(IB.gemv_batch!, 'N', 1, A, X, 0, Y, zeros(UInt8, bytes))
    compare_call(IB.nrm2_batch!, zeros(Float32, 3), X)
    compare_call(IB.gemv_batch!, 'N', 1, Int.(A), Int.(X), 0, zeros(Int, 7, 3))
    compare_call(IB.ger_batch!, 1, Int.(Y), Int.(X), zeros(Int, 7, 5, 3))
    compare_call(IB.nrm2_batch!, zeros(BigFloat, 3), BigFloat.(X))
    compare_call(IB.gemv_batch!, 'N', 0, fill(NaN, 7, 5), fill(NaN, 5, 3), 0, Y)
    @test_throws DimensionMismatch IB.gemv_batch!('N', 1, A, X, 0, zeros(6, 3), IB.Fast())
    @test_throws ArgumentError IB.trsv_batch!('Q', 'N', 'N', zeros(2, 2, 1),
                                             zeros(2, 1), IB.Fast())
    @test_throws DimensionMismatch IB.nrm2_batch!(zeros(2), X, IB.Fast())
    @test_throws DimensionMismatch IB.ger_batch!(1, X, X, zeros(5, 5, 2), IB.Fast())
end

@testitem "Fast batches: allocation" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        A, X, Y = ones(T, 7, 7, 3), ones(T, 7, 3), ones(T, 7, 3)
        M, r = ones(T, 7, 7), zeros(real(T), 3)
        ws = zeros(UInt8, IB.gemv_workspace_size(T, 7, 7, IB.Fast()))
        for (f, args) in (
            (IB.ger_batch!, (1, X, Y, A)), (IB.gerc_batch!, (1, X, Y, A)),
            (IB.trsv_batch!, ('L', 'T', 'N', A, X)),
            (IB.gemv_batch!, ('N', 1, M, X, 0, Y)),
            (IB.gemv_batch!, ('T', 1, M, X, 0, Y, ws)),
            (IB.nrm2_batch!, (r, X)))
            @test isempty(allocations(f, map(typeof, args)..., typeof(IB.Fast())))
        end
    end
end
