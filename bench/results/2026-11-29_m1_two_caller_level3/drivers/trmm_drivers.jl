# Compare the shipped normal left TRMM drivers on the workload with the
# largest two-caller Fast/OpenBLAS gap. Run from the checkout root.
include(joinpath(pwd(), "bench", "matrix_callers.jl"))

function arm(b, c, index, seed, layout)
    make() = caller_operands(b, c, index, layout, seed)
    t = time_rounds(b, c, make, 2; rounds=12)
    o = make()
    check = check_results(b, c, o, t.results; λ=6.0)
    @assert check.passed && !t.allocated
    return merge(check_fields(check), Dict("variant"=>b.name, "seconds"=>t.slowest_median,
        "minimum"=>t.slowest_min, "batch"=>t.batch, "allocated"=>t.allocated,
        "a_strides"=>collect(strides(o.A)), "b_strides"=>collect(strides(o.B)),
        "workspace_bytes"=>b.workspace ? length(o.ws) : 0))
end

function main(layout, seed, order_seed)
    @assert layout in ("dense", "padded") && Threads.nthreads() == 2
    check_measurement_settings()
    source = measurement_source_state()
    @assert !source.dirty && image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    BLAS.set_num_threads(1)
    T = Float32
    portable = FocusVariant("fast", IB.Fast(), true)
    no_workspace = FocusVariant("vectorized-no-workspace", IB.default_algorithm(IB.trmm!, T), false)
    force_packed = FocusVariant("packed", IB.gemm_profile(T, :default).packed, true)
    neon = FocusVariant("fast-neon", IB.Fast(IB.gemm_profile(T, :neon)), true)
    orders = (32, 64, 65, 128, 256, 512)
    cases = [Case(TrmmKernel('L','L','N','N'), T, n, n; alpha=0.7) for n in orders]
    pairs = []
    for (index, c) in enumerate(cases)
        # The shipped real driver stays unpacked through 64 and packs above.
        # Compare the alternative driver, then change only the profile policy.
        opposite = c.n <= 64 ? force_packed : no_workspace
        push!(pairs, (index, opposite), (index, neon))
        baseline = caller_operands(portable, c, index, layout, seed)
        reference = copy(call!(portable, c, restore!(c, baseline)))
        for b in (portable, opposite, neon)
            o = caller_operands(b, c, index, layout, seed)
            @assert reinterpret(UInt32, vec(reference)) == reinterpret(UInt32, vec(copy(call!(b, c, restore!(c, o)))))
            arm(b, c, index, seed, layout)
        end
    end
    # This control has the same in-place packing decision as the order-128 case.
    push!(pairs, (4, portable))
    rng = StableRNG(order_seed)
    sequences = [shuffle(rng, repeat([false, true], 15)) for _ in pairs]
    GC.gc()
    buffers = calibration_buffers(; callers=2)
    before = calibrate(; callers=[2], buffers)
    header = record_header(; suite="m1-trmm-drivers", backend="paired",
        backend_version=backend_version(InnerBLASBackend()), backend_config="explicit TRMM algorithms",
        callers=2, t_min=before["t_min"], input_seed=seed, order_seed, calibration_before=before,
        source_state=source, extra=Dict("layout"=>layout, "blocks"=>30, "rounds"=>12,
            "experiment_sha256"=>file_hash(@__FILE__), "bits_checked"=>true))
    rows = Dict{String,Any}[]
    for block in 1:30
        for pair in shuffle(rng, collect(eachindex(pairs)))
            index, alt = pairs[pair]
            c = cases[index]
            rev = sequences[pair][block]
            for (position, role) in enumerate(rev ? (2,1) : (1,2))
                r = arm(role == 1 ? portable : alt, c, index, seed, layout)
                push!(rows, merge(case_fields(c), r, Dict("pair"=>pair, "block"=>block,
                    "position"=>position, "arm"=>role, "order"=>rev ? "BA" : "AB")))
            end
        end
    end
    after = calibrate(; callers=[2], buffers)
    @assert git_state() == source
    drift = calibration_drift(before, after)
    merge!(header, Dict("calibration_after"=>after, "calibration_drift"=>drift,
        "disturbed"=>!(drift <= 0.05), "complete"=>true, "source_changed"=>false))
    path = record_path("m1-trmm-drivers-"*layout,"paired",2,header["run_id"])
    write_record(path,header,rows)
    println("Record: ",path)
end
main(ARGS[1], parse(Int,ARGS[2]), parse(Int,ARGS[3]))
