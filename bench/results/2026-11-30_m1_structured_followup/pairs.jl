const prior = joinpath(pwd(),"bench/results/2026-11-30_m1_product_followup")
include(joinpath(pwd(),"bench/matrix_callers.jl"))
include(joinpath(prior, "identity.jl"))
const family = ARGS[1]

function neon(T, side, rule)
    a = IB.gemm_profile(T,:neon).bysize
    threshold = IB.PackThreshold(rule...)
    alg = IB.BySize(a.unpacked,a.packed,side == :nn ? threshold : a.a_columns,
        side == :tn ? threshold : a.a_rows, side == :tt ? threshold : a.both,
        a.trsm,a.trsm_transposed,a.rank_k,a.rank_k_transposed,a.rank_k_small,a.strides)
    return FocusVariant("shipped",a,true),FocusVariant("candidate",alg,true)
end

function study(name)
    if name == "trmm"
        return [Case(TrmmKernel('L','L','N','N'),Float32,m,n;alpha=0.7)
                 for m in (88,112,136,176,208) for n in (6,7,8)],
               (FocusVariant("unpacked", IB.default_algorithm(IB.trmm!,Float32),false),
                FocusVariant("packed",IB.Fast(),true))
    elseif startswith(name,"symv")
        T = occursin("32",name) ? Float32 : Float64
        cases = [Case(SymvKernel(false,u),T,n,n;alpha=0.7,beta=b)
                 for u in ('L','U') for n in (29,31,33,63) for b in (0,-0.3)]
        d = IB.default_algorithm(IB.symv!,zeros(T,0,0),T[],T[])
        arms = endswith(name,"fused") ? (FocusVariant("default",d,true), FocusVariant("fused",IB.fused_symv(d,T),true)) :
               (FocusVariant("fast",IB.Fast(),true),OpenBLASBackend())
    else
        if name == "f32nn"
            T,side,rule = Float32,:nn,(0,0,0,56623104)
            dims = ((191,131,287),(193,147,259),(255,189,319))
        elseif name in ("f32tn","f32narrow")
            T,side = Float32,:tn
            rule = name=="f32tn" ? (96,12,16,110592) : (128,24,0,0)
            dims = ((129,23,79),(129,24,79),(129,25,79),(383,257,13),(511,509,11),(511,509,17))
        elseif name == "f64nn"
            T,side,rule = Float64,:nn,(0,0,0,56623104)
            dims = ((95,159,139),(95,161,139),(127,161,129))
        else
            # Restrict the earlier ComplexF32 fit to deeper products. Shallow
            # products near the new shape cutoffs regressed in the first grid.
            T = ComplexF32
            side,rule = name=="c32tn" ? (:tn,(32,24,96,64000)) : (:tt,(48,24,64,0))
            dims = side==:tn ? ((33,25,79),(33,25,97),(65,33,127),(129,511,11)) :
                                ((25,49,5),(25,49,65),(49,65,97),(129,193,13))
        end
        ta,tb = side==:nn ? ('N','N') : side==:tn ? ('T','N') : ('T','T')
        cases = [Case(GemmKernel(ta,tb,k),T,m,n;alpha=0.7,beta=-0.3) for (m,n,k) in dims]
        arms = neon(T,side,rule)
    end
    return repeat(cases;inner=2), arms
end

layout(i) = family=="trmm" || iseven(i) ? "padded" : "dense"
function inputs(b,c,i,seed)
    index = family=="trmm" ? i : cld(i,2)
    o = b isa FocusVariant ? variant_operands(b,c,index,seed) :
                             backend_operands(b,c,make_operands(c,input_rng(seed,index)))
    layout(i) == "dense" && return o
    pad(A) = caller_matrix_view(A,1)
    c.kernel isa SymvKernel && return merge(o,(; A=pad(o.A)))
    c.kernel isa GemmKernel && return merge(o,(; A=pad(o.A), B=pad(o.B), y=pad(o.y)))
    return merge(o,(; A=pad(o.A), B=pad(o.B)))
end

function run_arm(b, c, i, seed, callers, rounds)
    return time_rounds(b, c, () -> inputs(b, c, i, seed), callers; rounds)
end

function session(family, seed, path, identity)
    cases, arms = study(family)
    callers = Threads.nthreads()
    source = measurement_source_state()
    @assert !source.dirty && git_state() == source
    @assert callers in (1,2)
    expected = Dict()
    checks = Dict()
    for (i,c) in enumerate(cases), (a,b) in enumerate(arms)
        t = run_arm(b,c,i,seed,callers,2)
        check = check_results(b,c,inputs(b,c,i,seed),t.results)
        @assert check.passed && !t.allocated
        expected[i,a] = t.results
        checks[i,a] = check_fields(check)
    end
    if family == "trmm"
        for i in eachindex(cases)
            @assert isequal(expected[i,1], expected[i,2])
        end
    end
    # The last pair times the first arm twice to expose position and timing noise.
    rng = StableRNG(seed + 79)
    seq = [shuffle(rng,repeat([false,true],15)) for _ in 1:length(cases)+1]
    buffers = calibration_buffers(; callers)
    GC.gc()
    counts = callers == 2 && arms[2] isa LibraryBackend ? [1, 2] : [callers]
    before = calibrate(; callers=counts, buffers)
    library = arms[2] isa LibraryBackend
    library && prepare_backend!(arms[2], Machine(before).peak["Float64"][1])
    header = record_header(; suite=family, backend="paired", callers,
        backend_version=backend_version(InnerBLASBackend()), backend_config=string(BLAS.get_config()),
        input_seed=seed, order_seed=seed+79, t_min=before["t_min"], calibration_before=before,
        source_state=source, extra=merge(identity, Dict("script_sha256"=>file_hash(@__FILE__),
            "blocks"=>30, "rounds"=>6)))
    rows = Dict{String,Any}[]
    for block in 1:30, pair in shuffle(rng,collect(eachindex(seq)))
        control = pair > length(cases)
        i = control ? 1 : pair
        c = cases[i]
        for (position, arm) in enumerate(seq[pair][block] ? (2,1) : (1,2))
            a = control ? 1 : arm
            b = arms[a]
            t = run_arm(b,c,i,seed,callers,6)
            # Re-use the independent preflight oracle only for exactly equal outputs.
            check = checks[i,a]
            if !isequal(t.results, expected[i,a])
                check = check_fields(check_results(b,c,inputs(b,c,i,seed),t.results))
            end
            @assert check["check_passed"] && !t.allocated
            details = case_fields(c)
            details["layout"] = layout(i)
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
    identity = image_identity(family == "trmm")
    session(family, seed, path, identity)
end
main(ARGS[1], parse(Int,ARGS[2]), ARGS[3])
