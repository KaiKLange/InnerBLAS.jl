@testitem "profile sweeps: catalogue and bounded runner" begin
    include(joinpath(@__DIR__, "..", "dev", "run_profile_sweeps.jl"))
    catalogue_matches = read(joinpath(@__DIR__, "profile_edges_tests.jl"), String) ==
                        ProfileCatalogue.test_source()
    @test catalogue_matches
    cases = ProfileCatalogue.cases()
    @test length(unique(c.name for c in cases)) == length(cases)
    @test count(c -> c.kind == :shipped, cases) == 32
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
