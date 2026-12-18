# Run from the repository root in a fresh process per image and seed.
using InnerBLAS, LinearAlgebra, Random, SHA, TOML
const IB = InnerBLAS
const (mode, variant) = ARGS[1], ARGS[2]
const seed = parse(Int, ARGS[3])
const raw = ARGS[4]
const src = dirname(pathof(IB))
@assert mode in ("grid", "cold") && variant in ("base", "nt")
@assert !isdefined(IB, :probe_solve!)
@assert Threads.nthreads() == 1
BLAS.set_num_threads(1)
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
module Cal
    for file in ("common.jl", "model.jl", "calibration.jl")
        include(joinpath(pwd(), "bench", file))
    end
end
Cal.check_measurement_settings()
@assert Cal.image_target() == Sys.CPU_NAME == "apple-m1" && Cal.image_threads() == 1

# Use the original inputs, checks and timer. Exclude the in-memory replacement
# and the top-level experiment so the calls use the installed image unchanged.
const probe = read(joinpath(pwd(), "bench", "results", "2026-12-17_m1_compilation_followup",
                            "probe.jl"), String)
function definitions(first_marker, next_marker)
    lo = first(only(findall(first_marker, probe)))
    hi = first(only(findall(next_marker, probe)))
    include_string(Main, probe[lo:prevind(probe, hi)])
end
definitions("function source_hash()", "const initial = source_hash()")
definitions("function census()", "function warm()")

const image = Base.ocachefile_from_cachefile(Base.pkgorigins[Base.PkgId(IB)].cachepath)
const digest = bytes2hex(open(sha256, image))
const source = source_hash()
@assert startswith(realpath(image), realpath(first(DEPOT_PATH)) * "/")
@assert (variant == "base") == (realpath(src) == realpath("src"))
if mode == "grid"
    @assert IB.PRECOMPILE_TYPES == (Float32, Float64, ComplexF32, ComplexF64)
else
    @assert isempty(IB.PRECOMPILE_TYPES)
end
const census_name = mode == "grid" ? (variant == "base" ? "all" : "nt") :
                                     (variant == "base" ? "none" : "nt-none")
@assert digest == TOML.parsefile(joinpath(raw, "$census_name.toml"))["image_sha256"]

# Classify cached single-vector solves by the actual diagonal panel type.
# Keep the product form in the key so that a C solve cannot count as a T.
function solve_panels()
    rows = String[]
    for meth in methods(IB.trsm_solve_left!), mi in Base.specializations(meth)
        mi isa Core.MethodInstance && isdefined(mi, :cache) &&
            mi.cache isa Core.CodeInstance || continue
        p = mi.specTypes.parameters
        length(p) == 11 && p[3] === Val{1} && p[9] <: IB.ColumnPanel || continue
        T = p[9].parameters[1]
        T in (ComplexF32, ComplexF64) || continue
        w, n = p[2].parameters[1], p[4].parameters[1]
        n > 1 && w * sizeof(real(T)) <= 64 || continue
        form = p[6] === IB.TileProduct{false,false,false} ? "plain" :
               p[6] === IB.TileProduct{true,false,false} ? "conj" : "other"
        push!(rows, join((T, w, n, form, nameof(p[8])), "/"))
    end
    return sort!(rows)
end

function launch_fast(A, X, a, u, t, d)
    return () -> IB.trsm!('L', u, t, d, a, A, X, IB.Fast())
end
function launch_packed(A::Matrix{T}, X, a, u, t, d) where {T}
    alg = IB.Packed{32 ÷ sizeof(real(T)),1,6,1}(64, 64, 96)
    ws = Vector{UInt8}(undef, IB.trsm_workspace_size(T, 'L', size(X)..., alg))
    return () -> IB.trsm!('L', u, t, d, a, A, X, ws, alg)
end
function entries(f)
    args = (f.A, f.X, f.a, f.u, f.t, f.d)
    return (f, merge(f, (; run=launch_fast(args...))), merge(f, (; run=launch_packed(args...))))
end

function grid()
    cases = [(T, m, n, u, t, d) for T in (ComplexF32, ComplexF64) for m in (33, 37, 96)
             for n in (2, 3, 4, 5, 6, 7, 11) for u in "UL" for t in "NTC" for d in "UN"]
    labels = [join((entry, x...), "/") for x in cases for entry in ("driver", "fast", "packed")]
    fixtures = [f for (i, x) in enumerate(cases) for f in entries(fixture(Xoshiro(seed+i), x...))]
    checks = map(check, fixtures)
    reps = [clamp(ceil(Int, 150000 / max(1, sample(f, 8))), 1, 2048) for f in fixtures]
    buffers = Cal.calibration_buffers(; callers=1)
    Cal.calibrate(; buffers)
    rng = Xoshiro(seed)
    orders = [randperm(rng, length(fixtures)) for _ in 1:9]
    for attempt in 1:5
        samples = [Float64[] for _ in fixtures]
        GC.gc()
        before = Cal.calibrate(; buffers)
        for order in orders, i in order
            push!(samples[i], sample(fixtures[i], reps[i]))
        end
        after = Cal.calibrate(; buffers)
        @assert all(c -> c["calibration_complete"] && c["power_mode"] == "normal", (before, after))
        drift = Cal.calibration_drift(before, after)
        rows = [Dict("case"=>labels[i], "bits"=>checks[i].digest, "error"=>checks[i].err,
                     "allocated"=>checks[i].bytes, "ns"=>samples[i], "reps"=>reps[i])
                for i in eachindex(labels)]
        save(Dict("rows"=>rows, "drift"=>drift, "before"=>before, "after"=>after), attempt)
        @show attempt drift
        flush(stdout)
        drift <= 0.05 && return
    end
    error("No stable grid for $variant at seed $seed")
end

const original_panels = solve_panels()
function save(data, attempt)
    @assert source == source_hash() && digest == bytes2hex(open(sha256, image))
    path = joinpath(raw, "$mode-$variant-$seed-$attempt.toml")
    @assert !isfile(path)
    merge!(data, Dict("seed"=>seed, "variant"=>variant, "mode"=>mode, "julia"=>string(VERSION),
                      "source_sha256"=>source, "image_sha256"=>digest, "settings"=>Cal.julia_settings(),
                      "initial_panels"=>original_panels, "panels"=>solve_panels(),
                      "probe_sha256"=>bytes2hex(sha256(probe)),
                      "script_sha256"=>bytes2hex(open(sha256, @__FILE__))))
    open(io -> TOML.print(io, data; sorted=true), path, "w")
end

if mode == "cold"
    Base.cumulative_compile_timing(true)
    timed(() -> nothing)
    prior = census()
    rows = cold()
    post = census()
    Base.cumulative_compile_timing(false)
    save(Dict("rows"=>rows, "cache_before"=>prior, "cache_after"=>post), 1)
else
    grid()
end
