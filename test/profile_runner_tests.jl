@testitem "profile sweeps: catalogue and bounded runner" tags = [:other] begin
    include(joinpath(@__DIR__, "..", "dev", "run_profile_sweeps.jl"))
    catalogue_matches = read(joinpath(@__DIR__, "profile_edges_tests.jl"), String) ==
                        ProfileCatalogue.test_source()
    @test catalogue_matches
    cases = ProfileCatalogue.cases()
    @test length(unique(c.name for c in cases)) == length(cases)
    @test count(c -> c.kind == :shipped, cases) == 32
    # Candidate items are named by their algorithm, not by their position.
    candidates = filter(c -> c.kind != :shipped, cases)
    @test all(c -> occursin(ProfileCatalogue.label(c.alg), c.name), candidates)
    @test "gemm!: candidate edges Float64 Unpacked W8 R1 NR6 KU1 KB4" in [c.name for c in cases]
    @test "trsm!: candidate edges ComplexF64 Unpacked W8 R1 NR8 KU1 KB4 R" in
          [c.name for c in cases]
    @test all(c -> c.side in ('L', 'R'), cases)
    opts = sweep_options(["--list", "--timeout=2", "^trsm!: profile edges Float32 neon L\$"])
    @test opts.list && opts.timeout == 2
    @test opts.names == ["trsm!: profile edges Float32 neon L"]
    for args in (["--timeout=0"], ["--timeout=NaN"], ["--unknown"], ["no match"], ["--log-dir="])
        @test_throws ErrorException sweep_options(args)
    end
    mktempdir() do dir
        path = joinpath(dir, "child.log")
        @test run_bounded(`$(Base.julia_cmd()) --startup-file=no -e 'println("child ran")'`, path, 30) == :passed
        @test occursin("child ran", read(path, String))
        @test run_bounded(`$(Base.julia_cmd()) --startup-file=no -e 'exit(3)'`, path, 30) == :failed
        @test run_bounded(`$(Base.julia_cmd()) --startup-file=no -e 'sleep(60)'`, path, 1) == :timeout
    end
end
