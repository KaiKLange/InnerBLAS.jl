@testsetup module TimingHarness
include(joinpath(@__DIR__, "..", "bench", "run.jl"))
end

@testitem "harness: timing policies and summaries" tags = [:other, :allocation] setup = [TimingHarness] begin
    using Random, StableRNGs
    const H = TimingHarness
    if H.HARNESS_SOURCE_STATE === nothing
        @test_throws ErrorException H.measurement_source_state()
    else
        @test H.measurement_source_state() === H.HARNESS_SOURCE_STATE
    end
    full = H.case_order(11, 7, H.case_shard("1/1"))
    @test full == H.shuffle(StableRNG(7), collect(1:11))
    shards = [H.case_order(11, 7, H.case_shard("$i/3")) for i in 1:3]
    @test sort(vcat(shards...)) == collect(1:11)
    @test all(shards[i] == filter(j -> mod1(j, 3) == i, full) for i in 1:3)
    for invalid in ("0/2", "3/2", "1/0", "two", "1/", "1/2/3")
        @test_throws ArgumentError H.case_shard(invalid)
    end
    @test_throws ArgumentError H.case_order(2, 7, (1, 3))
    samples = [(; time=4.0, evals=5.0, allocs=0.0, bytes=0.0),
               (; time=8.0, evals=5.0, allocs=0.0, bytes=16.0)]
    summary = H.summarize((; samples), "batch", 2)
    @test summary.seconds_min == 2 && summary.seconds_median == 3
    @test summary.samples == 2 && summary.evals == 5 && summary.batch == 2
    @test summary.allocated
    cases = ((H.Case(H.DotKernel(true), Float64, 0, 16), "any"),
             (H.Case(H.AxpyKernel(), Float64, 0, 4), "batch"),
             (H.Case(H.AxpyKernel(), Float64, 0, 4096), "restore"))
    for (c, policy) in cases
        ops = H.make_operands(c, StableRNG(923))
        timing = H.time_case(H.InnerBLASBackend(), c, ops; quick=true)
        @test timing.policy == policy && timing.samples == 1 && timing.evals == 1
        @test isfinite(timing.seconds_min) && timing.seconds_min >= 0
        @test timing.seconds_min == timing.seconds_median
        @test timing.batch == (policy == "batch" ? H.protocol_batch(c, ops) : 1)
        @test !timing.allocated
        fields = H.timing_fields(timing)
        @test fields["policy"] == policy && fields["samples"] == 1
    end
end

@testitem "harness: run-case checks and failed records" tags = [:other, :allocation] setup = [Harness, TimingHarness] begin
    const H = TimingHarness
    machine = H.Machine(Harness.synthetic_calibration())
    opts = merge(H.DEFAULTS, Dict("quick" => true))
    cases = (H.Case(H.DotKernel(true), Float64, 0, 16),
             H.Case(H.GemmKernel('N', 'T', 7), Float64, 5, 3; beta=0.5),
             H.Case(H.SyrkKernel(true, 'L', 'C', 7), ComplexF64, 5, 5; beta=0.5))
    for (index, c) in enumerate(cases)
        row = H.run_case(H.InnerBLASBackend(), c, index, machine, opts, 1, 64)
        @test row["check_passed"] && !row["allocated"]
        @test row["input_index"] == index && row["samples"] == 1
        @test row["checked_results"] >= 1 && row["protocol_version"] == 2
        @test !haskey(row, "busy_seconds")
        @test isfinite(row["t_roof"]) && row["timed_footprint_bytes"] >= row["footprint_bytes"]
    end
    if Threads.nthreads() >= 2
        row = H.run_case(H.InnerBLASBackend(), first(cases), 1, machine, opts, 2, 64)
        @test row["policy"] == "rounds" && row["samples"] == 6
        @test row["check_passed"] && !row["allocated"] && row["checked_results"] >= 3
        @test row["busy_seconds"] == H.DEFAULTS["busy-seconds"] == 0.03
        direct = H.run_case(H.InnerBLASBackend(), first(cases), 1, machine,
                            merge(opts, Dict("busy-seconds" => 0.0)), 2, 64)
        @test direct["busy_seconds"] == 0 && direct["check_passed"] && !direct["allocated"]
    end
    for callers in unique((1, min(2, Threads.nthreads())))
        c = H.Case(H.ComposedKernel(8), Float64, 64, 4)
        row = H.run_case(H.InnerBLASBackend(), c, 1, machine, opts, callers, 64)
        @test row["policy"] == "composed-rounds" && row["samples"] == 3
        @test row["busy_seconds"] == 0.03
        @test row["check_passed"] && !row["allocated"]
        @test occursin("one-caller", row["allocation_scope"])
        callers > 1 && @test row["speedup"] > 0
    end
    err = CompositeException([ErrorException("first failure"), ErrorException("second failure")])
    row = H.error_row(first(cases), 7, err)
    @test row["input_index"] == 7 && row["check_flag"] == "error"
    @test !row["check_passed"] && !row["bound_justified"]
    @test row["samples"] == 0 && isnan(row["seconds_min"])
    @test occursin("first failure", row["error"]) && !occursin('\n', row["error"])
end

@testitem "harness: command entry points load without running" tags = [:other] begin
    for name in ("calibrate.jl", "compare.jl", "sweep_defaults.jl")
        host = Core.eval(@__MODULE__, :(module $(gensym(:HarnessCommand)) end))
        Base.include(host, joinpath(@__DIR__, "..", "bench", name))
        @test isdefined(host, :main)
        if name == "calibrate.jl"
            defaults = Base.invokelatest(getproperty, host, :DEFAULTS)
            parser = Base.invokelatest(getproperty, host, :parse_args)
            options(args) = Base.invokelatest(parser, args, String[], defaults)
            opts = options(["--quick", "--out=records"])
            @test opts["callers"] == string.(1:Threads.nthreads())
            @test options(["--callers=1"])["callers"] == ["1"]
            @test_throws ErrorException options(["--callers="])
            @test_throws ErrorException options(["--callers=1,1"])
        elseif name == "compare.jl"
            julia = Base.invokelatest(getproperty(host, :comparison_julia))
            probe = "o = Base.JLOptions(); print((o.use_compiled_modules, " *
                    "o.use_pkgimages, o.check_bounds, o.opt_level))"
            actual = read(`$julia -e $probe`, String)
            opts = Base.JLOptions()
            @test actual == string((opts.use_compiled_modules, opts.use_pkgimages,
                                   opts.check_bounds, opts.opt_level))
        end
        if isdefined(host, :HARNESS_SOURCE_STATE) &&
            Base.invokelatest(getproperty, host, :HARNESS_SOURCE_STATE) === nothing
            if name == "calibrate.jl"
                run = Base.invokelatest(getproperty, host, :main)
                @test_throws ErrorException Base.invokelatest(run, ["--quick"])
            elseif name == "sweep_defaults.jl"
                run = Base.invokelatest(getproperty, host, :run_sweep)
                @test_throws ErrorException Base.invokelatest(run, Dict())
            end
        end
    end
end
