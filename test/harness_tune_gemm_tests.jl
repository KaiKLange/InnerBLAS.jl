@testsetup module GemmCacheSweepHarness
include(joinpath(@__DIR__, "..", "bench", "tune_gemm.jl"))
end

@testitem "harness: GEMM cache sweep validates candidates before measurement" tags = [:other] setup = [GemmCacheSweepHarness] begin
    const H = GemmCacheSweepHarness
    const IB_GEMM_ROW_SPAN = InnerBLAS.GEMM_ROW_BLOCK_SPAN
    opts = H.tune_gemm_options(["Float64", "--quick"])
    variants = H.sweep_variants(Float64, opts)
    @test length(variants) == 7
    @test length(H.sweep_cases(Float64, opts)) == 9
    @test variants[1].alg == InnerBLAS.gemm_profile(Float64, :default).bysize
    @test Set(b.alg.packed.kc for b in variants[2:end]) == Set((128, 256))
    @test H.sweep_positive_list(["1", "2"], "callers") == [1, 2]
    @test H.sweep_flags(["N/N", "C/T"]) == [('N', 'N'), ('C', 'T')]
    for values in (String[], ["0"], ["-1"], ["1", "1"], ["NaN"])
        @test_throws ArgumentError H.sweep_positive_list(values, "mc")
    end
    for values in (String[], ["NxN"], ["N/N", "N/N"], ["X/N"])
        @test_throws ArgumentError H.sweep_flags(values)
    end
    for values in (String[], ["1x2"], ["0x2x3"], ["1x2x3", "1x2x3"], ["1x2xNaN"])
        @test_throws ArgumentError H.sweep_shapes(values)
    end
    @test opts["busy-seconds"] == 0.03
    @test H.tune_gemm_options(["Float64", "--quick", "--busy-seconds=0"])["busy-seconds"] === 0.0
    for args in (["Int"], ["Float64", "--study-passes=0"],
                 ["Float64", "--layout=unknown"], ["Float64", "--seconds=NaN"],
                 ["Float64", "--busy-seconds=NaN"], ["Float64", "--busy-seconds=-1"],
                 ["Float64", "--busy-seconds=2e10"])
        @test_throws Exception H.tune_gemm_options(args)
    end
    # The callers driver rejects an invalid busy period before it makes a case.
    for bad in (-1, NaN, 2e10)
        @test_throws ArgumentError H.matrix_callers_main(
            ["1", "dense", "Float64"]; make_cases=T -> error("not reached"),
            make_variants=T -> error("not reached"), suite="busy", busy_seconds=bad)
    end
    base = variants[1].alg
    @test H.sweep_algorithm(base, 16, 8, 16, "packed").a_columns.work == 0
    @test H.sweep_algorithm(base, 16, 8, 16, "unpacked").a_rows.work == typemax(Int)
    @test H.sweep_algorithm(base, 16, 8, 16, "work:32").both.work == 32
    @test_throws ArgumentError H.sweep_algorithm(base, 16, 8, 16, "work:-1")
    @test_throws ArgumentError H.sweep_algorithm(base, 16, 8, 16, "unknown")
    # The profile variant keeps the thresholds, the stride thresholds among them.
    profile = H.sweep_algorithm(base, 16, 8, 16, "profile")
    @test H.threshold_values(profile) == H.threshold_values(base)
    @test profile.unpacked === base.unpacked
    # Spans: the profile's without the options, the listed ones with them.
    @test all(v -> v.alg.unpacked.row_span == IB_GEMM_ROW_SPAN, variants)
    spans = H.tune_gemm_options(["Float64", "--quick", "--row-span=65536,131072",
                                 "--column-span=524288", "--thresholds=profile"])
    swept = H.sweep_variants(Float64, spans)
    @test length(swept) == 1 + 2 * 2
    @test Set((v.alg.unpacked.row_span, v.alg.unpacked.column_span) for v in swept[2:end]) ==
          Set([(65536, 524288), (131072, 524288)])
    @test all(v -> occursin("-rs", v.name) && occursin("-cs524288-", v.name), swept[2:end])
    @test H.sweep_spans(String[], "row-span", 7) == [7]
    @test_throws ArgumentError H.sweep_spans(["0"], "row-span", 7)
    # Profiles: register files and the default; `measured` is timed in setup.
    avx = H.tune_gemm_options(["Float64", "--quick", "--profile=avx512"])
    @test H.sweep_variants(Float64, avx)[1].alg == InnerBLAS.gemm_profile(Float64, :avx512).bysize
    @test H.sweep_profile(Float64, "avx512")[2] === nothing
    @test_throws ArgumentError H.sweep_profile(Float64, "sse2")
end

@testitem "harness: GEMM cache sweep checks conjugation, blocks and private scratch" tags = [:other, :allocation] setup = [GemmCacheSweepHarness] begin
    const H = GemmCacheSweepHarness
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        base = InnerBLAS.gemm_profile(T, :default).bysize
        for (a, b) in (('N', 'N'), ('T', 'T'), ('C', 'N'), ('N', 'C'), ('C', 'C')),
            mode in ("packed", "unpacked"), layout in ("dense", "strided-a")
            c = H.Case(H.GemmKernel(a, b, 17), T, 7, 5; alpha=0.7, beta=-0.3)
            alg = H.sweep_algorithm(base, 9, 8, 7, mode)
            v = H.FocusVariant("candidate", alg, true)
            o = H.caller_operands(v, c, 1, layout)
            other = H.caller_operands(v, c, 1, layout)
            @test o.A == other.A && o.B == other.B
            @test !Base.mightalias(o.A, other.A)
            @test !Base.mightalias(o.B, other.B)
            @test !Base.mightalias(o.ws, other.ws)
            result = copy(H.call!(v, c, H.restore!(c, o)))
            @test H.check_results(v, c, o, [result]).passed
            @test H.allocated_bytes(v, c, o) == 0
            result[1] += T(1)
            @test !H.check_results(v, c, o, [result]).passed
        end
    end
end

@testitem "harness: seeded rank-k variants use the actual matrix layout" tags = [:other, :allocation] setup = [GemmCacheSweepHarness] begin
    const H = GemmCacheSweepHarness
    for T in (Float64, ComplexF32), uplo in ('L', 'U'), trans in ('N', T <: Complex ? 'C' : 'T')
        c = H.Case(H.SyrkKernel(T <: Complex, uplo, trans, 7), T, 5, 5; alpha=0.7, beta=-0.3)
        alg = InnerBLAS.gemm_profile(T, :neon).bysize
        variant = H.FocusVariant("shipped", alg, true)
        baseline = H.caller_operands(variant, c, 1, "dense")
        @test baseline.A == H.caller_operands(variant, c, 1, "dense", 1).A
        seeded = H.caller_operands(variant, c, 1, "dense", 73)
        @test seeded.A != baseline.A
        @test_throws ArgumentError H.caller_operands(variant, c, 1, "strided-b", 73)
        for layout in ("dense", "padded", "strided-a")
            o = H.caller_operands(variant, c, 1, layout, 73)
            @test !hasproperty(o, :B) && o.A == seeded.A && o.y == seeded.y
            @test stride(o.A, 1) == (layout == "strided-a" ? 2 : 1)
            @test length(o.ws) == InnerBLAS.syrk_workspace_size(T, c.n, c.kernel.k, alg)
            result = copy(H.call!(variant, c, H.restore!(c, o)))
            @test H.check_results(variant, c, o, [result]).passed
            @test H.allocated_bytes(variant, c, o) == 0
        end
    end
end
