@testsetup module GemmCacheSweepHarness
include(joinpath(@__DIR__, "..", "bench", "tune_gemm.jl"))
end

@testitem "harness: GEMM cache sweep validates candidates before measurement" tags = [:other] setup = [GemmCacheSweepHarness] begin
    const H = GemmCacheSweepHarness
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
    for args in (["Int"], ["Float64", "--study-passes=0"],
                 ["Float64", "--layout=unknown"], ["Float64", "--seconds=NaN"])
        @test_throws Exception H.tune_gemm_options(args)
    end
    base = variants[1].alg
    @test H.sweep_algorithm(base, 16, 8, 16, "packed").a_columns.work == 0
    @test H.sweep_algorithm(base, 16, 8, 16, "unpacked").a_rows.work == typemax(Int)
    @test H.sweep_algorithm(base, 16, 8, 16, "work:32").both.work == 32
    @test_throws ArgumentError H.sweep_algorithm(base, 16, 8, 16, "work:-1")
    @test_throws ArgumentError H.sweep_algorithm(base, 16, 8, 16, "unknown")
end

@testitem "harness: GEMM cache sweep checks conjugation, blocks and private scratch" tags = [:other] setup = [GemmCacheSweepHarness] begin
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
