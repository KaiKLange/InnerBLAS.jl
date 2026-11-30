# Run from the root of the measured revision with --project=bench -t1.
include(joinpath(pwd(), "bench", "matrix_callers.jl"))
push!(LOAD_PATH, pwd())  # Dependencies of source-loaded package copies.
module Candidate end
const src = joinpath(pwd(), "src")
const patch = joinpath(@__DIR__, "candidate.patch")
const candidate_root = mktempdir()
cp(src, joinpath(candidate_root, "src"))
cd(joinpath(candidate_root, "src")) do
    run(`patch -s -p1 -i $patch`)
end
Base.include(Candidate, joinpath(candidate_root, "src", "InnerBLAS.jl"))

struct TrmmProbe{A} <: Backend
    alg::A
end
const baseline = TrmmProbe(IB.Fast())
const candidate = TrmmProbe(Candidate.InnerBLAS.Fast())
const packed = IB.gemm_profile(Float32,:default).packed
const explicit = FocusVariant("narrow-packed", IB.Packed{4,2,6,1}(packed.mc,packed.kc,packed.nc), true)
kernel(::IB.Fast) = IB
kernel(::Candidate.InnerBLAS.Fast) = Candidate.InnerBLAS

function call!(b::TrmmProbe, c::Case{TrmmKernel}, o)
    k = c.kernel
    return kernel(b.alg).trmm!(k.side, k.uplo, k.trans, k.diag, c.alpha, o.A, o.B, o.ws, b.alg)
end

function inputs(b, c, layout, seed)
    o = caller_operands(FocusVariant("fast", IB.Fast(), true), c, 1, layout, seed)
    @assert kernel(b.alg).trmm_workspace_size(Float32, 'L', c.m, c.n, b.alg) == length(o.ws)
    return o
end

inputs(b::FocusVariant, c, layout, seed) = caller_operands(b,c,1,layout,seed)

function arm(b, c, layout, seed)
    make() = inputs(b, c, layout, seed)
    t = time_rounds(b, c, make, Threads.nthreads(); rounds=12)
    check = check_results(FocusVariant("fast", IB.Fast(), true), c, make(), t.results)
    @assert !t.allocated && check.passed
    return merge(check_fields(check), Dict("seconds"=>t.slowest_median, "minimum"=>t.slowest_min,
        "batch"=>t.batch, "allocated"=>t.allocated))
end

function check_bits(c, layout, seed)
    o = inputs(baseline, c, layout, seed)
    ref = copy(call!(baseline, c, restore!(c, o)))
    for b in (candidate, explicit)
        other = inputs(b,c,layout,seed)
        actual = call!(b, c, restore!(c, other))
        @assert reinterpret(UInt32, vec(ref)) == reinterpret(UInt32, vec(copy(actual)))
    end
end

function main(layout, seed, order_seed, path)
    check_measurement_settings()
    source = measurement_source_state()
    @assert !source.dirty && startswith(source.commit, "be3e22b6")
    @assert image_target() == Sys.CPU_NAME == "apple-m1" && image_threads() == 1
    callers = Threads.nthreads()
    @assert callers in (1,2) && layout in ("dense", "padded")
    BLAS.set_num_threads(1)
    shapes = [(128,128),(127,95),(129,131),(256,256),(512,512)]
    cases = [Case(TrmmKernel('L','L','N','N'), Float32, m,n; alpha=0.7) for (m,n) in shapes]
    for c in cases
        check_bits(c, layout, seed)
        for b in (baseline, candidate, explicit)
            arm(b, c, layout, seed)
        end
    end
    # The public packed algorithm changes the rectangular update as well as
    # the diagonal shape. Compare it directly to the diagonal-only candidate.
    pairs = [(k,a,explicit,name) for k in eachindex(cases)
             for (a,name) in ((baseline,"fast-public"),(candidate,"diagonal-public"))]
    rng = StableRNG(order_seed)
    sequences = [shuffle(rng, repeat([false,true], 15)) for _ in pairs]
    GC.gc()
    buffers = calibration_buffers(; callers)
    before = calibrate(; callers=[callers], buffers)
    header = record_header(; suite="m1-trmm-public", backend="paired",
        backend_version=backend_version(InnerBLASBackend()), backend_config="Fast and public narrow Packed",
        callers, t_min=before["t_min"], input_seed=seed, order_seed, calibration_before=before,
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
    after = calibrate(; callers=[callers], buffers)
    @assert git_state() == source
    drift = calibration_drift(before, after)
    merge!(header, Dict("calibration_after"=>after, "calibration_drift"=>drift,
        "disturbed"=>drift>0.05, "bits_checked"=>true, "complete"=>true))
    write_record(path, header, rows)
end

main(ARGS[1], parse(Int, ARGS[2]), parse(Int, ARGS[3]), abspath(ARGS[4]))
