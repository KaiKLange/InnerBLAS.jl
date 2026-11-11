# A call without an algorithm and without a workspace takes the workspace of
# its task from TASK_WORKSPACE_WORK elementary products; smaller calls, calls
# with an explicit algorithm and calls with a workspace do not touch it.

@testitem "task workspace: default and Fast gemm! without a workspace" tags = [:products, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261112)
    key = :InnerBLAS_task_workspace
    held() = get(task_local_storage(), key, nothing)
    for T in (Float64, ComplexF32)
        # A fresh task: its storage starts without the vector.
        fetch(Threads.@spawn begin
            @test held() === nothing
            n = 16
            A, B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n), test_randn(rng, T, n, n)
            d = IB.default_algorithm(IB.gemm!, A, B, C)
            @test bits_equal(IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C)),
                             IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), d))
            @test held() === nothing
            n = 96
            @test n^3 >= IB.TASK_WORKSPACE_WORK
            A, B, C = test_randn(rng, T, n, n), test_randn(rng, T, n, n), test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, d))
            # An explicit algorithm leaves the task's storage alone.
            IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), d)
            @test held() === nothing
            for ta in ('N', 'T', 'C'), tb in ('N', 'T')
                expected = IB.gemm!(ta, tb, 0.7, A, B, -0.3, copy(C), ws)
                @test bits_equal(IB.gemm!(ta, tb, 0.7, A, B, -0.3, copy(C)), expected)
            end
            @test bits_equal(IB.gemm!(0.7, A, transpose(B), -0.3, copy(C)),
                             IB.gemm!(0.7, A, transpose(B), -0.3, copy(C), ws))
            v = held()
            @test v isa Vector{UInt8} && length(v) >= length(ws)
            @test IB.task_workspace(1) === v
            # Later calls reuse the vector and allocate nothing.
            Cc = copy(C)
            IB.gemm!('N', 'N', 0.7, A, B, -0.3, Cc)
            @test (@allocated IB.gemm!('N', 'N', 0.7, A, B, -0.3, Cc)) == 0
            @test held() === v
            fw = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, IB.Fast()))
            @test bits_equal(IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), IB.Fast()),
                             IB.gemm!('N', 'N', 0.7, A, B, -0.3, copy(C), fw, IB.Fast()))
            # Mixed element types run without it.
            fetch(Threads.@spawn begin
                IB.gemm!('N', 'N', 0.7, A, Float32.(real.(B)), -0.3, copy(ComplexF64.(C)))
                @test held() === nothing
            end)
            # A growing request keeps the same vector.
            big = IB.task_workspace(length(v) + 100)
            @test big === v && length(v) >= length(ws) + 100
        end)
    end
    # Dimension errors are raised before the workspace is used.
    @test_throws DimensionMismatch IB.gemm!('N', 'N', 1, ones(200, 100), ones(99, 200), 0,
                                           zeros(200, 200))
end
