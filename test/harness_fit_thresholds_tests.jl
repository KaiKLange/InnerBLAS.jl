@testsetup module FitThresholdsHarness
include(joinpath(@__DIR__, "..", "bench", "fit_thresholds.jl"))
end

@testitem "harness: threshold refit fits on training shapes and keeps the bits" tags = [:other] setup = [FitThresholdsHarness] begin
    const H = FitThresholdsHarness
    const IB = InnerBLAS
    d = IB.gemm_profile(Float64, :default).bysize
    # The forced algorithms differ from the profile in their thresholds only.
    for t in (H.NEVER, H.ALWAYS)
        f = H.with_all(d, t)
        @test f.unpacked === d.unpacked && f.packed === d.packed
        @test (f.a_columns, f.a_rows, f.both, f.rank_k, f.rank_k_transposed) == ntuple(_ -> t, 5)
        @test f.strides === IB.GEMM_NO_STRIDES
    end
    @test H.without_strides(d).strides === IB.GEMM_NO_STRIDES
    @test H.without_strides(d).a_columns === d.a_columns
    # Every third case is held out.
    case(r, c, k, u, p; bytes=0, aligned=true) = H.FitCase("x", r, c, k, bytes, aligned, r, u, p)
    cases = [case(n, n, n, 1.0, n >= 32 ? 0.5 : 2.0) for n in 8:4:64]
    train, held = H.split_cases(cases)
    @test length(train) + length(held) == length(cases)
    @test held == cases[3:3:end]
    # Packing from 32 rows is right on every case: no regret.
    t = H.fit_shape(train, 1.10)
    @test H.score(c -> H.shape_packs(t, c), cases)[1] < 1e-12
    @test H.score(c -> false, cases)[1] > 0
    # The loss bound rejects a threshold that packs a case 2 times slower.
    @test H.score(c -> H.shape_packs(H.ALWAYS, c), cases)[2] == 2.0
    # The stride condition of the script is that of BySize.
    s = IB.StrideThreshold(64 * 1024, IB.PackThreshold(16, 16, 0, 0),
                           IB.PackThreshold(32, 32, 0, 0))
    for (r, k, bytes, aligned) in ((16, 16, 4096, true), (16, 15, 4096, true),
                                   (32, 4, 520, false), (24, 4, 520, false))
        c = case(r, r, k, 1.0, 1.0; bytes, aligned)
        @test H.stride_packs(s, c) == IB.packs(s, r, r, k, bytes, aligned)
    end
    stride_cases = [case(32, 32, 64, 1.0, 0.6; bytes=4096), case(32, 32, 64, 1.0, 1.2; bytes=512),
                    case(32, 32, 64, 1.0, 0.6; bytes=8192), case(32, 32, 64, 1.0, 1.2; bytes=256)]
    fitted = H.fit_stride(stride_cases, 1.10)
    @test all(c -> H.stride_packs(fitted, c) == (c.packed < c.unpacked), stride_cases)
    @test fitted.aliased.rows >= 16 && fitted.aliased.cols >= 16
    @test H.show_threshold(IB.PackThreshold(1, 2, 3, 4)) == "t(1, 2, 3, 4)"
    @test length(unique(last.(H.shape_grid(false, false, 169)))) == length(H.GRID)
    @test_throws ArgumentError H.shape_grid(false, false, 0)
    mktempdir() do dir
        input, out = joinpath(dir, "times.tsv"), joinpath(dir, "refit.tsv")
        text = "# type = Float64\n# profile = default\n# host = test\n# julia = test\n" *
               "# unpacked = first\n# packed = second\n" *
               join(("both\t$n\t$n\t$n\t$n\t0\t1.0\t2.0" for n in (8,16,32)), "\n")
        write(input, text)
        fit(t, dest) = H.fit_thresholds_main([t, "--from=$input", "--out=$dest", "--families=both"])
        @test_throws ArgumentError fit("Float64", input)
        @test read(input, String) == text
        write(out, "saved")
        @test_throws ArgumentError fit("Float32", out)
        @test read(out, String) == "saved"
        @test !isempty(fit("Float64", out))
        @test length(H.read_cases([out])) == 3
    end

end

@testitem "harness: rank-k fits omit shapes that ignore the threshold" tags = [:other] setup = [FitThresholdsHarness] begin
    const H = FitThresholdsHarness
    const IB = InnerBLAS
    orders = IB.gemm_profile(Float64, :avx512).bysize.triangle_orders
    shapes = H.shape_grid(false, true, 400)
    @test count(s -> s[1] in orders, shapes) == 39
    @test all(!H.uses_threshold(Float64, "rank_k", n, k, orders)
              for (n, _, k) in shapes if n in orders)
    @test H.uses_threshold(Float64, "rank_k_transposed", 128, 64, orders)
    @test H.uses_threshold(Float64, "a_columns", 128, 64, orders)
    @test H.uses_threshold(Float64, "rank_k", 384, 31, orders)
    @test !H.uses_threshold(Float64, "rank_k", 384, 32, orders)
    @test H.uses_threshold(Float64, "rank_k", 385, 32, orders)
    @test H.uses_threshold(Float64, "rank_k", 128, 16, 1:0)
    @test_throws ArgumentError H.recorded_orders(Float64, :avx512,
                                                  Dict("triangle_orders" => "bad"))
    mktempdir() do dir
        input, output = joinpath(dir, "times.tsv"), joinpath(dir, "refit.tsv")
        for (field, expected) in (("", [16, 32, 64]), ("# triangle_orders = 1:0\n", [16, 32, 64, 128]))
            write(input, "# type = Float64\n# profile = avx512\n# host = test\n# julia = test\n" *
                         "# unpacked = first\n# packed = second\n" * field *
                         join(("rank_k\t$n\t$n\t16\t$n\t0\t1.0\t2.0" for n in (16, 32, 64, 128)), "\n"))
            H.fit_thresholds_main(["Float64", "--profile=avx512", "--from=$input",
                                   "--out=$output", "--families=rank_k"])
            @test [c.rows for c in H.read_cases([output])] == expected
        end
        saved = read(output, String)
        header = "# type = Float64\n# profile = avx512\n# host = test\n# julia = test\n" *
                 "# unpacked = first\n# packed = second\n"
        for form in ("rank_k", "both")
            write(input, header * "$form\t128\t128\t16\t128\t0\t1.0\t2.0\n")
            args = ["Float64", "--profile=avx512", "--from=$input", "--out=$output",
                    "--families=rank_k"]
            @test_throws ArgumentError H.fit_thresholds_main(args)
            @test read(output, String) == saved
        end
    end
end
