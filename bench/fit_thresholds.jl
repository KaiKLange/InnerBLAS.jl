# Refit the packing thresholds of the `BySize` algorithm of `gemm!` on this host.
#
#   julia --project=bench bench/fit_thresholds.jl Float64 [--profile=default]
#       [--families=a_columns,a_rows,both,rank_k,rank_k_transposed,strides]
#       [--rounds=7] [--seconds=1e-3] [--max-loss=1.10] [--shapes=400] [--quick]
#       [--out=file.tsv] [--from=a.tsv,b.tsv]
#
# For each family, the script times the profile's `BySize` forced to its packed
# driver and forced to its unpacked driver (with the copy of `op(A)` that BySize
# takes when it does not pack) over a grid of shapes, in alternating rounds,
# and keeps the least time of each. Stored rank-k shapes that bypass the
# threshold do not enter either set. Every third shape is held out. A threshold
# is fitted on the other shapes: the candidate with the least total regret, the
# sum over shapes of log(chosen time / least time), among those whose packed
# choices are at most `max-loss` times the unpacked time on every training
# shape. The script prints the regret of the table entry and of the candidate
# on the training and the held-out shapes, and the candidate as a table entry.
#
# Families: `a_columns` ('N','N'), `a_rows` ('T','N') and `both` ('T','T') of
# `gemm!` with dense operands, `rank_k` and `rank_k_transposed` of `syrk!` (or
# `herk!` for a complex type), and `strides`. The transposed rank-k products
# give two entries: `rank_k_small` from the orders below
# `InnerBLAS.rank_k_small_rows(T)`, whose unpacked driver takes one-vector
# column groups, and `rank_k_transposed` from the others. The dimensions of
# the dense grids are 8 to 512, with products of at most `512^3`, reduced
# to about `--shapes` shapes per family. `strides`: the `StrideThreshold`s of the
# forms `nn`, `nt` and `tt` on blocks of a parent matrix with leading
# dimensions of 512 bytes to 32 KiB, odd and dense, against `BySize` without
# its stride thresholds. Thresholds change the speed only, so a refitted table
# keeps the bits of every profile.
#
# With `--from`, the script times nothing: it reads the cases of the families
# from files that `--out` wrote, with the least time of each case over the
# files, and fits and reports as above. `--max-loss=Inf` fits by the regret
# alone.
#
# `--profile` names a register file of `GEMM_TILES`, `default`, or `measured`
# (`measure_gemm_profile(T)`, once, before any timing; its tile and threshold
# family are printed). `--quick` takes a short grid, for a smoke test. With
# `--out`, the times go to a tab-separated file with a header of `#` lines:
# the host, the Julia version, the profile and the options.
# The working sets of the default grids reach a few MiB at the largest shapes.

using InnerBLAS
using LinearAlgebra
using Random
using SHA
const IB = InnerBLAS
include("cli.jl")
include("machine.jl")

const NEVER = IB.PackThreshold(0, 0, 0, typemax(Int))
const ALWAYS = IB.PackThreshold(0, 0, 0, 0)

fit_profile(T, name) =
    name == "measured" ? IB.measure_gemm_profile(T) : (IB.gemm_profile(T, Symbol(name)), nothing)

# `alg` with every shape threshold set to `t`, without the stride thresholds.
# The other fields, the block rules among them, stay.
function with_all(alg::IB.BySize, t::IB.PackThreshold)
    return IB.with_fields(alg; a_columns=t, a_rows=t, both=t, rank_k=t, rank_k_transposed=t,
                          rank_k_small=t, strides=IB.GEMM_NO_STRIDES)
end
without_strides(alg::IB.BySize) = IB.with_fields(alg; strides=IB.GEMM_NO_STRIDES)

@noinline function run_gemm(reps, ta, tb, A, B, C, ws, alg)
    for _ in 1:reps
        IB.gemm!(ta, tb, 0.7, A, B, 0.5, C, ws, alg)
    end
    return nothing
end
@noinline function run_rank_k(reps, trans, A, C, ws, alg)
    for _ in 1:reps
        if eltype(A) <: Complex
            IB.herk!('U', trans, 0.7, A, 0.5, C, ws, alg)
        else
            IB.syrk!('U', trans, 0.7, A, 0.5, C, ws, alg)
        end
    end
    return nothing
end

# The least seconds per call of each of the closures `fs`, which take a count
# of calls, over `rounds` rounds in which they alternate.
function least_times(fs, rounds, seconds)
    foreach(f -> f(1), fs)
    reps = 1
    while (@elapsed fs[1](reps)) < seconds && reps < 2^20
        reps *= 2
    end
    best = fill(Inf, length(fs))
    for r in 1:rounds, j in eachindex(fs)
        i = mod1(j + r, length(fs))
        best[i] = min(best[i], (@elapsed fs[i](reps)) / reps)
    end
    return best
end

# A case: the dimensions as rows, cols and k of the family's threshold, the
# column stride in bytes and alignment of the operands that the strides
# concern, and the unpacked and packed seconds.
struct FitCase
    form::String
    rows::Int
    cols::Int
    k::Int
    bytes::Int
    aligned::Bool
    ld::Int
    unpacked::Float64
    packed::Float64
end

const GRID = (8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512)
const QUICK_GRID = (12, 32, 64, 128)

function shape_grid(quick, flat::Bool, count::Int)
    dims = quick ? QUICK_GRID : GRID
    shapes = flat ? [(n, n, k) for n in dims for k in dims] :
             [(m, n, k) for m in dims for n in dims for k in dims if m * n * k <= 512^3]
    count > 0 || throw(ArgumentError("shapes must be positive"))
    # A stride coprime to the number of depths visits every k in a cycle.
    step = max(1, length(shapes) ÷ count)
    while gcd(length(dims), step) != 1
        step += 1
    end
    return shapes[1:step:end]
end

flags_of(family) = family == "a_columns" ? ('N', 'N') : family == "a_rows" ? ('T', 'N') :
                   ('T', 'T')

# The stored rank-k grid has dense columns and enough workspace to pack.
# Inside triangle_orders the tile or the layout selects the driver. Outside
# them a conflict of the columns of A can still force both calls to pack.
function uses_threshold(T, family, n, k, orders)
    family == "rank_k" || return true
    n in orders && return false
    return k < 32 || n < IB.rank_k_conflict_rows(T) ||
           n % (IB.RANK_K_CONFLICT_BYTES ÷ sizeof(T)) != 0
end

function time_family(T, alg, family, quick, rounds, seconds, count)
    packed, unpacked = with_all(alg, ALWAYS), with_all(alg, NEVER)
    cases = FitCase[]
    rank = family in ("rank_k", "rank_k_transposed")
    for (m, n, k) in shape_grid(quick, rank, count)
        uses_threshold(T, family, n, k, alg.triangle_orders) || continue
        rng = Xoshiro(m + 1000n + 10^6 * k)
        if rank
            trans = family == "rank_k" ? 'N' : (T <: Complex ? 'C' : 'T')
            A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
            C = randn(rng, T, n, n)
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, packed))
            t = least_times([r -> run_rank_k(r, trans, A, C, ws, unpacked),
                             r -> run_rank_k(r, trans, A, C, ws, packed)], rounds, seconds)
            push!(cases, FitCase(family, n, n, k, 0, true, n, t[1], t[2]))
        else
            ta, tb = flags_of(family)
            A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
            B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
            C = randn(rng, T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, packed))
            t = least_times([r -> run_gemm(r, ta, tb, A, B, C, ws, unpacked),
                             r -> run_gemm(r, ta, tb, A, B, C, ws, packed)], rounds, seconds)
            rows, cols = family == "both" ? (n, m) : (m, n)
            push!(cases, FitCase(family, rows, cols, k, 0, true, m, t[1], t[2]))
        end
    end
    return cases
end

const STRIDE_FORMS = (nn=('N', 'N'), nt=('N', 'T'), tt=('T', 'T'))

function time_strides(T, alg, quick, rounds, seconds)
    base, packed = without_strides(alg), with_all(alg, ALWAYS)
    sizes = quick ? (16, 48, 96) : (16, 24, 32, 40, 48, 64, 80, 96, 128, 160)
    extra = quick ? [(64, 64, 16)] :
            [(64, 64, 16), (64, 64, 32), (32, 32, 128), (128, 32, 32), (32, 128, 32),
             (128, 128, 16), (256, 16, 64), (16, 256, 64), (48, 48, 256)]
    shapes = vcat([(s, s, s) for s in sizes], extra)
    cases = FitCase[]
    for (name, (ta, tb)) in pairs(STRIDE_FORMS), (m, n, k) in shapes
        fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
        # Shapes that the shape thresholds pack already need no stride condition.
        IB.packs(alg, fa, fb, m, n, k) && continue
        ra, ca = ta == 'N' ? (m, k) : (k, m)
        rb, cb = tb == 'N' ? (k, n) : (n, k)
        rows = max(ra, rb, m)
        lds = unique([rows, rows + 1,
                      [b ÷ sizeof(T) for b in (512, 1024, 2048, 4096, 8192, 16384, 32768)
                       if b ÷ sizeof(T) >= rows]...])
        quick && (lds = unique([rows, rows + 1, max(rows, 4096 ÷ sizeof(T)),
                                max(rows, 32768 ÷ sizeof(T))]))
        for ld in lds
            P = randn(Xoshiro(m + n + k + ld), T, ld, ca + cb + n)
            A = view(P, 1:ra, 1:ca)
            B = view(P, 1:rb, (ca + 1):(ca + cb))
            C = view(P, 1:m, (ca + cb + 1):(ca + cb + n))
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, packed))
            t = least_times([r -> run_gemm(r, ta, tb, A, B, C, ws, base),
                             r -> run_gemm(r, ta, tb, A, B, C, ws, packed)], rounds, seconds)
            r_, c_ = name === :tt ? (n, m) : (m, n)
            push!(cases, FitCase(String(name), r_, c_, k, ld * sizeof(T),
                                 (ld * sizeof(T)) % 64 == 0, ld, t[1], t[2]))
        end
    end
    return cases
end

# Shape candidates of a `PackThreshold`.
const ROWS = (0, 8, 12, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384)
const KS = (0, 2, 4, 8, 12, 16, 24, 32, 48)
const WORKS = (0, [s^3 for s in 8:8:256]..., 320^3, 384^3, 448^3)
const SPANS = [2^p * 1024 for p in 4:12]

regret(chosen, c::FitCase) = log(chosen / min(c.unpacked, c.packed))
chosen_time(pack::Bool, c::FitCase) = pack ? c.packed : c.unpacked

function score(decide, cases)
    total, worst = 0.0, 1.0
    for c in cases
        pack = decide(c)
        total += regret(chosen_time(pack, c), c)
        pack && (worst = max(worst, c.packed / c.unpacked))
    end
    return total, worst
end

shape_packs(t::IB.PackThreshold, c::FitCase) = IB.packs(t, c.rows, c.cols, c.k)

function fit_shape(cases, max_loss)
    best = (Inf, NEVER)
    for r in ROWS, q in ROWS, k in KS, w in WORKS
        t = IB.PackThreshold(r, q, k, w)
        s, worst = score(c -> shape_packs(t, c), cases)
        worst <= max_loss && s < best[1] - 1e-9 && (best = (s, t))
    end
    return best[2]
end

stride_packs(t::IB.StrideThreshold, c::FitCase) =
    (shape_packs(t.aliased, c) && IB.spans(c.k, c.bytes, t.span)) ||
    (!c.aligned && shape_packs(t.unaligned, c))

# The stride threshold: the span and aliased size first, then the unaligned
# size, which must lower the regret by 0.05 to be kept. The sizes have at
# least 16 rows and columns, so that a small call fails the first comparisons.
function fit_stride(cases, max_loss)
    sizes = [IB.PackThreshold(r, q, 0, w) for r in ROWS[4:9] for q in ROWS[4:9]
             for w in (0, 24^3, 32^3, 48^3, 64^3)]
    none = IB.GEMM_NO_STRIDES.nn
    best = (score(c -> false, cases)[1], none)
    for span in SPANS, a in sizes
        t = IB.StrideThreshold(span, a)
        s, worst = score(c -> stride_packs(t, c), cases)
        worst <= max_loss && s < best[1] - 0.05 && (best = (s, t))
    end
    t0 = best[2]
    for u in sizes
        t = IB.StrideThreshold(t0.span, t0.aliased, u)
        s, worst = score(c -> stride_packs(t, c), cases)
        worst <= max_loss && s < best[1] - 0.05 && (best = (s, t))
    end
    return best[2]
end

split_cases(cases) = (cases[[i for i in eachindex(cases) if i % 3 != 0]],
                      cases[[i for i in eachindex(cases) if i % 3 == 0]])

show_threshold(t::IB.PackThreshold) = "t($(t.rows), $(t.cols), $(t.k), $(t.work))"
show_threshold(t::IB.StrideThreshold) =
    "StrideThreshold($(t.span), $(show_threshold(t.aliased)), $(show_threshold(t.unaligned)))"

function report(io, name, current, candidate, decide, cases)
    train, held = split_cases(cases)
    r(x) = lpad(string(round(x; digits=2)), 7)
    for (label, t) in (("table", current), ("candidate", candidate))
        a, wa = score(c -> decide(t, c), train)
        b, wb = score(c -> decide(t, c), held)
        println(io, rpad(name, 19), rpad(label, 10), "regret ", r(a), " train (",
                length(train), ", worst ", r(wa), "), ", r(b), " held out (", length(held),
                ", worst ", r(wb), ")  ", show_threshold(t))
    end
end

function write_cases(io, cases)
    println(io, "form\trows\tcols\tk\tld\tbytes\tunpacked_s\tpacked_s")
    for c in cases
        println(io, join((c.form, c.rows, c.cols, c.k, c.ld, c.bytes, c.unpacked, c.packed),
                         '\t'))
    end
end

# The cases of the files that `--out` wrote, by form, each with its least
# times over the files.
function read_cases(files)
    least = Dict{Tuple{String,Int,Int,Int,Int,Int},Tuple{Float64,Float64}}()
    order = Tuple{String,Int,Int,Int,Int,Int}[]
    for file in files, line in eachline(file)
        (startswith(line, '#') || startswith(line, "form")) && continue
        f = split(line, '\t')
        key = (String(f[1]), parse(Int, f[2]), parse(Int, f[3]), parse(Int, f[4]),
               parse(Int, f[5]), parse(Int, f[6]))
        length(f) == 8 || throw(ArgumentError("expected eight measurement columns in $file"))
        t = (parse(Float64, f[7]), parse(Float64, f[8]))
        all(v -> isfinite(v) && v > 0, t) || throw(ArgumentError("invalid timing in $file"))
        haskey(least, key) || push!(order, key)
        least[key] = min.(get(least, key, (Inf, Inf)), t)
    end
    return [FitCase(k[1], k[2], k[3], k[4], k[6], k[6] % 64 == 0, k[5], least[k]...)
            for k in order]
end

# Earlier archives stored the profile in the options line. Read its name as
# text so that replay never evaluates Julia expressions from a measurement.
function measurement_header(path)
    fields = Dict{String,String}()
    open(path) do io
        for line in eachline(io)
            startswith(line, "# ") || break
            key, value = split(line[3:end], " = "; limit=2)
            if key == "options"
                m = match(r"\"profile\" => \"(\w+)\"", value)
                m === nothing || (fields["profile"] = m[1])
            elseif key in ("host", "julia", "type", "packed", "unpacked", "profile",
                           "source", "threshold_family", "rounds", "seconds", "triangle_orders")
                fields[key] = value
            end
        end
    end
    for key in ("host", "julia", "type", "profile", "packed", "unpacked")
        haskey(fields, key) || throw(ArgumentError("$path has no $key header"))
    end
    return fields
end

# Older files omit the orders. Exclude the orders of their threshold
# family even when the measured tile that ran is no longer available.
function recorded_orders(T, family, header)
    haskey(header, "triangle_orders") || return IB.triangle_orders(T, family)
    parts = split(header["triangle_orders"], ':')
    length(parts) == 2 || throw(ArgumentError("invalid triangle_orders header"))
    lo, hi = parse.(Int, parts)
    1 <= lo && 0 <= hi || throw(ArgumentError("invalid triangle_orders header"))
    return lo:hi
end

function fit_source()
    root = joinpath(@__DIR__, "..", "src")
    files = sort([joinpath(dir, f) for (dir, _, names) in walkdir(root)
                  for f in names if endswith(f, ".jl")])
    push!(files, @__FILE__)
    return bytes2hex(sha256(join(bytes2hex(sha256(read(f))) for f in files)))
end

function threshold_family(T, alg, name)
    name == "measured" || return Symbol(name)
    return first(f for f in keys(IB.GEMM_THRESHOLDS) if
        all(k -> getproperty(alg, k) == getproperty(IB.gemm_thresholds(T, f), k),
            keys(IB.gemm_thresholds(T, f))))
end

function fit_thresholds_main(args)
    opts = parse_args(args, ["type"], Dict{String,Any}(
        "profile"=>"default",
        "families"=>["a_columns", "a_rows", "both", "rank_k", "rank_k_transposed", "strides"],
        "rounds"=>7, "seconds"=>1e-3, "max-loss"=>1.10, "shapes"=>400, "quick"=>false,
        "out"=>"", "from"=>String[]))
    T = Dict("Float32"=>Float32, "Float64"=>Float64, "ComplexF32"=>ComplexF32,
             "ComplexF64"=>ComplexF64)[opts["type"]]
    BLAS.set_num_threads(1)
    files, dest = opts["from"], opts["out"]
    timed = isempty(files)
    any(f -> ispath(dest) && Base.Filesystem.samefile(f, dest), files) &&
        throw(ArgumentError("output refers to an input measurement"))
    readback = read_cases(files)
    if timed
        profile, tile_times = fit_profile(T, opts["profile"])
        alg = profile.bysize
        family = threshold_family(T, alg, opts["profile"])
        header = Dict("host" => string(machine_identity()), "julia" => string(VERSION),
                      "type" => string(T), "profile" => opts["profile"], "source" => fit_source(),
                      "threshold_family" => string(family), "unpacked" => string(alg.unpacked),
                      "triangle_orders" => string(alg.triangle_orders),
                      "packed" => string(alg.packed), "seconds" => string(opts["seconds"]),
                      "rounds" => string(opts["rounds"]))
    else
        header = measurement_header(first(files))
        all(f -> measurement_header(f) == header, files) ||
            throw(ArgumentError("incompatible measurement headers"))
        header["type"] == string(T) && header["profile"] == opts["profile"] ||
            throw(ArgumentError("requested type or profile differs from the measurements"))
        isempty(readback) && throw(ArgumentError("input contains no measurements"))
        family = Symbol(get(header, "threshold_family", header["profile"]))
        family == :measured && throw(ArgumentError("measured archive lacks its threshold family"))
        orders = recorded_orders(T, family, header)
        filter!(c -> uses_threshold(T, c.form, c.rows, c.k, orders), readback)
        alg = nothing
    end
    current = IB.gemm_thresholds(T, family)
    # Buffer the small TSV so fitting and validation finish before publication.
    out = IOBuffer()
    for (k, v) in header
        println(out, "# ", k, " = ", v)
        println("# ", k, " = ", v)
    end
    if timed && tile_times !== nothing
        println(out, "# measured_tiles = ", tile_times)
    end
    println(out, "# fit_options = ", opts)
    timed || println(out, "# refit_host = ", machine_identity())
    entries = String[]
    has_cases = false

    for family in opts["families"]
        if family == "strides"
            cases = timed ? time_strides(T, alg, opts["quick"], opts["rounds"],
                                         opts["seconds"]) :
                    filter(c -> c.form in ("nn", "nt", "tt"), readback)
            isempty(cases) && continue
            write_cases(out, cases)
            fitted = String[]
            for form in ("nn", "nt", "tt")
                subset = filter(c -> c.form == form, cases)
                isempty(subset) && continue
                candidate = fit_stride(split_cases(subset)[1], opts["max-loss"])
                report(stdout, "strides.$form", getfield(current.strides, Symbol(form)),
                       candidate, (t, c) -> stride_packs(t, c), subset)
                push!(fitted, "$form=$(show_threshold(candidate))")
            end
            push!(entries, "strides=(" * join(fitted, ", ") * ")")
        else
            family in ("a_columns", "a_rows", "both", "rank_k", "rank_k_transposed") ||
                throw(ArgumentError("unknown family $family"))
            cases = timed ? time_family(T, alg, family, opts["quick"], opts["rounds"],
                                        opts["seconds"], opts["shapes"]) :
                    filter(c -> c.form == family, readback)
            isempty(cases) && continue
            write_cases(out, cases)
            # The transposed rank-k products decide by `rank_k_small` below
            # the rows of a small triangle and by `rank_k_transposed` from them.
            small = family == "rank_k_transposed" ? IB.rank_k_small_rows(T) : 0
            parts = small == 0 ? [(family, cases)] :
                    [("rank_k_small", filter(c -> c.rows < small, cases)),
                     (family, filter(c -> c.rows >= small, cases))]
            for (name, subset) in parts
                length(subset) < 3 && continue
                candidate = fit_shape(split_cases(subset)[1], opts["max-loss"])
                report(stdout, name, getfield(current, Symbol(name)), candidate,
                       (t, c) -> shape_packs(t, c), subset)
                push!(entries, "$name=$(show_threshold(candidate))")
            end
        end
        has_cases = true
        flush(stdout)
    end
    has_cases || throw(ArgumentError("no eligible measurements for the selected families"))
    println("Candidate entry for $T: (", join(entries, ", "), ")")
    if !isempty(dest)
        mktemp(dirname(abspath(dest))) do tmp, io
            write(io, take!(out))
            close(io)
            Base.Filesystem.rename(tmp, dest)
        end
    end
    return entries
end

abspath(PROGRAM_FILE) == @__FILE__() && fit_thresholds_main(ARGS)
