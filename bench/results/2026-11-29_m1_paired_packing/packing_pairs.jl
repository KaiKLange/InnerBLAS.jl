# Run at the repository root with --project=bench -t2.
include(joinpath(pwd(), "bench", "matrix_callers.jl"))

function packing_policies()
    profile = IB.gemm_profile(Float32, :default)
    a = profile.bysize
    columns = IB.gemm_profile(Float32, :neon).bysize.a_columns
    @assert columns === IB.PackThreshold(0, 0, 0, 192^3)
    @assert a.a_columns === IB.PackThreshold(96, 6, 12, 128^3)
    adjusted = IB.BySize(a.unpacked, a.packed; a_columns=columns, a.a_rows, a.both,
        a.trsm, a.trsm_transposed, a.rank_k, a.rank_k_transposed, a.rank_k_small, a.strides)
    candidate = IB.GemmProfile(:column_cutoff, profile.unpacked, profile.packed,
                               adjusted, profile.trsm)
    return (FocusVariant("portable-fast", IB.Fast(), true),
            FocusVariant("columns192", IB.Fast(candidate), true))
end

# Both policies use the same addresses. Each caller owns a separate set of
# matrices and enough workspace for either policy.
function timed_arm(b, case, operands)
    times = zeros(20, 2)
    barrier = SpinBarrier(2)
    failure = Ref{Any}(nothing)
    failure_lock = ReentrantLock()
    Threads.@threads :static for w in 1:2
        try
            o = operands[w]
            call!(b, case, restore!(case, o))
            for r in axes(times, 1)
                restore!(case, o)
                wait_barrier(barrier)
                start = time_ns()
                Base.donotdelete(call!(b, case, o))
                times[r, w] = (time_ns() - start) / 1e9
                wait_barrier(barrier)
            end
        catch err
            fail_barrier!(barrier, failure, failure_lock, err)
        end
    end
    isnothing(failure[]) || throw(failure[])
    return rounds_summary(times)
end

function main(seed, order_seed)
    check_measurement_settings()
    BLAS.set_num_threads(1)
    source = measurement_source_state()
    @assert !source.dirty && Sys.CPU_NAME == image_target() == "apple-m1"
    @assert image_threads() == 1 && Threads.nthreads() == 2
    variants = packing_policies()
    cases = map(Iterators.product((127, 128), ("dense", "padded"))) do (n, layout)
        c = Case(GemmKernel('N', 'N', n), Float32, n, n; alpha=1.0, beta=0.5)
        bytes = maximum(b -> IB.gemm_workspace_size(Float32, n, n, n, b.alg), variants)
        ops = map(1:2) do w
            o = caller_operands(first(variants), c, 2n + w, layout, seed)
            merge(o, (; ws=Vector{UInt8}(undef, bytes)))
        end
        for b in variants
            timed_arm(b, c, ops)
            for o in ops
                @assert allocated_bytes(b, c, o) == 0
                @assert check_results(b, c, o, [o.y]; λ=6).passed
            end
        end
        (; c, layout, ops)
    end
    buffers = calibration_buffers(; callers=2)
    GC.gc()
    before = calibrate(; callers=[2], buffers)
    suite = "m1-packing-pairs"
    header = record_header(; suite, backend="innerblas", backend_version=string(pkgversion(IB)),
        backend_config="two simultaneous callers, adjacent AB/BA", callers=2,
        t_min=before["t_min"], input_seed=seed, order_seed, calibration_before=before,
        source_state=source, extra=Dict("blocks"=>30, "rounds"=>20,
            "experiment_sha256"=>file_hash(@__FILE__), "prewarmed"=>true))
    rng = StableRNG(order_seed)
    order = [shuffle(rng, repeat([false, true], 15)) for _ in cases]
    rows = Dict{String,Any}[]
    for block in 1:30
        for i in shuffle(rng, collect(1:length(cases)))
            (; c, layout, ops) = cases[i]
            reverse_order = order[i][block]
            # Check both callers' last timed outputs before the next arm overwrites them.
            for (position, j) in enumerate(reverse_order ? (2, 1) : (1, 2))
                b = variants[j]
                t = timed_arm(b, c, ops)
                checks = [check_results(b, c, o, [o.y]; λ=6) for o in ops]
                @assert all(x -> x.passed, checks)
                push!(rows, merge(case_fields(c), Dict("variant"=>b.name, "layout"=>layout,
                    "block"=>block, "position"=>position, "order"=>reverse_order ? "BA" : "AB",
                    "seconds_slowest_median"=>t.slowest_median, "seconds_slowest_min"=>t.slowest_min,
                    "checked_callers"=>length(checks), "workspace_bytes"=>length(ops[1].ws),
                    "a_strides"=>collect(strides(ops[1].A)), "b_strides"=>collect(strides(ops[1].B)))))
            end
        end
    end
    after = calibrate(; callers=[2], buffers)
    @assert git_state() == source
    drift = calibration_drift(before, after)
    merge!(header, Dict("calibration_after"=>after, "calibration_drift"=>drift,
        "disturbed"=>!(drift <= 0.05), "complete"=>true, "source_changed"=>false,
        "warm_allocation_bytes"=>0))
    path = record_path(suite, "innerblas", 2, header["run_id"])
    write_record(path, header, rows)
    println("Saved ", path)
end
main(parse.(Int, ARGS)...)
