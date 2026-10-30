# Explicit TRMM threshold comparison with independent callers and matrix views.
# Usage: julia --threads=4 --project=bench bench/trmm_callers.jl 4 padded Float32
# Run one caller/layout/type batch at a time to bound calibration drift.
include("m1_variants.jl")

function trmm_view(A, step::Integer)
    m, n = size(A)
    storage = zeros(eltype(A), step * m + 3, n + 2)
    result = view(storage, 2:step:(2 + step * (m - 1)), 2:(n + 1))
    copyto!(result, A)
    return result
end

function caller_operands(b, c, index, layout)
    o = variant_operands(b, c, index)
    layout == "dense" && return o
    astep = layout in ("strided-a", "strided-ab") ? 2 : 1
    bstep = layout in ("strided-b", "strided-ab") ? 2 : 1
    return merge(o, (; A=trmm_view(o.A, astep), B=trmm_view(o.B, bstep)))
end

function caller_cases(T)
    return [Case(TrmmKernel('L', uplo, 'T', 'N'), T, m, n; alpha=0.75)
            for uplo in ('U', 'L') for m in (191, 384, 767) for n in (31, 32, 48, 96)]
end

function trmm_callers_main(args)
    length(args) == 3 || error("expected callers, layout and Float32 or Float64")
    callers = parse(Int, args[1])
    1 <= callers <= Threads.nthreads() || error("callers must fit the Julia thread count")
    layout = args[2]
    layout in ("dense", "padded", "strided-a", "strided-b", "strided-ab") ||
        error("unknown matrix layout: $layout")
    args[3] in ("Float32", "Float64") || error("expected Float32 or Float64")
    T = args[3] == "Float32" ? Float32 : Float64
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    cases = caller_cases(T)
    variants = (FocusVariant("fast", IB.Fast(), true),
                FocusVariant("fast-columns-32", IB.Fast(trmm_pack_columns=32), true))
    println("Warm $callers callers, $layout, $T"); flush(stdout)
    for (index, c) in enumerate(cases), b in variants
        make = () -> caller_operands(b, c, index, layout)
        time_rounds(b, c, make, callers; rounds=2)
    end
    buffers = calibration_buffers(; callers)
    println("Calibration before"); flush(stdout)
    before = calibrate(; callers=[callers], buffers)
    header = record_header(; suite="trmm-callers", backend="innerblas-variants",
        backend_version=backend_version(InnerBLASBackend()), backend_config="explicit algorithms",
        callers, t_min=Machine(before).t_min, input_seed=1, order_seed=12,
        calibration_before=before, source_state=source,
        extra=Dict("complete"=>false, "disturbed"=>true, "layout"=>layout,
                   "eltype"=>string(T), "passes"=>3, "rounds"=>30, "prewarmed"=>true,
                   "quick"=>false, "protocol_version"=>2))
    path = record_path("trmm-callers", "innerblas", callers, header["run_id"])
    rows = Dict{String,Any}[]
    failed = false
    println("Record: $path"); flush(stdout)
    try
        for pass in 1:3
            rng = StableRNG(12 + pass)
            for index in shuffle(rng, collect(eachindex(cases))), b in shuffle(rng, collect(variants))
                c = cases[index]
                row = merge(case_fields(c), Dict{String,Any}(
                    "input_index"=>index, "pass"=>pass, "variant"=>b.name,
                    "algorithm"=>string(b.alg), "workspace"=>true, "layout"=>layout))
                try
                    make = () -> caller_operands(b, c, index, layout)
                    o = make()
                    row["a_strides"] = collect(strides(o.A))
                    row["b_strides"] = collect(strides(o.B))
                    t = time_rounds(b, c, make, callers; rounds=30)
                    merge!(row, Dict("seconds_median"=>t.seconds_median,
                        "seconds_min"=>t.seconds_min, "seconds_slowest_median"=>t.slowest_median,
                        "seconds_slowest_min"=>t.slowest_min,
                        "aggregate_calls_per_second"=>t.calls_per_second,
                        "samples"=>30 * callers, "policy"=>"rounds", "evals"=>1,
                        "batch"=>t.batch, "allocated"=>t.allocated, "cache"=>"warm"))
                    merge!(row, check_fields(check_results(b, c, o, t.results; λ=6.0)))
                    failed |= t.allocated || !row["check_passed"]
                catch err
                    err isa InterruptException && rethrow()
                    row["error"] = sprint(showerror, err)
                    failed = true
                end
                push!(rows, row)
                println("pass=$pass case=$index variant=$(b.name) check=$(get(row, "check_passed", false)) alloc=$(get(row, "allocated", true)) error=$(get(row, "error", ""))")
                flush(stdout)
            end
        end
        println("Calibration after"); flush(stdout)
        after = calibrate(; callers=[callers], buffers)
        header["calibration_after"] = after
        header["calibration_drift"] = calibration_drift(before, after)
        header["source_changed"] = git_state() != source
        header["disturbed"] = !(header["calibration_drift"] <= 0.05) || header["source_changed"]
        header["complete"] = true
        header["validation_passed"] = !failed
    finally
        write_record(path, header, rows)
        println("Saved $path"); flush(stdout)
    end
    failed && error("TRMM caller validation failed; see $path")
    return path
end

abspath(PROGRAM_FILE) == @__FILE__() && trmm_callers_main(ARGS)
