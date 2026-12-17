# Compare complex diagonal solves without changing the loaded library on disk.
# Use a separate process per variant. Run from the repository root.
using InnerBLAS, LinearAlgebra, Random, SHA, TOML
const IB = InnerBLAS
const variant = ARGS[1]
const seed = parse(Int, ARGS[2])
const filename = ARGS[3]
const src = dirname(pathof(IB))
@assert variant in ("base", "shared", "outline")
@assert all(T -> !(T <: Complex), IB.PRECOMPILE_TYPES)
@assert !isfile(filename)
BLAS.set_num_threads(1)
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
module Cal
    for file in ("common.jl", "model.jl", "calibration.jl")
        include(joinpath(pwd(), "bench", file))
    end
end
Cal.check_measurement_settings()
function source_hash()
    files = sort([joinpath(d, f) for (d, _, fs) in walkdir(src) for f in fs if endswith(f, ".jl")])
    return bytes2hex(sha256(join([relpath(p, src) * "\0" * read(p, String) for p in files], "\0")))
end
const initial = source_hash()
const cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
const image = Base.ocachefile_from_cachefile(cache)
const image_sha = bytes2hex(open(sha256, image))

# Only the diagonal block is normalized. Accumulation uses the original panels.
# For a single vector of rows, the solve has no later vectors to update.
function experiment()
    code = read(joinpath(src, "level3", "trsm", "tile.jl"), String)
    extract(start) = first(split(code[first(findlast(start, code)):end], "\nend\n")) * "\nend\n"
    tile = extract("@noinline function trsm_tile_left!")
    variant == "base" && return tile
    solve = extract("@generated function trsm_solve_left!")
    function swap(s, a, b)
        @assert length(findall(a, s)) == 1
        return replace(s, a => b)
    end
    solve = swap(solve, "trsm_solve_left!", "probe_solve!")
    solve = swap(solve, "d::TrsmPanel{Complex{F}},", "d::StridedPanel{Complex{F}}, cv::Bool,")
    off = raw"er, ei = reim(-d[i + $g, i + $l])"
    diag = raw"pointer(d, i + $l, i + $l))...))"
    solve = swap(solve, off, off * "\n                                      ei = ifelse(cv, -ei, ei)")
    solve = swap(solve, diag, diag * "\n                                  dl = ifelse(cv, conj(dl), dl)")
    if variant == "outline"
        solve = replace(solve, "Expr(:meta, :inline)" => "Expr(:meta, :noinline)")
    end
    call = "trsm_solve_left!(Val(W), Val(R), Val(NR), fwd, form, unit, d, c, accs, rows)"
    tile = swap(tile, call, """
        if T <: Complex && R == 1 && NR > 1 && W * sizeof(real(T)) <= 64 &&
           c isa ColumnPanel && d isa Union{ColumnPanel,TransposedPanel} &&
           form isa Union{TileProduct{false,false,false}, TileProduct{true,false,false}}
            s = d isa ColumnPanel ? StridedPanel{T}(d.p, 1, d.cs) : StridedPanel{T}(d.p, d.ld, d.step)
            probe_solve!(Val(W), Val(R), Val(NR), fwd, TileProduct{false,false,false}(), unit,
                         s, form isa TileProduct{true,false,false}, c, accs, rows)
        else
            $call
        end""")
    return solve * tile
end
const replacement = experiment()
Base.include_string(IB, replacement, "trsm_probe.jl")

# Count the first cached code instance of each method instance, as a proxy
# for retained inference. JIT string bytes cannot estimate full image size.
function census()
    counts = Dict{String,Any}()
    for name in (:trsm_solve_left!, :probe_solve!, :trsm_tile_left!, :trsm_tile_sum,
                 :trsm_tile_accumulate)
        isdefined(IB, name) || continue
        cached = strings = bytes = 0
        for meth in methods(getfield(IB, name)), mi in Base.specializations(meth)
            mi isa Core.MethodInstance && isdefined(mi, :cache) || continue
            ci = mi.cache
            ci isa Core.CodeInstance || continue
            cached += 1
            if isdefined(ci, :inferred) && ci.inferred isa String
                strings += 1
                bytes += sizeof(ci.inferred)
            end
        end
        counts[string(name)] = Dict("cached"=>cached, "strings"=>strings, "ir_bytes"=>bytes)
    end
    return counts
end

function launcher(A::Matrix{T}, X, fa::F, alpha, forward, unit) where {T,F}
    m, n = size(X)
    width = Val(32 ÷ sizeof(real(T)))
    form = IB.tile_product(T, fa, IB.NoTrans(), Val(false))
    a = IB.tile_scalar(T, alpha)
    return function ()
        GC.@preserve A X IB.trsm_left!(width, Val(1), Val(6), Val(1), forward, form,
            unit, fa, a, pointer(A), stride(A, 2), pointer(X), stride(X, 2), m, n)
        return nothing
    end
end
function fixture(rng, T, m, n, u, t, d)
    A = randn(rng, T, m, m) ./ real(T)(8sqrt(m))
    A[diagind(A)] .+= T(2, 0.25)
    d == 'U' && (A[diagind(A)] .= T(NaN))
    B = randn(rng, T, m, n)
    X = copy(B)
    a = T(0.75, -0.125)
    expected = BLAS.trsm!('L', u, t, d, a, A, copy(B))
    run = launcher(A, X, IB.op_flag(t, T), a, (u == 'L') == (t == 'N'), d == 'U')
    return (;run, reset=()->copyto!(X,B), X, expected, A, a, B, u, t, d)
end
function check(f)
    f.reset()
    f.run()
    ref = IB.trsm!('L', f.u, f.t, f.d, f.a, f.A, copy(f.B), IB.Reference())
    @assert isequal(ref, f.X)
    err = norm(f.X - f.expected) / norm(f.expected)
    @assert err <= 8 * size(f.X, 1) * eps(real(eltype(f.X)))
    digest = bytes2hex(sha256(reinterpret(UInt8, vec(f.X))))
    f.reset()
    bytes = @allocated f.run()
    @assert bytes == 0
    return (;err, digest, bytes)
end
function timed(@nospecialize(run))
    start = compilation_stamp()
    Base.invokelatest(run)
    return collect(compilation_seconds(start, compilation_stamp()))
end
function cold()
    rows = Dict{String,Any}[]
    flags = isodd(seed) ? "NTC" : "CTN"
    for T in (ComplexF32, ComplexF64), t in flags
        f = fixture(Xoshiro(seed), T, 37, 11, 'L', t, 'N')
        first = timed(f.run)
        f.reset()
        second = timed(f.run)
        @assert second[2] == 0
        @assert norm(f.X - f.expected) <= 8 * 37 * eps(real(T)) * norm(f.expected)
        push!(rows, Dict("type"=>string(T), "flag"=>string(t), "first"=>first, "second"=>second))
    end
    return rows
end
function sample(f, reps)
    elapsed = UInt64(0)
    for _ in 1:reps
        f.reset()
        start = time_ns()
        f.run()
        elapsed += time_ns() - start
    end
    return elapsed / reps
end
function warm()
    cases = [(T, m, n, u, t, d) for T in (ComplexF32,ComplexF64) for m in (33,37,96)
             for n in (2,3,4,5,6,7,11) for u in "UL" for t in "NTC" for d in "UN"]
    fixtures = [fixture(Xoshiro(seed+i), x...) for (i,x) in enumerate(cases)]
    checks = map(check, fixtures)
    reps = [clamp(ceil(Int, 150000 / max(1, sample(f, 8))), 1, 2048) for f in fixtures]
    buffers = Cal.calibration_buffers(; callers=1)
    Cal.calibrate(; buffers)
    samples = [Float64[] for _ in cases]
    rng = Xoshiro(seed)
    orders = [randperm(rng, length(cases)) for _ in 1:9]
    GC.gc()
    before = Cal.calibrate(; buffers)
    for order in orders, i in order
        push!(samples[i], sample(fixtures[i], reps[i]))
    end
    after = Cal.calibrate(; buffers)
    rows = [Dict("case"=>join(cases[i], "/"), "bits"=>checks[i].digest,
                 "error"=>checks[i].err, "allocated"=>checks[i].bytes,
                 "ns"=>samples[i], "reps"=>reps[i]) for i in eachindex(cases)]
    return Dict("before"=>before, "after"=>after, "drift"=>Cal.calibration_drift(before, after),
                "rows"=>rows)
end

Base.cumulative_compile_timing(true)
timed(() -> nothing)
const prior = census()
const cold_rows = cold()
const post = census()
Base.cumulative_compile_timing(false)
variant == "base" || @assert post["probe_solve!"]["cached"] > 0
const result = merge(warm(), Dict("variant"=>variant, "seed"=>seed, "source_sha256"=>initial,
    "julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME, "threads"=>Threads.nthreads(),
    "target"=>Cal.image_target(), "settings"=>Cal.julia_settings(),
    "precompiled"=>string.(collect(IB.PRECOMPILE_TYPES)), "image_sha256"=>image_sha,
    "script_sha256"=>bytes2hex(open(sha256, @__FILE__)),
    "probe_sha256"=>bytes2hex(sha256(replacement)), "cold"=>cold_rows,
    "cache_before"=>prior, "cache_after"=>post))
@assert initial == source_hash() && image_sha == bytes2hex(open(sha256, image))
open(io -> TOML.print(io, result; sorted=true), filename, "w")
