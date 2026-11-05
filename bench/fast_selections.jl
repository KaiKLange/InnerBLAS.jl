# Explicit Fast thresholds against the portable Fast choices, including
# neighboring shapes that retain the accelerated route.
# julia -t1 --project=bench bench/fast_selections.jl [seconds] [blocks] [order_seed]
include("fast_changes.jl")

function selection_pair(label, T, m, n, k, trans, policy; batch=false, workspace=true, seed=611)
    c = Case(GemmKernel(trans, 'N', k), T, m, n; alpha=0.7, beta=-0.3)
    rng = Xoshiro(seed)
    base = make_operands(c, rng)
    bytes = max(IB.gemm_workspace_size(T, m, n, k, IB.Fast()),
                IB.gemm_workspace_size(T, m, n, k, policy),
                batch ? IB.gemv_workspace_size(T, m, k, policy) : 0)
    o = merge(base, (; ws=Vector{UInt8}(undef, bytes)))
    trials = []
    for (name, alg) in (("portable-fast", IB.Fast()), ("explicit-fast", policy))
        run = if batch
            workspace ? () -> IB.gemv_batch!(trans, c.alpha, o.A, o.B, c.beta, o.y, o.ws, alg) :
                        () -> IB.gemv_batch!(trans, c.alpha, o.A, o.B, c.beta, o.y, alg)
        else
            workspace ? () -> IB.gemm!(trans, 'N', c.alpha, o.A, o.B, c.beta, o.y, o.ws, alg) :
                        () -> IB.gemm!(trans, 'N', c.alpha, o.A, o.B, c.beta, o.y, alg)
        end
        extra = Dict{String,Any}("algorithm" => string(alg), "workspace" => workspace,
            "workspace_bytes" => workspace ? bytes : 0, "batch" => batch,
            "gemv_batch_rows" => alg.gemv_batch_rows, "gemm_dots_max" => alg.gemm_dots_max)
        backend = batch ? BatchStudy(alg) : PublicStudy(alg)
        push!(trials, trial(c, o, name, run; extra, backend))
    end
    return (; label, trials)
end

function selection_pairs()
    pairs = []
    batch_policy = IB.Fast(gemv_batch_rows=65)
    for (m, k, b, workspace) in ((63, 65, 4, false), (63, 65, 4, true),
                                (63, 65, 8, false), (64, 64, 4, false), (65, 63, 4, false))
        label = "batch-f32-$(m)x$k-b$b-" * (workspace ? "workspace" : "no-workspace")
        push!(pairs, selection_pair(label, Float32, m, b, k, 'T', batch_policy;
                                    batch=true, workspace))
    end
    for (T, output_max) in ((Float64, 31), (ComplexF32, 16)),
        (m, n, k) in ((7, 5, 256), (17, 23, 513), (32, 32, 1024)),
        trans in (T <: Complex ? ('T', 'C') : ('T',))
        label = "gemm-$T-$(m)x$(n)x$k-$trans"
        push!(pairs, selection_pair(label, T, m, n, k, trans,
                                    IB.Fast(gemm_dots_max=output_max)))
    end
    return pairs
end

function selection_orders(rng, count, blocks)
    blocks >= 2 && iseven(blocks) || error("blocks must be a positive even integer of at least 2")
    return [shuffle(rng, repeat([false, true], blocks ÷ 2)) for _ in 1:count]
end

function fast_selections_main(args; pairs=selection_pairs(), suite="fast-selections", input_seed=611)
    seconds = isempty(args) ? 0.01 : parse(Float64, args[1])
    blocks = length(args) < 2 ? 30 : parse(Int, args[2])
    seed = length(args) < 3 ? 721 : parse(Int, args[3])
    isfinite(seconds) && seconds > 0 || error("seconds must be positive and finite")
    rng = Xoshiro(seed)
    orders = selection_orders(rng, length(pairs), blocks)
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    for p in pairs, t in p.trials
        merge!(t.fields, t.check())
        @assert trial_allocated(t) == 0
        trial_time(t; seconds=0.0001)
    end
    println("Validated $(length(pairs)) public-entry pairs"); flush(stdout)
    GC.gc()
    buffers = calibration_buffers(; callers=1)
    before = calibrate(; callers=[1], buffers)
    header = record_header(; suite, backend="innerblas",
        backend_version=string(pkgversion(IB)), backend_config="paired public algorithms",
        callers=1, t_min=before["t_min"], input_seed, order_seed=seed,
        calibration_before=before, source_state=source,
        extra=Dict("complete" => false, "disturbed" => true, "prewarmed" => true,
                   "blocks" => blocks, "seconds_budget" => seconds, "quick" => false))
    path = record_path(suite, "innerblas", 1, header["run_id"])
    rows = Dict{String,Any}[]
    try
        for block in 1:blocks
            for i in shuffle(rng, collect(eachindex(pairs)))
                p = pairs[i]
                reverse_order = orders[i][block]
                for (position, j) in enumerate(reverse_order ? (2, 1) : (1, 2))
                    t = p.trials[j]
                    fields = trial_time(t; seconds)
                    @assert !fields["allocated"]
                    push!(rows, merge(copy(t.fields), fields,
                        Dict("pair" => p.label, "block" => block, "position" => position,
                             "order" => reverse_order ? "BA" : "AB")))
                end
            end
            println("Completed selection block $block"); flush(stdout)
        end
        after = calibrate(; callers=[1], buffers)
        drift = calibration_drift(before, after)
        changed = git_state() != source
        merge!(header, Dict("calibration_after" => after, "calibration_drift" => drift,
                           "source_changed" => changed, "disturbed" => drift > 0.05 || changed,
                           "complete" => !changed))
        @assert !changed "source changed during the measurement"
    finally
        write_record(path, header, rows)
        println("Record: $path"); flush(stdout)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && fast_selections_main(ARGS)
