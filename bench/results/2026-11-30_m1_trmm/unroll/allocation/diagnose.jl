# Run from the root of the measured revision with --project=bench -t2.
include(joinpath(pwd(), "bench", "matrix_callers.jl"))
push!(LOAD_PATH, pwd())  # Dependencies of source-loaded package copies.
module Candidate end
module Control end
const src = joinpath(pwd(), "src")
const patch = joinpath(@__DIR__, "candidate.patch")
const candidate_root = mktempdir()
cp(src, joinpath(candidate_root, "src"))
cd(joinpath(candidate_root, "src")) do
    run(`patch -s -p1 -i $patch`)
end
Base.include(Control, joinpath(src, "InnerBLAS.jl"))
Base.include(Candidate, joinpath(candidate_root, "src", "InnerBLAS.jl"))

struct TrmmProbe{A} <: Backend
    alg::A
end
const baseline = TrmmProbe(IB.Fast())
const candidate = TrmmProbe(Candidate.InnerBLAS.Fast())
const control = TrmmProbe(Control.InnerBLAS.Fast())
kernel(::IB.Fast) = IB
kernel(::Candidate.InnerBLAS.Fast) = Candidate.InnerBLAS
kernel(::Control.InnerBLAS.Fast) = Control.InnerBLAS

function call!(b::TrmmProbe, c::Case{TrmmKernel}, o)
    k = c.kernel
    return kernel(b.alg).trmm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg)
end

function inputs(b, c, layout, seed)
    o = caller_operands(FocusVariant("fast", IB.Fast(), true), c, 1, layout, seed)
    @assert kernel(b.alg).trmm_workspace_size(Float32, 'L', c.m, c.n, b.alg) == length(o.ws)
    return o
end

function arm(b, c, layout, seed)
    make() = inputs(b, c, layout, seed)
    t = time_rounds(b, c, make, 2; rounds=12)
    check = check_results(FocusVariant("fast", IB.Fast(), true), c, make(), t.results)
    @assert !t.allocated && check.passed
    return merge(check_fields(check), Dict("seconds"=>t.slowest_median, "minimum"=>t.slowest_min,
        "batch"=>t.batch, "allocated"=>t.allocated))
end

function check_bits(c, layout, seed)
    o = inputs(baseline, c, layout, seed)
    ref = copy(call!(baseline, c, restore!(c, o)))
    for b in (candidate, control)
        actual = call!(b, c, restore!(c, o))
        @assert reinterpret(UInt32, vec(ref)) == reinterpret(UInt32, vec(copy(actual)))
    end
end

function main(layout, seed, order_seed, path)
    check_measurement_settings()
    source = measurement_source_state()
    @assert !source.dirty && startswith(source.commit, "be3e22b6")
    @assert image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    @assert Threads.nthreads() == 2 && layout in ("dense", "padded")
    BLAS.set_num_threads(1)
    shapes = [(512,512), (511,257), (257,131)]
    cases = [Case(TrmmKernel('L','L','N','N'), Float32, m,n; alpha=0.7) for (m,n) in shapes]
    for c in cases
        check_bits(c, layout, seed)
        for b in (baseline, candidate, control)
            arm(b, c, layout, seed)
        end
    end
    # Compare the source-loaded candidate with both the shipped package and
    # an identically source-loaded baseline to expose code-placement effects.
    pairs = [(1, baseline, candidate, "fast-candidate"), (1, baseline, control, "fast-control"),
             (1, control, candidate, "control-candidate"), (2, baseline, candidate, "fast-candidate"),
             (3, baseline, candidate, "fast-candidate")]
    rng = StableRNG(order_seed)
    sequences = [shuffle(rng, repeat([false,true], 15)) for _ in pairs]
    GC.gc()
    buffers = calibration_buffers(; callers=2)
    before = calibrate(; callers=[2], buffers)
    header = record_header(; suite="m1-trmm-unroll", backend="paired",
        backend_version=backend_version(InnerBLASBackend()), backend_config="two concurrent Fast calls",
        callers=2, t_min=before["t_min"], input_seed=seed, order_seed, calibration_before=before,
        source_state=source, extra=Dict("layout"=>layout, "blocks"=>30, "rounds"=>12,
            "script_sha256"=>file_hash(@__FILE__), "patch_sha256"=>file_hash(patch),
            "candidate_file_sha256"=>file_hash(joinpath(candidate_root,"src/level3/trmm_packed.jl")),
            "original_file_sha256"=>file_hash(joinpath(src,"level3/trmm_packed.jl"))))
    rows = Dict{String,Any}[]
    for block in 1:30, i in shuffle(rng, collect(eachindex(pairs)))
        k,a,b,name = pairs[i]
        rev = sequences[i][block]
        for (position, role) in enumerate(rev ? (2,1) : (1,2))
            c = cases[k]
            row = arm(role == 1 ? a : b, c, layout, seed)
            push!(rows, merge(row, case_fields(c), Dict("pair"=>name, "block"=>block,
                "position"=>position, "arm"=>role, "order"=>rev ? "BA" : "AB")))
        end
    end
    after = calibrate(; callers=[2], buffers)
    @assert git_state() == source
    drift = calibration_drift(before, after)
    merge!(header, Dict("calibration_after"=>after, "calibration_drift"=>drift,
        "disturbed"=>drift>0.05, "bits_checked"=>true, "complete"=>true))
    write_record(path, header, rows)
end

let
    for (m,n) in ((512,512),(511,257),(257,131))
        c = Case(TrmmKernel('L','L','N','N'),Float32,m,n; alpha=0.7)
        check_bits(c,"dense",2237)
        make() = inputs(candidate,c,"dense",2237)
        o=make()
        t=time_rounds(candidate,c,make,2;rounds=3)
        check=check_results(FocusVariant("fast",IB.Fast(),true),c,o,t.results)
        println((shape=(m,n), allocated=allocated_bytes(candidate,c,o), numerical=check.passed, timed_allocation=t.allocated))
    end
end
