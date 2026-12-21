# The harness parts for other machines: the InnerBLAS backends of the Fast
# and profile algorithms, the vendor library backends, the composition
# cases, the clock resolution of the rows, the cache metadata fallback, the
# placement and core identity of the records and the profile option of the
# study scripts.

@testsetup module RentedHarness
include(joinpath(@__DIR__, "..", "bench", "run.jl"))
module REPORT
include(joinpath(@__DIR__, "..", "bench", "report.jl"))
end
function synthetic_calibration()
    fma = Dict{String,Any}("peak_gflops_per_caller" => Dict("1" => 10.0, "2" => 10.0))
    bw(x) = Dict("sum" => x, "copy" => x / 2, "update" => x / 3, "scale" => x / 3,
                 "fill" => x / 4)
    return Dict{String,Any}("fma" => Dict("Float64" => fma, "Float32" => fma),
        "levels" => [Dict{String,Any}("name" => "L2", "bytes" => 2^20, "shared_by" => 2)],
        "level_bandwidth" => Dict("1" => Dict("L2" => bw(100.0), "memory" => bw(10.0))),
        "bandwidth" => Dict("1" => Dict("sum" => [[4096, 100.0], [2^19, 100.0],
                                                  [2^23, 10.0]])),
        "t_min" => 50e-9, "clock_tick_seconds" => 40e-9)
end
end

@testitem "harness: InnerBLAS backend modes" tags = [:other, :allocation] setup = [RentedHarness] begin
    const H = RentedHarness
    const IB = InnerBLAS
    @test H.backend_name(H.InnerBLASBackend()) == "innerblas"
    for name in ("innerblas", "innerblas-fast", "innerblas-plain", "innerblas-tuned",
                 "innerblas-profile",
                 "openblas", "mkl", "aocl", "armpl", "blis")
        @test H.backend_name(H.backend_from_name(name)) == name
    end
    # The fast mode resolves the tile of gemm! too, and names it where the
    # architecture has a second tile.
    fast = H.resolve_backend(H.backend_from_name("innerblas-fast"), [Float64])
    @test H.backend_config(fast) ==
          (Sys.ARCH === :x86_64 ?
           "Fast() on every kernel; gemm! tile: Float64: $(fast.profiles.Float64)" :
           "Fast() on every kernel")
    @test H.backend_config(H.InnerBLASBackend{:fast}()) == "Fast() on every kernel"
    # The plain mode calls without an algorithm or a workspace; it resolves
    # the tile of gemm! of each BLAS type before the calibration.
    plain = H.resolve_backend(H.backend_from_name("innerblas-plain"), [Float64, Float16])
    tile = plain.profiles.Float64
    @test keys(plain.profiles) == (:Float64,)
    @test tile in (Sys.ARCH === :x86_64 ? (:wide, :default) : (:none,))
    @test H.backend_config(plain) ==
          "calls without an algorithm or a workspace; gemm! tile: Float64: $tile"
    @test H.backend_config(H.InnerBLASBackend{:plain}()) ==
          "calls without an algorithm or a workspace; gemm! tile: not timed"
    # A tuned backend with a pinned profile in place of a measured one.
    p = IB.gemm_profile(Float64, :avx2)
    tuned = H.InnerBLASBackend{:tuned}((Float64=p,))
    profile = H.InnerBLASBackend{:profile}((Float64=p,))
    @test occursin("register_file=avx2", H.backend_config(tuned))
    gemm = H.Case(H.GemmKernel('N', 'T', 40), Float64, 33, 17; beta=0.5)
    trsm = H.Case(H.TrsmKernel('L', 'L', 'N', 'N'), Float64, 20, 7)
    dot = H.Case(H.DotKernel(true), Float64, 0, 100)
    @test H.case_algorithm(gemm) == IB.default_algorithm(IB.gemm!, Float64)
    @test H.case_algorithm(gemm, fast) === IB.Fast()
    @test H.case_algorithm(gemm, plain) === IB.Fast()
    selected = H.case_algorithm(gemm, tuned)
    @test selected isa IB.Fast
    @test selected.profile.register_file == :avx2
    @test selected.profile.bysize == p.bysize
    @test H.case_algorithm(gemm, profile) == p.bysize
    @test H.case_algorithm(trsm, profile) == p.trsm
    @test H.case_algorithm(dot, profile) == IB.default_algorithm(IB.dotc, Float64)
    @test H.case_algorithm(dot, fast) === IB.Fast()
    # Types without a profile take Fast() or the default.
    c32 = H.Case(H.GemmKernel('N', 'N', 8), ComplexF32, 8, 8)
    @test H.case_algorithm(c32, tuned) === IB.Fast()
    @test H.case_algorithm(c32, profile) == IB.default_algorithm(IB.gemm!, ComplexF32)
    @test H.algorithm_label(IB.Fast(p)) == "Fast(tuned_profile, register_file=avx2)"
    # Every mode runs the cases with its own algorithm and workspace, passes
    # the accuracy check and allocates nothing.
    machine = H.Machine(H.synthetic_calibration())
    opts = merge(H.DEFAULTS, Dict("quick" => true))
    cases = (dot, gemm, trsm, H.Case(H.AxpyKernel(), Float64, 0, 37),
             H.Case(H.GemvKernel('T'), Float64, 30, 20; beta=0.5),
             H.Case(H.SyrkKernel(false, 'L', 'T', 30), Float64, 25, 25; beta=0.5),
             H.Case(H.PotrfKernel('L'), Float64, 40, 40),
             H.Case(H.GetrsKernel('N'), Float64, 12, 30),
             H.Case(H.TriangularVectorKernel(true, 'U', 'T', 'N'), Float64, 0, 23))
    for b in (H.InnerBLASBackend(), fast, plain, tuned, profile), (index, c) in enumerate(cases)
        row = H.run_case(b, c, index, machine, opts, 1, 64)
        @test row["check_passed"] && !row["allocated"]
        @test row["algorithm"] == H.algorithm_label(H.case_algorithm(c, b))
        # The rows state their timed sample in clock ticks.
        @test row["sample_seconds"] >= 0 && row["clock_ticks"] ≈ row["sample_seconds"] / 40e-9
    end
    # A workspace that the algorithm needs beyond the default's.
    ops = H.make_operands(gemm, H.input_rng(1, 1))
    bigger = H.backend_operands(fast, gemm, ops)
    @test length(bigger.ws) == max(length(ops.ws), H.workspace_bytes(gemm, IB.Fast()))
    @test H.backend_operands(H.InnerBLASBackend(), gemm, ops) === ops
    # The vendor libraries load only in their own process; ArmPL needs a path.
    withenv("ARMPL_LIB" => "/nonexistent/libarmpl_ilp64.so") do
        @test_throws ErrorException H.load_library(H.ArmPLBackend())
    end
    @test occursin("ARMPL_LIB=", H.backend_config(H.ArmPLBackend()))
    @test occursin("AOCL_ENABLE_INSTRUCTIONS=", H.backend_config(H.AOCLBackend()))
    @test H.backend_version(H.ArmPLBackend()) == "unknown"
end

@testitem "harness: composition cases" tags = [:other, :allocation] setup = [RentedHarness] begin
    const H = RentedHarness
    machine = H.Machine(H.synthetic_calibration())
    opts = merge(H.DEFAULTS, Dict("quick" => true))
    list = H.Case[]
    for T in (Float64, ComplexF32)
        forms = T <: Complex ? ((false, 'N'), (false, 'T'), (true, 'N'), (true, 'C')) :
                ((false, 'N'), (false, 'T'))
        for (herm, trans) in forms, (m, n) in ((9, 9), (20, 7))
            push!(list, H.Case(H.CongruenceCaseKernel(herm, trans), T, m, n; alpha=0.75,
                               beta=0.5))
        end
        push!(list, H.Case(H.CongruenceCaseKernel(false, 'N'), T, 6, 11; alpha=0.75))
        for itype in (1, 2)
            push!(list, H.Case(H.GeneralizedCaseKernel(itype), T, 13, 13))
        end
        tv = T <: Complex ? 'C' : 'T'
        for order in ('L', 'R'), (tV, tU) in (('N', 'N'), (tv, 'T')), β in (0.5, 0.0)
            push!(list, H.Case(H.Gemm3CaseKernel(order, tV, tU, 11, 6), T, 9, 7; alpha=0.75,
                               beta=β))
        end
        for tA in ('N', tv), β in (0.5, 0.0)
            push!(list, H.Case(H.WeightedCaseKernel(false, false, tA, 10), T, 9, 7;
                               alpha=0.75, beta=β))
        end
        for herm in (false, true), β in (0.5, 0.0)
            push!(list, H.Case(H.WeightedCaseKernel(true, herm, 'N', 10), T, 9, 9;
                               alpha=0.75, beta=β))
        end
        for (m, n) in ((12, 9), (5, 14)), β in (1.0, 0.0)
            push!(list, H.Case(H.PocongCaseKernel(), T, m, n; alpha=-1.0, beta=β))
        end
    end
    # The plain mode passes the workspace that these kernels require.
    @test all(op -> !hasmethod(getfield(InnerBLAS, op), Tuple{}), H.WORKSPACE_OPS)
    for b in (H.InnerBLASBackend(), H.InnerBLASBackend{:fast}(), H.InnerBLASBackend{:plain}(),
              H.OpenBLASBackend()),
        (index, c) in enumerate(list)

        row = H.run_case(b, c, index, machine, opts, 1, 64)
        @test row["check_passed"] && !row["allocated"]
        @test row["check_flag"] in ("ok", "loose")
    end
    # A wrong result fails the check: the residual of the reduction and the
    # products of the congruence see a changed element.
    for c in (list[1], list[6])
        ops = H.make_operands(c, H.input_rng(1, 1))
        result = H.snapshot(H.call!(H.InnerBLASBackend(), c, H.restore!(c, ops)))
        result[end, 1] *= 1 + 1e-6
        @test !H.check_results(H.InnerBLASBackend(), c, ops, [result]).passed
    end
    g3 = findfirst(c -> c.kernel isa H.Gemm3CaseKernel, list)
    ops = H.make_operands(list[g3], H.input_rng(1, 1))
    result = H.snapshot(H.call!(H.InnerBLASBackend(), list[g3], H.restore!(list[g3], ops)))
    @test H.check_results(H.InnerBLASBackend(), list[g3], ops, [result]).passed
    result[1, 1] *= 1 + 1e-6
    @test !H.check_results(H.InnerBLASBackend(), list[g3], ops, [result]).passed
    @test H.kernel_name(list[1]) == "sycong!" && H.kernel_name(list[g3]) == "gemm3!"
    gi = findlast(c -> c.kernel isa H.GeneralizedCaseKernel, list)
    @test H.kernel_name(list[gi]) == "hegst!" && H.case_fields(list[gi])["itype"] == 2
    @test H.case_fields(list[g3])["order"] == "L" && H.case_fields(list[g3])["q"] == 6
    # The weighted products and the inverse congruence see a changed element
    # of the checked lower triangle, and name their kernels.
    for K in (H.WeightedCaseKernel, H.PocongCaseKernel)
        for c in filter(c -> c.kernel isa K, list)
            ops = H.make_operands(c, H.input_rng(1, 1))
            result = H.snapshot(H.call!(H.InnerBLASBackend(), c, H.restore!(c, ops)))
            @test H.check_results(H.InnerBLASBackend(), c, ops, [result]).passed
            result[end, 1] *= 1 + 1e-3
            @test !H.check_results(H.InnerBLASBackend(), c, ops, [result]).passed
        end
    end
    names = Set(H.kernel_name(c) for c in list)
    @test issubset(("gemmw!", "syrkw!", "herkw!", "pocong!"), names)
    @test H.algorithm_op("herkw!") === :herkw! && H.algorithm_op("pocong!") === :pocong!
    @test H.innerblas_algorithm(:pocong!, Float64) ==
          InnerBLAS.default_algorithm(InnerBLAS.pocong!, zeros(0, 0), zeros(0, 0), zeros(0, 0))
end

@testitem "harness: clock resolution, cache fallback and placement" tags = [:other] setup = [
    RentedHarness,
] begin
    const H = RentedHarness
    f = H.clock_fields(1e-6, 40e-9)
    @test f["clock_ticks"] ≈ 25 && f["clock_resolution_limited"]
    @test !H.clock_fields(10e-6, 41.67e-9)["clock_resolution_limited"]
    @test !H.clock_fields(1e-9, NaN)["clock_resolution_limited"]
    tick = H.clock_tick_seconds()
    @test 0 < tick < 1e-5
    # A coarse timer repeats readings: its resolution is the smallest step.
    # A fine timer never does: the steps are the time of one reading, and
    # the resolution is the difference between two of them.
    @test H.clock_resolution(UInt64[0, 0, 41, 0, 42, 83, 0]) == 41
    @test H.clock_resolution(UInt64[17, 18, 17, 19, 21, 17]) == 1
    @test H.clock_resolution(UInt64[20, 10, 20, 20, 10]) == 10
    @test H.clock_resolution(UInt64[17, 17, 17]) == 17
    @test isnan(H.clock_resolution(UInt64[0, 0]))
    # The report leaves out the pairs of a row with few ticks.
    row(backend, t, limited) = Dict{String,Any}("backend" => backend,
        "rows" => [Dict{String,Any}("kernel" => "axpy!", "eltype" => "Float64", "m" => 0,
                                    "n" => 64, "seconds_min" => t, "seconds_median" => t,
                                    "check_passed" => true, "allocated" => false,
                                    "check_flag" => "ok", "class" => "latency",
                                    "level" => "L1", "policy" => "batch", "batch" => 4,
                                    "clock_resolution_limited" => limited,
                                    "input_index" => 1)])
    cases(a, b) = Dict(1 => Dict("innerblas-fast p1" => a["rows"][1],
                                 "openblas p1" => b["rows"][1]))
    r = H.REPORT.time_ratios(cases(row("innerblas-fast", 1e-7, true),
                                   row("openblas", 2e-7, false)), "openblas";
                             ours="innerblas-fast")
    @test isempty(r.ratios) && r.excluded == Dict("clock" => 1)
    r = H.REPORT.time_ratios(cases(row("innerblas-fast", 1e-7, false),
                                   row("openblas", 2e-7, false)), "openblas";
                             ours="innerblas-fast")
    @test r.ratios["latency"] == [0.5]
    @test occursin("few clock ticks", H.REPORT.excluded_note(Dict("clock" => 1)))
    # lscpu describes the caches when sysfs lacks a file of an index.
    table = """NAME ONE-SIZE ALL-SIZE TYPE        LEVEL
               L1d     49152   393216 Data            1
               L1i     32768   262144 Instruction     1
               L2    2097152 16777216 Unified         2
               L3   33554432 33554432 Unified         3
               """
    levels = H.lscpu_cache_levels(table; cores=8)
    @test [l["name"] for l in levels] == ["L1", "L2", "L3"]
    @test [l["bytes"] for l in levels] == [49152, 2097152, 33554432]
    @test [l["shared_by"] for l in levels] == [1, 1, 8]
    mktempdir() do root
        dir = mkpath(joinpath(root, "index0"))
        write(joinpath(dir, "type"), "Data")
        metadata = H.linux_cache_metadata(; root, lscpu=() -> table)
        @test metadata["complete"] && startswith(metadata["source"], "lscpu")
        @test length(metadata["levels"]) == 3
        metadata = H.linux_cache_metadata(; root, lscpu=() -> error("no lscpu"))
        @test !metadata["complete"] && metadata["source"] == "none"
        @test isempty(metadata["levels"])
    end
    status = "Name:\tjulia\nCpus_allowed_list:\t2-3\nMems_allowed_list:\t0\n"
    placement = H.process_placement(; status=() -> status, system=true)
    @test placement == Dict("cpus_allowed_list" => "2-3", "mems_allowed_list" => "0")
    @test H.process_placement(; status=() -> status, system=false)["cpus_allowed_list"] ==
          "unknown"
    cpuinfo = "processor\t: 0\nBogoMIPS\t: 2100.00\nCPU implementer\t: 0x41\n" *
              "CPU architecture: 8\nCPU variant\t: 0x1\nCPU part\t: 0xd40\nCPU revision\t: 1\n"
    arm = H.arm_cpu_identity(; cpuinfo=() -> cpuinfo, system=true)
    @test arm == Dict("cpu_implementer" => "0x41", "cpu_variant" => "0x1",
                      "cpu_part" => "0xd40", "cpu_revision" => "1")
    @test isempty(H.arm_cpu_identity(; cpuinfo=() -> cpuinfo, system=false))
    settings = withenv("JULIA_LLVM_ARGS" => "-x86-branches-within-32B-boundaries") do
        H.julia_settings()
    end
    @test settings["julia_llvm_args"] == "-x86-branches-within-32B-boundaries"
    @test haskey(settings, "julia_image_threads")
end

@testitem "harness: profile option of the study scripts" tags = [:other] setup = [
    RentedHarness,
] begin
    const H = RentedHarness
    file, rest = H.profile_option(["Float64", "--profile=avx2", "L", "N"])
    @test file === :avx2 && rest == ["Float64", "L", "N"]
    file, rest = H.profile_option(["Float64"])
    @test file === H.default_register_file() && rest == ["Float64"]
    @test file in keys(InnerBLAS.GEMM_TILES)
    @test_throws ErrorException H.profile_option(["--profile=neon", "--profile=avx2"])
end

@testitem "harness: calls without an algorithm" tags = [:other] begin
    include(joinpath(@__DIR__, "..", "bench", "plain_calls.jl"))
    # Each part prints a header and one row per case; the workspace of a
    # task grows once per larger product and the choice names a tile.
    function rows(part)
        path, io = mktemp()
        redirect_stdout(() -> main([part, "Float64"]), io)
        close(io)
        return [split(line, '\t') for line in readlines(path)]
    end
    for (part, cases) in (("first", 1), ("first-int", 1), ("order", 1), ("growth", 11))
        table = rows(part)
        @test length(table) == cases + 1
        @test all(row -> length(row) == length(first(table)), table)
        @test all(row -> row[1] == "Float64", table[2:end])
    end
    tiles = Sys.ARCH === :x86_64 ? ("wide", "default") : ("none",)
    @test last(rows("first")[2]) in tiles
    @test last(rows("order")[2]) in tiles
    bytes = [parse(Int, row[3]) for row in rows("growth")[2:end]]
    @test bytes[[1, 2, 4, 6, 7, 9, 10, 11]] == zeros(Int, 8)
    @test all(>(0), bytes[[3, 5, 8]])
    @test_throws ErrorException main(["unknown"])
    @test_throws ErrorException main(String[])
    @test selected_types(["warm", "Float32,ComplexF64"]) == (Float32, ComplexF64)
end
