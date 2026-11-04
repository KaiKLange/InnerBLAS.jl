# Adjacent A/B timings: one restored call per sample, 30 balanced blocks.
# julia -t1 --project=bench bench/paired_fast.jl [order_seed] [seconds]
include("fast_changes.jl")

function paired_cases()
    pairs = []
    function select(label, trials; fields...)
        selected = filter(t -> all(get(t.fields, string(k), nothing) == v
                                   for (k, v) in fields), trials)
        @assert length(selected) == 2 label
        @assert selected[1].fields["variant"] in ("default", "unpeeled")
        @assert selected[2].fields["variant"] == "fast"
        push!(pairs, (; label, trials=selected))
    end
    batch = changed_batch(Float32; shapes=((63,65),(64,64),(65,63)), batches=(4,8))
    select("batch-f32-63x65-b4", batch; m=63, n=4, transA="T", workspace=false)
    select("batch-f32-63x65-b4-workspace", batch; m=63, n=4, transA="T", workspace=true)
    select("batch-f32-63x65-b8", batch; m=63, n=8, transA="T", workspace=false)
    select("batch-f32-64x64-b4", batch; m=64, n=4, transA="T", workspace=false)
    select("batch-f32-65x63-b4", batch; m=65, n=4, transA="T", workspace=false)
    select("lu-f64-64", changed_lu(Float64; shapes=((64,64),)))
    select("symv-f32-256", changed_symv(Float32; sizes=(256,));
           uplo="L", beta="-0.3", workspace=true)
    select("trsm-c64-769x64", changed_trsm(ComplexF64; shapes=((769,64),));
           side="L", uplo="L", trans="N")
    select("gemm-f64-17x23x513", changed_gemm(Float64; shapes=((17,23,513),));
           transA="T", workspace=true)
    select("gemm-c32-17x23x513", changed_gemm(ComplexF32; shapes=((17,23,513),));
           transA="C", workspace=true)
    select("potri-f64-127", changed_potri(Float64; sizes=(127,)); uplo="L")
    select("qr-f32-1024x96", changed_qr(Float32; shapes=((1024,96),)); workspace=true)
    return pairs
end

function paired_orders(rng, count)
    # Every case has 15 AB and 15 BA blocks, shuffled independently.
    return [shuffle(rng, repeat([false, true], 15)) for _ in 1:count]
end

function paired_fast_main(args)
    seed = isempty(args) ? 701 : parse(Int, args[1])
    seconds = length(args) < 2 ? 0.01 : parse(Float64, args[2])
    isfinite(seconds) && seconds > 0 || error("seconds must be positive and finite")
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    pairs = paired_cases()
    for p in pairs, t in p.trials
        merge!(t.fields, t.check())
        @assert trial_allocated(t) == 0
        trial_time(t; seconds=0.0001)
    end
    println("Validated $(length(pairs)) pairs"); flush(stdout)
    GC.gc()
    buffers = calibration_buffers(; callers=1)
    before = calibrate(; callers=[1], buffers)
    suite = "paired-fast"
    header = record_header(; suite, backend="innerblas",
        backend_version=string(pkgversion(IB)), backend_config="adjacent balanced AB/BA",
        callers=1, t_min=before["t_min"], input_seed=601, order_seed=seed,
        calibration_before=before, source_state=source,
        extra=Dict("complete"=>false, "disturbed"=>true, "prewarmed"=>true,
                   "blocks"=>30, "seconds_budget"=>seconds,
                   "input_seeds"=>CHANGED_SEEDS, "quick"=>false))
    path = record_path(suite, "innerblas", 1, header["run_id"])
    rows = Dict{String,Any}[]
    try
        rng = Xoshiro(seed)
        orders = paired_orders(rng, length(pairs))
        for block in 1:30
            for i in shuffle(rng, collect(eachindex(pairs)))
                p = pairs[i]
                reverse_order = orders[i][block]
                for (position, j) in enumerate(reverse_order ? (2,1) : (1,2))
                    t = p.trials[j]
                    fields = trial_time(t; seconds)
                    @assert !fields["allocated"]
                    push!(rows, merge(copy(t.fields), fields,
                        Dict("pair"=>p.label, "block"=>block, "position"=>position,
                             "order"=>reverse_order ? "BA" : "AB")))
                end
            end
            println("Completed block $block"); flush(stdout)
        end
        after = calibrate(; callers=[1], buffers)
        drift = calibration_drift(before, after)
        changed = git_state() != source
        merge!(header, Dict("calibration_after"=>after, "calibration_drift"=>drift,
                           "source_changed"=>changed, "disturbed"=>drift>0.05 || changed,
                           "complete"=>true))
    finally
        write_record(path, header, rows)
        println("Record: $path"); flush(stdout)
    end
end
abspath(PROGRAM_FILE)==@__FILE__() && paired_fast_main(ARGS)
