# Shared matrix-variant timing with private operands and actual matrix views.
# Run one caller/layout/type batch at a time to bound calibration drift.
include("m1_variants.jl")

function caller_matrix_view(A, step::Integer)
    m, n = size(A)
    storage = zeros(eltype(A), step * m + 3, n + 2)
    result = view(storage, 2:step:(2 + step * (m - 1)), 2:(n + 1))
    copyto!(result, A)
    return result
end

function caller_operands(b, c, index, layout, input_seed::Integer=1)
    # Existing custom backends provide the three-argument method for seed 1.
    o = input_seed == 1 ? variant_operands(b, c, index) : variant_operands(b, c, index, input_seed)
    layout == "dense" && return o
    astep = layout in ("strided-a", "strided-ab") ? 2 : 1
    if c.kernel isa SyrkKernel
        layout in ("padded", "strided-a") ||
            throw(ArgumentError("rank-k updates have only one input matrix"))
        return merge(o, (; A=caller_matrix_view(o.A, astep)))
    end
    bstep = layout in ("strided-b", "strided-ab") ? 2 : 1
    return merge(o, (; A=caller_matrix_view(o.A, astep), B=caller_matrix_view(o.B, bstep)))
end

function matrix_callers_main(args; make_cases, make_variants, suite,
                             rounds::Integer=30, passes::Integer=3,
                             seconds_per_round::Real=2e-4, busy_seconds::Real=0.03,
                             quick::Bool=false,
                             input_seed::Int=1, order_seed::Int=12,
                             extra=Dict{String,Any}())
    length(args) == 3 || error("expected callers, layout and Float32, Float64, ComplexF32 or ComplexF64")
    callers = parse(Int, args[1])
    1 <= callers <= Threads.nthreads() || error("callers must fit the Julia thread count")
    layout = args[2]
    layout in ("dense", "padded", "strided-a", "strided-b", "strided-ab") ||
        error("unknown matrix layout: $layout")
    args[3] in ("Float32", "Float64", "ComplexF32", "ComplexF64") ||
        error("expected Float32, Float64, ComplexF32 or ComplexF64")
    T = args[3] == "Float32" ? Float32 : args[3] == "Float64" ? Float64 :
        args[3] == "ComplexF32" ? ComplexF32 : ComplexF64
    rounds >= 1 || throw(ArgumentError("rounds must be positive"))
    passes >= 1 || throw(ArgumentError("passes must be positive"))
    isfinite(seconds_per_round) && seconds_per_round > 0 ||
        throw(ArgumentError("seconds_per_round must be finite and positive"))
    check_busy_seconds(busy_seconds)
    min(input_seed, order_seed) >= 0 || throw(ArgumentError("seeds must be nonnegative"))
    Base.Checked.checked_add(order_seed, passes)
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    cases = make_cases(T)
    variants = make_variants(T)
    preparations = Dict{Tuple{Int,String},NamedTuple}()
    println("Warm $callers callers, $layout, $T"); flush(stdout)
    for (index, c) in enumerate(cases), b in variants
        make = () -> caller_operands(b, c, index, layout, input_seed)
        o = make()
        first_call = @timed call!(b, c, restore!(c, o))
        preparation = @timed time_rounds(b, c, make, callers; rounds=2, seconds_per_round,
                                         busy_seconds=0)
        preparation.value.allocated && error("$(b.name): warmed kernel allocates")
        o = make()
        check_results(b, c, o, preparation.value.results; λ=6.0).passed ||
            error("$(b.name): numerical validation failed before timing")
        preparations[(index, b.name)] = (; seconds=preparation.time,
            compile_seconds=preparation.compile_time, workspace_bytes=length(o.ws),
            first_seconds=first_call.time, first_compile_seconds=first_call.compile_time)
    end
    buffers = calibration_buffers(; callers)
    println("Calibration before"); flush(stdout)
    before = calibrate(; callers=[callers], buffers)
    header = record_header(; suite, backend="innerblas-variants",
        backend_version=backend_version(InnerBLASBackend()), backend_config="explicit algorithms",
        callers, t_min=Machine(before).t_min, input_seed, order_seed,
        calibration_before=before, source_state=source,
        extra=merge(extra, Dict("complete"=>false, "disturbed"=>true, "layout"=>layout,
                   "eltype"=>string(T), "passes"=>passes, "rounds"=>rounds, "prewarmed"=>true,
                   "seconds_per_round"=>seconds_per_round, "busy_seconds"=>busy_seconds,
                   "quick"=>quick, "protocol_version"=>2)))
    path = record_path(suite, "innerblas", callers, header["run_id"])
    rows = Dict{String,Any}[]
    failed = false
    println("Record: $path"); flush(stdout)
    try
        for pass in 1:passes
            rng = StableRNG(order_seed + pass)
            for index in shuffle(rng, collect(eachindex(cases))), b in shuffle(rng, collect(variants))
                c = cases[index]
                row = merge(case_fields(c), Dict{String,Any}(
                    "input_index"=>index, "pass"=>pass, "variant"=>b.name,
                    "algorithm"=>string(b.alg), "workspace"=>b.workspace, "layout"=>layout))
                preparation = preparations[(index, b.name)]
                merge!(row, Dict("preparation_seconds"=>preparation.seconds,
                    "preparation_compile_seconds"=>preparation.compile_seconds,
                    "first_call_seconds"=>preparation.first_seconds,
                    "first_call_compile_seconds"=>preparation.first_compile_seconds,
                    "workspace_bytes"=>preparation.workspace_bytes,
                    "aggregate_workspace_bytes"=>callers * preparation.workspace_bytes))
                try
                    make = () -> caller_operands(b, c, index, layout, input_seed)
                    o = make()
                    row["a_strides"] = collect(strides(o.A))
                    if hasproperty(o, :B)
                        row["b_strides"] = collect(strides(o.B))
                    end
                    if c.kernel isa SyrkKernel
                        row["output_strides"] = collect(strides(o.y))
                    end
                    t = time_rounds(b, c, make, callers; rounds, seconds_per_round,
                                    busy_seconds)
                    merge!(row, Dict("seconds_median"=>t.seconds_median,
                        "seconds_min"=>t.seconds_min, "seconds_slowest_median"=>t.slowest_median,
                        "seconds_slowest_min"=>t.slowest_min,
                        "aggregate_calls_per_second"=>t.calls_per_second,
                        "samples"=>rounds * callers, "policy"=>"rounds", "evals"=>1,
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
    failed && error("matrix caller validation failed; see $path")
    return path
end
