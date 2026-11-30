# Compare two concurrent Fast calls with two single-threaded OpenBLAS calls.
include(joinpath(pwd(), "bench", "run.jl"))

function study_cases(family)
    if family == "gemm"
        return [Case(GemmKernel(t, 'N', n), Float32, n, n; alpha=1, beta=0.5)
                for n in (32, 64) for t in ('N', 'T')]
    end
    @assert family in ("triangular-small", "triangular-large")
    orders = family == "triangular-small" ? (32, 128) : (256, 512)
    return [Case(K('L', 'L', 'N', 'N'), Float32, n, n; alpha=0.7)
            for n in orders for K in (TrmmKernel, TrsmKernel)]
end

function measure(b, c, seed, index, rounds)
    make() = backend_operands(b, c, make_operands(c, input_rng(seed, index)))
    timing = time_rounds(b, c, make, 2; rounds)
    check = check_results(b, c, make(), timing.results; λ=6.0)
    @assert check.passed && !timing.allocated
    return merge(check_fields(check), Dict("batch"=>timing.batch, "allocated"=>timing.allocated,
        "seconds_slowest_median"=>timing.slowest_median, "seconds_slowest_min"=>timing.slowest_min))
end

function main(family, input_seed, order_seed)
    source = measurement_source_state()
    @assert !source.dirty && image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    check_measurement_settings()
    BLAS.set_num_threads(1)
    @assert Threads.nthreads() == 2 && occursin("openblas", lowercase(string(BLAS.get_config())))
    fast = resolve_backend(backend_from_name("innerblas-fast"), [Float32])
    library = OpenBLASBackend()
    cases = study_cases(family)
    for (index, c) in enumerate(cases), b in (fast, library)
        measure(b, c, input_seed, index, 2)
    end
    buffers = calibration_buffers(; callers=2)
    GC.gc()
    before = calibrate(; callers=[1, 2], buffers)
    prepare_backend!(library, Machine(before).peak["Float64"][1])
    suite = "m1-paired-fast-openblas-" * family
    header = record_header(; suite, backend="paired", backend_version=backend_version(fast),
        backend_config=backend_config(library), callers=2, t_min=before["t_min"],
        input_seed, order_seed, calibration_before=before, source_state=source,
        extra=Dict("blocks"=>30, "rounds"=>12, "experiment_sha256"=>file_hash(@__FILE__)))
    # Include the first case twice. Both arms of the extra pair use Fast.
    rng = StableRNG(order_seed)
    orders = [shuffle(rng, repeat([false, true], 15)) for _ in 1:length(cases)+1]
    rows = Dict{String,Any}[]
    for block in 1:30
        for pair in shuffle(rng, collect(eachindex(orders)))
            control = pair > length(cases)
            index = control ? 1 : pair
            c = cases[index]
            reverse_order = orders[pair][block]
            for (position, arm) in enumerate(reverse_order ? (2, 1) : (1, 2))
                b = arm == 1 || control ? fast : library
                values = measure(b, c, input_seed, index, 12)
                push!(rows, merge(case_fields(c), values, Dict("pair"=>pair, "control"=>control,
                    "index"=>index, "block"=>block, "arm"=>arm, "backend"=>backend_name(b),
                    "position"=>position, "order"=>reverse_order ? "BA" : "AB")))
            end
        end
    end
    after = calibrate(; callers=[1, 2], buffers)
    drift = calibration_drift(before, after)
    @assert git_state() == source && BLAS.get_num_threads() == 1
    merge!(header, Dict("complete"=>true, "source_changed"=>false, "calibration_after"=>after,
        "calibration_drift"=>drift, "disturbed"=>!(drift <= 0.05)))
    path = record_path(suite, "paired", 2, header["run_id"])
    write_record(path, header, rows)
    println("Record: ", path)
end

main(ARGS[1], parse(Int, ARGS[2]), parse(Int, ARGS[3]))
