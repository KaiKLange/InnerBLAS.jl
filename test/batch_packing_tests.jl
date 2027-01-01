@testitem "Fast batches: dense real packing by orientation and width" tags = [:other, :allocation] setup = [TestUtils, BlockRuleCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(751)
    m, n = 512, 576
    for (T, limit) in ((Float32, 32), (Float64, 16))
        A = randn(rng, T, m, n)
        X = randn(rng, T, n, limit)
        Y = fill(T(NaN), m, limit)
        skip(flag, a, x, y, b) = IB.batch_skip_packing(flag, a, x, y, m, n, b, :aarch64)
        for b in (7, 8, limit, limit + 1)
            @test skip(IB.NoTrans(), A, X, Y, b) == (8 <= b <= limit)
            @test !skip(IB.Trans(), A, X, Y, b)
        end
        @test !skip(IB.NoTrans(), A, X, view(zeros(T, m + 1, limit), 1:m, :), limit)
        @test !IB.batch_skip_packing(IB.NoTrans(), A, X, Y, m, n, limit, :x86_64)
        ws = fill(0x5a, IB.gemv_batch_workspace_size(T, m, n, limit))
        alpha = T(0.75)
        IB.gemv_batch!('N', alpha, A, X, zero(T), Y, ws, IB.Fast())
        @test bits_equal(Y, IB.gemv_batch!('N', alpha, A, X, zero(T), similar(Y), IB.Fast()))
        @test Y ≈ BLAS.gemm('N', 'N', alpha, A, X) rtol=n * eps(T)
        @test all(==(0x5a), ws) == (Sys.ARCH === :aarch64)
        @test measured_bytes(IB.gemv_batch!, 'N', alpha, A, X, zero(T), Y, ws, IB.Fast()) == 0
    end
end
