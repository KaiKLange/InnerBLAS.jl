include(joinpath(pwd(), "bench", "matrix_callers.jl"))
include("identity.jl")

function study(family)
    if family == "qr"
        dims = ((63,63), (65,63), (63,65), (64,64), (65,65), (66,66), (68,68), (72,64), (64,72), (72,65), (65,72))
        return [Case(GeqrfKernel(), Float64, m, n) for (m,n) in dims],
               (FocusVariant("unblocked", IB.vectorized_geqrf(Float64), true),
                FocusVariant("blocked", IB.blocked_geqrf(Float64), true))
    elseif family == "thin"
        return [Case(TrmmKernel('L','L','N','N'), Float32, m, 7; alpha=0.7)
                for m in (88,112,136,176,208)],
               (FocusVariant("unpacked", IB.default_algorithm(IB.trmm!, Float32), false),
                FocusVariant("candidate", IB.Fast(), true))
    end
    if startswith(family, "gemm")
        n = parse(Int, family[5:end])
        cases = [Case(GemmKernel(t,'N',n), Float32, n,n; alpha=1, beta=0.5) for t in ('N','T')]
    else
        @assert startswith(family, "trsm")
        n = parse(Int, family[5:end])
        cases = [Case(TrsmKernel('L','L','N','N'), Float32, n,n; alpha=0.7)]
    end
    return cases, (resolve_backend(backend_from_name("innerblas-fast"), [Float32]), OpenBLASBackend())
end

inputs(b, c, i, seed) = backend_operands(b, c, make_operands(c, input_rng(seed, i)))
inputs(b::FocusVariant, c, i, seed) = variant_operands(b, c, i, seed)

function run_arm(b, c, i, seed, callers, rounds)
    return time_rounds(b, c, () -> inputs(b, c, i, seed), callers; rounds)
end

function session(family, seed, path, identity)
    cases, arms = study(family)
    callers = Threads.nthreads()
    source = measurement_source_state()
    @assert !source.dirty && git_state() == source
    @assert !(arms[2] isa LibraryBackend) || callers == 2
    expected = Dict()
    checks = Dict()
    for (i,c) in enumerate(cases), (a,b) in enumerate(arms)
        t = run_arm(b,c,i,seed,callers,2)
        check = check_results(b,c,inputs(b,c,i,seed),t.results)
        @assert check.passed && !t.allocated
        expected[i,a] = t.results
        checks[i,a] = check_fields(check)
    end
    if family == "thin"
        for i in eachindex(cases)
            @assert isequal(expected[i,1], expected[i,2])
        end
    end
    # The last pair times the first arm twice to expose position and timing noise.
    rng = StableRNG(seed + 79)
    seq = [shuffle(rng,repeat([false,true],15)) for _ in 1:length(cases)+1]
    buffers = calibration_buffers(; callers)
    GC.gc()
    counts = collect(1:callers)
    before = calibrate(; callers=counts, buffers)
    library = arms[2] isa LibraryBackend
    library && prepare_backend!(arms[2], Machine(before).peak["Float64"][1])
    header = record_header(; suite=family, backend="paired", callers,
        backend_version=backend_version(InnerBLASBackend()), backend_config=string(BLAS.get_config()),
        input_seed=seed, order_seed=seed+79, t_min=before["t_min"], calibration_before=before,
        source_state=source, extra=merge(identity, Dict("script_sha256"=>file_hash(@__FILE__),
            "blocks"=>30, "rounds"=>12)))
    rows = Dict{String,Any}[]
    for block in 1:30, pair in shuffle(rng,collect(eachindex(seq)))
        control = pair > length(cases)
        i = control ? 1 : pair
        c = cases[i]
        for (position, arm) in enumerate(seq[pair][block] ? (2,1) : (1,2))
            a = control ? 1 : arm
            b = arms[a]
            t = run_arm(b,c,i,seed,callers,12)
            # Re-use the independent preflight oracle only for exactly equal outputs.
            check = checks[i,a]
            if !isequal(t.results, expected[i,a])
                check = check_fields(check_results(b,c,inputs(b,c,i,seed),t.results))
            end
            @assert check["check_passed"] && !t.allocated
            details = case_fields(c)
            if c.kernel isa GeqrfKernel
                details["plain_borrows_workspace"] = IB.takes_task_workspace(IB.geqrf!,IB.Fast(),Float64,(c.m,c.n))
            end
            push!(rows,merge(check,details,Dict("pair"=>pair, "block"=>block, "arm"=>arm,
                "backend"=>backend_name(b),"control"=>control,"position"=>position,"batch"=>t.batch,
                "seconds"=>t.slowest_median,"minimum"=>t.slowest_min,"allocated"=>t.allocated)))
        end
    end
    after = calibrate(; callers=counts, buffers)
    drift = calibration_drift(before,after)
    @assert git_state()==source && BLAS.get_num_threads()==1
    merge!(header,Dict("calibration_after"=>after,"calibration_drift"=>drift,"disturbed"=>!(drift<=0.05),
                       "source_changed"=>false,"complete"=>true))
    write_record(path, header, rows)
    println(family, " seed ",seed," drift ",round(100drift;digits=2),"%"); flush(stdout)
    return drift
end

function main(family, seed, path)
    check_measurement_settings()
    BLAS.set_num_threads(1)
    identity = image_identity(family == "thin")
    session(family, seed, path, identity)
end
main(ARGS[1], parse(Int,ARGS[2]), ARGS[3])
