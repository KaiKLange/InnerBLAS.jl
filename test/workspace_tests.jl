@testitem "workspace: axes, alignment, exact size and guards" setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(903)
    function check_workspace_call(call, initial, bytes)
        expected = call(copy(initial), zeros(UInt8, bytes))
        for offset in 0:63
            guard = GuardedBuffer(bytes; offset)
            result = call(copy(initial), workspace_view(guard))
            @test bits_equal(result, expected)
            @test guards_intact(guard)
        end
        storage = fill(0xa5, 2bytes + 256)
        bad_views = (view(storage, Base.IdentityUnitRange(129:(128 + bytes))),
                     view(storage, 1:2:(2bytes)), view(storage, 1:(bytes - 1)))
        for ws in bad_views
            output = copy(initial)
            @test_throws ArgumentError call(output, ws)
            @test bits_equal(output, initial)
            @test all(==(0xa5), storage)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n, k = 7, 5, 9
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B, C = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
        check_workspace_call((out, ws) -> IB.gemm!('N', 'N', 0.5, A, B, -0.25,
                                                  out, ws, packed),
                             C, IB.gemm_workspace_size(T, m, n, k, packed))
        # Force BySize through packing without requiring large matrices.
        # Its workspace query and flag-dependent dispatch are public paths
        # separate from calling Packed directly.
        threshold = IB.PackThreshold(0, 0, 0, 0)
        bysize = IB.BySize(IB.Unpacked{4,1,3,1}(), packed,
                          threshold, threshold, threshold)
        bytes = IB.gemm_workspace_size(T, m, n, k, bysize)
        @test bytes == IB.gemm_workspace_size(T, m, n, k, packed) > 0
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            a = ta == 'N' ? A : copy(transpose(A))
            b = tb == 'N' ? B : copy(transpose(B))
            flag(t) = t == 'N' ? IB.NoTrans() : t == 'T' ? IB.Trans() : IB.ConjTrans()
            @test IB.packs(bysize, flag(ta), flag(tb), m, n, k)
            for beta in (0.0, -0.25)
                initial = iszero(beta) ? nan_filled(T, m, n) : C
                check_workspace_call((out, ws) -> IB.gemm!(ta, tb, 0.5, a, b, beta,
                                                           out, ws, bysize), initial, bytes)
            end
        end
        C = test_randn(rng, T, m, m)
        for f in (IB.syrk!, IB.herk!)
            check_workspace_call((out, ws) -> f('L', 'N', 0.5, A, -0.25,
                                               out, ws, packed),
                                 C, IB.syrk_workspace_size(T, m, k, packed))
        end
        for side in ('L', 'R')
            order = side == 'L' ? m : n
            triangle = test_randn(rng, T, order, order) ./ order
            for i in 1:order
                triangle[i, i] = T(2)
            end
            initial = test_randn(rng, T, m, n)
            check_workspace_call((out, ws) -> IB.trsm!(side, 'L', 'N', 'N', 0.5,
                                                       triangle, out, ws, packed),
                                 initial, IB.trsm_workspace_size(T, side, m, n, packed))
        end
        stream = IB.Streaming{4,2}(0)
        x, y = test_randn(rng, T, k), test_randn(rng, T, m)
        check_workspace_call((out, ws) -> IB.gemv!('N', 0.5, A, x, -0.25, out, ws, stream),
                             y, IB.gemv_workspace_size(T, m, k, stream))
    end
end
