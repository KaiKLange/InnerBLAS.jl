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

@testitem "task workspace: geqrf! without an algorithm runs Fast with the workspace of the task" tags = [:compositions] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261113)
    for T in (Float64, ComplexF32), (m, n) in ((90, 70), (70, 90), (530, 520))
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        alg = IB.Fast()
        ws = zeros(UInt8, IB.geqrf_workspace_size(T, m, n))
        @test length(ws) == IB.geqrf_workspace_size(T, m, n, alg) > 0
        F, tau = IB.geqrf!(copy(A), zeros(T, k), ws, alg)
        G, gt = IB.geqrf!(copy(A), zeros(T, k), ws)
        @test bits_equal(F, G) && bits_equal(tau, gt)
        # Without a workspace, a call of this size takes that of the task.
        @test m * n * k >= IB.TASK_WORKSPACE_WORK
        for extra in ((), (alg,))
            G, gt = fetch(Threads.@spawn IB.geqrf!(copy(A), zeros(T, k), extra...))
            @test bits_equal(F, G) && bits_equal(tau, gt)
        end
        # An explicit default algorithm runs the vectorized form without one.
        d = IB.default_algorithm(IB.geqrf!, A, zeros(T, k))
        @test d isa IB.Unblocked
        H, ht = IB.geqrf!(copy(A), zeros(T, k), d)
        @test bits_equal(H, first(IB.geqrf!(copy(A), zeros(T, k), ws, d)))
    end
    # A small call without an algorithm runs Fast without a workspace.
    A = test_randn(rng, Float64, 20, 12)
    @test bits_equal(first(IB.geqrf!(copy(A), zeros(12))),
                     first(IB.geqrf!(copy(A), zeros(12), IB.Fast())))
end
