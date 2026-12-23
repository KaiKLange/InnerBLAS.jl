@testitem "Small solve queries respect explicit thresholds" tags = [:structured, :allocation] begin
    const IB = InnerBLAS
    function check(::Type{T}) where {T}
        f(m, n) = (IB.trsm_workspace_size(T, 'L', m, n),
                   IB.potrs_workspace_size(T, m, n), IB.getrs_workspace_size(T, m, n))
        @test f(32, 32) == (0, 0, 0)
        @test (@allocated f(32, 32)) == 0
        @test f(big(16), big(32)) == (0, 0, 0)
        @test_throws ArgumentError f(-1, 1)
        @test_throws ArgumentError IB.trsm_workspace_size(T, 'X', 2, 2)
        d = IB.default_trsm(T).left
        never = IB.TRSM_NO_PACKING
        disabled = IB.TrsmThreshold(never)
        at = IB.PackThreshold(2, 2, 2, 8)
        for t in (IB.TrsmThreshold(at), IB.TrsmThreshold(never, 4096, at),
                  IB.TrsmThreshold(never, 4096, never, at), IB.TrsmThreshold(never; near=at)),
            ts in ((t, disabled), (disabled, t))
            alg = IB.with_trsm(d, ts)
            for side in ('L', 'R')
                @test IB.trsm_workspace_size(T, side, 1, 2, alg) == 0
                @test IB.trsm_workspace_size(T, side, 2, 2, alg) ==
                      IB.trsm_workspace_size(T, side, 2, 2, d.packed) > 0
            end
            @test IB.getrs_workspace_size(T, 2, 2, alg) ==
                  IB.potrs_workspace_size(T, 2, 2, alg) > 0
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        check(T)
    end
    z = IB.PackThreshold(0, 0, 0, 0)
    t = IB.TrsmThreshold(IB.TRSM_NO_PACKING; large=z)
    alg = IB.BySize(IB.Unpacked{4,1,4,1}(), IB.Packed{4,1,4,1}(8, 4, 8), z, z, z, t, t)
    @test IB.trsm_workspace_size(Float64, 'L', 4, 1, alg) == 0
    @test IB.trsm_workspace_size(Float64, 'L', 5, 1, alg) > 0
end

@testitem "Solve query threshold sweep" tags = [:structured, :sweep] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in (:default, :avx2, :avx512, :neon),
        left in (true, false)
        ts = IB.gemm_profile(T, file).trsm
        d = left ? ts.left : ts.right
        for m in (0, 1, 31, 32, 33, 96, 128, 513), n in (0, 1, 31, 32, 33, 64, 257, 512)
            k = left ? m : n
            expected = m > 0 && n > 0 && any((d.trsm, d.trsm_transposed)) do t
                IB.trsm_large_order(d.packed, t, T, left, m, n) ||
                    any(p -> IB.packs(p, m, n, k), (t.size, t.aliased, t.unaligned, t.near))
            end
            @test IB.trsm_packs_some(d, T, left, m, n) == expected
        end
    end
end
