@testitem "Fast GEMM short rows of transposed A" tags = [:products, :allocation] setup = [TestUtils, BlockRuleCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    function check(T, arch, alg, m, n, k)
        rng = StableRNG(754)
        d = IB.fast_tiles(alg, IB.default_gemm(T), T)
        @test IB.gemm_short_rows(alg, d, T, m, n, k, arch)
        u = IB.short_row_tile(d.unpacked, T)
        @test u.row_span == d.unpacked.row_span && u.column_span == d.unpacked.column_span
        @test T === Float32 ? typeof(u).parameters[5] == 4 : u === d.unpacked
        A, B = randn(rng, T, k, m), randn(rng, T, k, n)
        C = fill(T(NaN), m, n)
        ws = fill(0xa5, IB.gemm_workspace_size(T, m, n, k, alg))
        args = (IB.Trans(), IB.NoTrans(), T(0.75), A, B, zero(T), C)
        run(w) = IB.gemm_checked!(args..., w, alg, Val(arch))
        ref = IB.gemm!('T', 'N', T(0.75), A, B, zero(T), copy(C), IB.Reference())
        @test bits_equal(run(nothing), ref)
        @test bits_equal(run(ws), ref)
        @test all(==(0xa5), ws)
        @test measured_bytes(IB.gemm_checked!, args..., ws, alg, Val(arch)) == 0
        @test C ≈ BLAS.gemm('T', 'N', T(0.75), A, B) rtol=4k * eps(real(T))
        need = IB.gemm_minimum_workspace(T, m, n, k, d)
        if need > 0
            @test_throws ArgumentError run(view(ws, 1:(need - 1)))
            @test bits_equal(C, ref)
        end
        fill!(A, T(NaN))
        @test all(iszero, IB.gemm_checked!(IB.Trans(), IB.NoTrans(), zero(T), A, B,
                                           zero(T), C, ws, alg, Val(arch)))
    end
    for k in (4, 12, 32)
        check(Float32, :aarch64, IB.Fast(), 4096, 8, k)
    end
    for T in (Float32, ComplexF32), (m, n, k) in ((1024, 8, 4), (4095, 13, 8), (4096, 16, 12))
        check(T, :x86_64, IB.Fast(IB.gemm_profile(T, :avx512)), m, n, k)
    end
end

@testitem "Fast GEMM short row cutoff sweep" tags = [:products, :sweep] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), arch in (:aarch64, :x86_64),
        profile in (nothing, :neon, :avx512)
        alg = isnothing(profile) ? IB.Fast() : IB.Fast(IB.gemm_profile(T, profile))
        d = IB.fast_tiles(alg, IB.default_gemm(T), T)
        for m in (1023, 1024, 2047, 2048, 4096, 4097), n in (7, 8, 9, 16, 17),
            k in (3, 4, 5, 8, 12, 13, 16, 31, 32, 33)
            arm = arch === :aarch64 && isnothing(profile) && T === Float32 &&
                  2048 <= m <= 4096 && n == 8 && k in 4:4:32
            xeon = arch === :x86_64 && profile === :avx512 && T in (Float32, ComplexF32) &&
                   1024 <= m <= 4096 && 8 <= n <= 16 && k in (4, 8, 12)
            @test IB.gemm_short_rows(alg, d, T, m, n, k, arch) == (arm || xeon)
        end
    end
end
