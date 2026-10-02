# Sweep of the parameters of `Vectorized` for the level 1 kernels, to choose
# defaults that are the same on every machine (implementation plan, section 5,
# "Defaults of Vectorized"). One run times every candidate `Vectorized{W,U}` on
# this host and writes a record; `summarize` reads the records of several
# machines and ranks the candidates by their worst ratio to the fastest
# candidate of each machine, so that a default is chosen for all of them at
# once rather than for the host. Every candidate gives the error bounds of its
# kernel; candidates differ in speed and, for the reductions, in the order of
# the sums and so in the last bits.
#
# Usage:
#   julia --project=bench bench/sweep_defaults.jl run [options]
#   julia --project=bench bench/sweep_defaults.jl summarize <record.toml>...
#
# Options of `run`:
#   --kernels=dot,asum         kernels (default all: dot, asum, nrm2, iamax, axpy!,
#                              axpby!, scal!, copy!, swap!, fill!, rot!)
#   --eltypes=Float64          element types (default the four BLAS types)
#   --widths=16,32,64,128      vector sizes in bytes; W = bytes ÷ sizeof(T)
#   --unrolls=1,2,4,8          vectors per main-loop iteration; the default of
#                              each kernel and type is always a candidate
#   --seconds=0.05             Chairmarks time budget per case
#   --quick                    two sizes, quick calibration, for smoke runs
#   --order-seed=2             seed of the case order
#   --out=doc/measurements     directory of the record
#
# Sizes: 7, 31, 100 and 257 elements, and for each data cache level the
# length at which the vector operands of the kernel fill a quarter of it, each
# with the arrays at offsets 0 and 1 element from a 64-byte boundary. copy! and
# fill! take `Streaming{W,U}` with the default threshold, so that the sweep
# changes their loop and not their stores. The process should run on one
# core of a quiet machine, as for bench/run.jl (plan, section 1.2), for
# example under `taskset -c 2` on Linux.

include("harness.jl")
using Chairmarks
using Random: shuffle
using StableRNGs

const IB = InnerBLAS

const SWEEP_DEFAULTS = Dict{String,Any}(
    "kernels" => ["dot", "asum", "nrm2", "iamax", "axpy!", "axpby!", "scal!", "copy!",
                  "swap!", "fill!", "rot!"],
    "eltypes" => ["Float32", "Float64", "ComplexF32", "ComplexF64"],
    "widths" => ["16", "32", "64", "128"], "unrolls" => ["1", "2", "4", "8"],
    "seconds" => 0.05, "quick" => false, "order-seed" => 2, "out" => MEASUREMENT_DIR)

const SWEEP_ELTYPES = Dict("Float32" => Float32, "Float64" => Float64,
                           "ComplexF32" => ComplexF32, "ComplexF64" => ComplexF64)

# The vector operands of each kernel, for the sizes of the cache levels.
const OPERANDS = Dict("dot" => 2, "asum" => 1, "nrm2" => 1, "iamax" => 1, "axpy!" => 2,
                      "axpby!" => 2, "scal!" => 1, "copy!" => 2, "swap!" => 2,
                      "fill!" => 1, "rot!" => 2)

# A call of `kernel` with algorithm `alg` on x and y. The scalars keep the data
# bounded over repeated calls: scal! multiplies by -1 or i, axpby! takes
# β = -1, and rot! is a rotation.
function sweep_call(kernel::String, alg, x::AbstractVector{T},
                    y::AbstractVector{T}) where {T}
    a = T <: Complex ? T(0.6, 0.8) : T(0.5)
    kernel == "dot" && return () -> IB.dot(x, y, alg)
    kernel == "asum" && return () -> IB.asum(x, alg)
    kernel == "nrm2" && return () -> IB.nrm2(x, alg)
    kernel == "iamax" && return () -> IB.iamax(x, alg)
    kernel == "axpy!" && return () -> IB.axpy!(a, x, y, alg)
    kernel == "axpby!" && return () -> IB.axpby!(a, x, -one(T), y, alg)
    kernel == "scal!" && return () -> IB.scal!(T <: Complex ? T(0, 1) : -one(T), x, alg)
    kernel == "copy!" && return () -> IB.copy!(y, x, alg)
    kernel == "swap!" && return () -> IB.swap!(x, y, alg)
    kernel == "fill!" && return () -> IB.fill!(x, a, alg)
    kernel == "rot!" &&
        return () -> IB.rot!(x, y, real(T)(0.6), T <: Complex ? T(0.48, 0.64) : T(0.8), alg)
    error("unknown kernel $kernel; known: $(join(SWEEP_DEFAULTS["kernels"], ", "))")
end

sweep_algorithm(kernel::String, W::Int, U::Int) =
    kernel in ("copy!", "fill!") ? IB.Streaming{W,U}(IB.DEFAULT_STREAMING_BYTES) :
    IB.Vectorized{W,U}()

function default_parameters(kernel::String, x::AbstractVector, y::AbstractVector)
    f = Dict("dot" => IB.dot, "asum" => IB.asum, "nrm2" => IB.nrm2, "iamax" => IB.iamax,
             "axpy!" => IB.axpy!, "axpby!" => IB.axpby!, "scal!" => IB.scal!,
             "copy!" => IB.copy!, "swap!" => IB.swap!, "fill!" => IB.fill!,
             "rot!" => IB.rot!)[kernel]
    alg = OPERANDS[kernel] == 1 ? IB.default_algorithm(f, x) : IB.default_algorithm(f, x, y)
    W, U = typeof(alg).parameters
    return (W, U)
end

# A vector of n elements of T whose first element lies `offset` elements after
# a 64-byte boundary: Julia allocates arrays of 4096 bytes and more at such
# boundaries, and the parent is at least that long.
function placed_vector(rng, ::Type{T}, n::Int, offset::Int) where {T}
    parent = randn(rng, T, max(n + offset, cld(4096, sizeof(T))))
    UInt(pointer(parent)) % 64 == 0 ||
        error("the parent array is not at a 64-byte boundary")
    return view(parent, (offset + 1):(offset + n))
end

function sweep_sizes(kernel::String, ::Type{T}, quick::Bool) where {T}
    quick && return [("short", 31), ("L1", 512)]
    sizes = [("short", 7), ("short", 31), ("short", 100), ("short", 257)]
    for level in cache_levels()
        n = level["bytes"] ÷ (4 * OPERANDS[kernel] * sizeof(T))
        n >= 512 && push!(sizes, (level["name"], n))
    end
    return sizes
end

function run_sweep(opts)
    check_measurement_settings()
    kernels = opts["kernels"]
    eltypes = [SWEEP_ELTYPES[e] for e in opts["eltypes"]]
    widths = parse.(Int, opts["widths"])
    unrolls = parse.(Int, opts["unrolls"])
    quick = opts["quick"]
    # The workloads, in a fixed order that keys their inputs (`input_index`),
    # so that every candidate of a workload, and every grid, times the same
    # numbers; and the candidates of each workload, the grid plus the
    # default of the kernel and type, so that the summary always has the
    # default to compare with.
    cases = []
    workloads = [(; kernel, T, level, n, offset)
                 for kernel in kernels for T in eltypes
                 for (level, n) in sweep_sizes(kernel, T, quick) for offset in (0, 1)]
    for (input_index, w) in enumerate(workloads)
        candidates = [(bytes ÷ sizeof(w.T), U) for bytes in widths for U in unrolls]
        default = default_parameters(w.kernel, zeros(w.T, 0), zeros(w.T, 0))
        default in candidates || push!(candidates, default)
        for (W, U) in candidates
            W >= 1 || continue
            try
                IB.Vectorized{W,U}()
            catch err
                err isa ArgumentError || rethrow()
                continue
            end
            push!(cases, (; w.kernel, w.T, w.level, w.n, w.offset, W, U, input_index))
        end
    end
    order = shuffle(StableRNG(opts["order-seed"]), collect(eachindex(cases)))
    println("calibrating ($(quick ? "quick" : "full"))")
    buffers = calibration_buffers(; callers=1, quick)
    before = calibrate(; callers=[1], quick, buffers)
    rows = Dict{String,Any}[]
    for (i, index) in enumerate(order)
        c = cases[index]
        rng = StableRNG(c.input_index)
        x = placed_vector(rng, c.T, c.n, c.offset)
        y = placed_vector(rng, c.T, c.n, c.offset)
        dW, dU = default_parameters(c.kernel, x, y)
        f = sweep_call(c.kernel, sweep_algorithm(c.kernel, c.W, c.U), x, y)
        f()
        t = minimum(@be $f() seconds = opts["seconds"]).time
        push!(rows, Dict{String,Any}("kernel" => c.kernel, "eltype" => string(c.T),
                                     "level" => c.level, "n" => c.n,
                                     "offset" => c.offset, "W" => c.W, "U" => c.U,
                                     "input_index" => c.input_index,
                                     "bytes" => c.W * sizeof(c.T),
                                     "default" => (c.W, c.U) == (dW, dU),
                                     "seconds_min" => t))
        println(rpad("[$i/$(length(order))]", 14), rpad(c.kernel, 8), rpad(c.T, 11),
                rpad("$(c.level) n=$(c.n) offset=$(c.offset)", 28),
                rpad("W=$(c.W) U=$(c.U)", 12), round(1e9 * t; sigdigits=4), " ns")
    end
    println("calibrating again")
    after = calibrate(; callers=[1], quick, buffers)
    drift = calibration_drift(before, after)
    header = record_header(; suite="defaults", backend="innerblas",
                           backend_version=string(pkgversion(InnerBLAS)),
                           backend_config="Vectorized{W,U} candidates", callers=1,
                           t_min=before["t_min"], input_seed=0,
                           order_seed=opts["order-seed"], calibration_before=before,
                           calibration_after=after,
                           extra=Dict{String,Any}("calibration_drift" => drift,
                                                  "disturbed" => drift > 0.05,
                                                  "quick" => quick,
                                                  "seconds_budget" => opts["seconds"],
                                                  "image_target" => image_target()))
    path = write_record(record_path("defaults", "innerblas", 1, header["run_id"];
                                    dir=opts["out"]), header, rows)
    drift > 0.05 &&
        println("calibration drift $(round(100drift; digits=1))% marks the run disturbed")
    println("record: ", path)
    return path
end

# The CPU target of the loaded InnerBLAS package image, which fixes the
# instructions that the kernels use: the loader takes any valid image, so the
# host's name does not determine it.
function image_target()
    path = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    path === nothing && return "unknown"
    try
        targets = Base.parse_image_targets(Base.parse_cache_header(path)[6])
        return join((t.name for t in targets), ", ")
    catch
        return "unknown"
    end
end

# For each kernel and element type: the ratio of each candidate's time to the
# fastest candidate's for each case, combined over the cases of a machine by
# the geometric mean, and the largest of these over the machines. The
# candidates are listed by that largest ratio, with the current default marked.
function summarize(paths)
    isempty(paths) && error("summarize needs at least one record")
    records = [TOML.parsefile(p) for p in paths]
    for r in records
        r["suite"] == "defaults" || error("$(r["suite"]) is not a record of this sweep")
        get(r, "disturbed", false) && println("note: a disturbed record: $(r["run_id"])")
    end
    names = ["$(r["cpu"]) $(get(r, "image_target", "")) $(first(r["run_id"], 8))"
             for r in records]
    groups = Dict{Tuple{String,String},Vector{Any}}()
    for (m, r) in enumerate(records), row in r["rows"]
        push!(get!(groups, (row["kernel"], row["eltype"]), []), (m, row))
    end
    for key in sort!(collect(keys(groups)))
        entries = groups[key]
        best = Dict{Tuple{Int,String,Int,Int},Float64}()
        for (m, row) in entries
            k = (m, row["level"], row["n"], row["offset"])
            best[k] = min(get(best, k, Inf), row["seconds_min"])
        end
        ratios = Dict{Tuple{Int,Int},Dict{Int,Vector{Float64}}}()
        default = Set{Tuple{Int,Int}}()
        for (m, row) in entries
            p = (row["W"], row["U"])
            row["default"] && push!(default, p)
            k = (m, row["level"], row["n"], row["offset"])
            push!(get!(get!(ratios, p, Dict{Int,Vector{Float64}}()), m, Float64[]),
                  row["seconds_min"] / best[k])
        end
        geo(v) = exp(sum(log, v) / length(v))
        table = [(p, [haskey(d, m) ? geo(d[m]) : NaN for m in eachindex(records)])
                 for (p, d) in ratios]
        worst(v) = any(isnan, v) ? Inf : maximum(v)
        sort!(table; by=t -> worst(t[2]))
        println("\n$(key[1]) $(key[2]): geometric mean of time / fastest candidate")
        println("  ", rpad("W, U", 12), join((rpad("machine $m", 12) for m in
                                               eachindex(records))), "worst")
        for (p, v) in first(table, 8)
            mark = p in default ? "  (default)" : ""
            println("  ", rpad("$(p[1]), $(p[2])", 12),
                    join((rpad(round(x; digits=3), 12) for x in v)),
                    round(worst(v); digits=3), mark)
        end
        for p in default
            any(t -> t[1] == p, first(table, 8)) && continue
            v = table[findfirst(t -> t[1] == p, table)][2]
            println("  ", rpad("$(p[1]), $(p[2])", 12),
                    join((rpad(round(x; digits=3), 12) for x in v)),
                    round(worst(v); digits=3), "  (default)")
        end
    end
    println("\nmachines:")
    for (m, name) in enumerate(names)
        println("  machine $m: $name")
    end
    return nothing
end

function main(args)
    isempty(args) && error("usage: sweep_defaults.jl run [options] | " *
                           "summarize <record.toml>...")
    command = args[1]
    if command == "run"
        run_sweep(parse_args(args[2:end], String[], SWEEP_DEFAULTS))
    elseif command == "summarize"
        summarize(args[2:end])
    else
        error("unknown command $command; known: run, summarize")
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
