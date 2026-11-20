# Timings of the public Level 3 kernels for comparisons between package
# images, and the acceptance rule for a change that keeps the bits
# (bench/README.md, "Same-bits changes"). Base, StableRNGs, Random and
# InnerBLAS only.
#
# setarch x86_64 -R taskset -c 7 julia -t1 --project=bench bench/placement.jl time OUT.csv [--seconds=0.003] [--seed=1]
#     Time every case with the package image of this tree and write the
#     minimum and the median time per call. `setarch -R` gives every process
#     the same addresses.
# julia bench/placement.jl pad TREE K
#     Insert K steps of padding code at the head of the module of the clone
#     TREE, so that its package image places the kernels at other addresses.
# julia bench/placement.jl compare BASE NEW
#     Apply the acceptance rule to the runs of two trees and exit with status
#     1 when it rejects. A tree is given by the files of its builds, separated
#     by commas, the runs of the processes of one build joined by `+`:
#     a1.csv+a2.csv,b1.csv+b2.csv for two builds of two runs.
# julia bench/placement.jl null BUILD BUILD BUILD BUILD ...
#     The largest ratios between sets of builds of one source, each given by
#     the runs of its processes joined by `+`: what placement alone moves, for
#     every number of builds per tree that the builds allow.

# The median, without a dependency.
function median(values)
    v = sort!(collect(Float64, values))
    n = length(v)
    return isodd(n) ? v[(n + 1) ÷ 2] : (v[n ÷ 2] + v[n ÷ 2 + 1]) / 2
end

"""
    LIMITS

The largest time ratios that the acceptance rule allows, by the number of
builds of each tree: of the geometric mean over a family, the cases of one
kernel and element type; of the median over a group, the cases of one
kernel, element type and flags at every order; and of one case. They are the
largest ratios between two sets of builds of one source, eight builds with
two processes each on the Xeon W-2145 (`null`,
bench/results/2026-11-20_placement.md), rounded up: placement alone moves
the times by less. One build of a tree cannot be judged.
"""
const LIMITS = Dict(2 => (family=1.05, group=1.09, case=1.24),
                    3 => (family=1.04, group=1.07, case=1.16),
                    4 => (family=1.03, group=1.07, case=1.12))
# A difference of at most this many nanoseconds is not a difference of a case.
const CASE_NS = 2.0

# The key of a case: kernel, element type, flags and order.
struct Timing
    kernel::String
    eltype::String
    flags::String
    order::Int
    ns::Float64
    ns_median::Float64
end
case_key(t::Timing) = (t.kernel, t.eltype, t.flags, t.order)

function read_timings(path::AbstractString)
    timings = Dict{NTuple{4,Any},Timing}()
    for line in eachline(path)
        (startswith(line, '#') || startswith(line, "kernel,")) && continue
        f = split(line, ',')
        t = Timing(f[1], f[2], f[3], parse(Int, f[4]), parse(Float64, f[5]),
                   parse(Float64, f[6]))
        timings[case_key(t)] = t
    end
    return timings
end

# The geometric mean; one value is returned as it is.
geomean(values) =
    length(values) == 1 ? Float64(only(values)) : exp(sum(log, values) / length(values))

"""
    tree_times(builds) -> Dict

The time of each case for one tree from the runs of its builds, a vector of
the files of each build: the smallest time over the processes of a build,
which removes what differs between processes, and the geometric mean of
these over the builds, which averages their placements.
"""
function tree_times(builds)
    runs = [map(read_timings, files) for files in builds]
    cases = Set(keys(first(first(runs))))
    all(r -> Set(keys(r)) == cases, Iterators.flatten(runs)) ||
        error("the runs time different cases")
    return Dict(k => geomean([minimum(r[k].ns for r in build) for build in runs])
                for k in cases)
end

"""
    judge(base, new, limits) -> NamedTuple

The acceptance rule for the times per case of two trees (`tree_times`) and
the limits of their number of builds (`LIMITS`): the families and groups
whose ratio exceeds its limit, the cases slower by more than the limit of a
case and `CASE_NS`, the largest ratio of each kind, and whether the rule
accepts: no such family, group or case.
"""
function judge(base::Dict, new::Dict, limits)
    Set(keys(base)) == Set(keys(new)) || error("the trees time different cases")
    ratios = Dict(k => new[k] / base[k] for k in keys(base))
    collected(n) = (d = Dict{Any,Vector{Float64}}();
                    foreach(k -> push!(get!(d, k[1:n], Float64[]), ratios[k]), keys(ratios)); d)
    families = [(f, geomean(r)) for (f, r) in collected(2)]
    groups = [(g, median(r)) for (g, r) in collected(3)]
    cases = [(k, r) for (k, r) in ratios if new[k] - base[k] > CASE_NS]
    largest(xs) = maximum(last, xs; init=1.0)
    beyond(xs, limit) = sort!([x for x in xs if last(x) > limit])
    slow = (families=beyond(families, limits.family), groups=beyond(groups, limits.group),
            cases=beyond(cases, limits.case))
    return (; cases=length(ratios), family=largest(families), group=largest(groups),
            case=largest(cases), slow, accepted=all(isempty, slow))
end

function report(j)
    println(j.cases, " cases; largest ratio of a family ", round(j.family; digits=3),
            ", of a group ", round(j.group; digits=3), ", of a case ", round(j.case; digits=3))
    for (kind, found) in pairs(j.slow), (key, r) in found
        println("  ", kind, " ", join(key, ' '), ": ratio ", round(r; digits=3))
    end
    println(j.accepted ? "accepted" : "rejected")
    return j.accepted
end

# The builds of a tree on the command line: the builds separated by commas,
# the runs of the processes of a build by `+`.
parse_builds(arg::AbstractString) = [String.(split(b, '+')) for b in split(arg, ',')]
function limits_for(base, new)
    k = min(length(base), length(new), maximum(keys(LIMITS)))
    haskey(LIMITS, k) || error("no limits for $k build(s) of a tree; LIMITS has " *
                               join(sort!(collect(keys(LIMITS))), ", "))
    return LIMITS[k]
end

# Every split of builds of one source into two sets of `k`, as if the second
# were a changed tree: the ratios that placement alone gives, their median,
# their 95% quantile and the largest, which is returned.
function null_splits(builds, k::Integer)
    n = length(builds)
    n >= 2k || error("splits into two sets of $k need at least $(2k) builds")
    none = (family=Inf, group=Inf, case=Inf)
    found = (family=Float64[], group=Float64[], case=Float64[])
    for a in subsets(1:n, k), b in subsets(setdiff(1:n, a), k)
        j = judge(tree_times(builds[a]), tree_times(builds[b]), none)
        push!(found.family, j.family)
        push!(found.group, j.group)
        push!(found.case, j.case)
    end
    println(k, " build(s) per tree, ", length(found.case), " splits; median, 95% and largest ratio:")
    for (kind, r) in pairs(found)
        sort!(r)
        println("  ", rpad(kind, 7), join((round(x; digits=3) for x in
                                            (median(r), r[cld(19 * length(r), 20)], r[end])), "  "))
    end
    return map(last, found)
end
# The subsets of `k` elements of `items`, in order.
subsets(items, k::Integer) =
    k == 0 ? [Int[]] : [[items[i]; rest] for i in eachindex(items)
                        for rest in subsets(items[(i + 1):end], k - 1)]

# The padding: a function of K multiplications by distinct constants, compiled
# into the package image before the kernels.
function pad_tree(tree::AbstractString, k::Integer)
    path = joinpath(tree, "src", "InnerBLAS.jl")
    source = read(path, String)
    occursin("placement_pad", source) && error("the tree is padded already")
    head = "module InnerBLAS\n"
    occursin(head, source) || error("no module head in $path")
    steps = join(("    x = x * $(repr(0x9e3779b97f4a7c15 + UInt64(2i))) + $(repr(UInt64(i)))"
                  for i in 1:k), '\n')
    pad = """
    # Padding for placement studies (bench/placement.jl).
    @noinline function placement_pad(x::UInt64)
    $steps
        return x
    end
    precompile(placement_pad, (UInt64,))
    """
    write(path, replace(source, head => head * pad; count=1))
    return nothing
end

# The timed call: `n` calls, each after `restore`, through a function barrier
# with concrete arguments.
struct Restore{A}
    to::A
    from::A
end
(r::Restore)() = (copyto!(r.to, r.from); nothing)
struct NoRestore end
(::NoRestore)() = nothing
@noinline function sample(f::F, args::A, restore::R, n::Int) where {F,A,R}
    t0 = time_ns()
    for _ in 1:n
        restore()
        # Out of line, so that the entry point is the code of the package
        # image and not a copy compiled into this loop.
        @noinline f(args...)
    end
    return time_ns() - t0
end
# The minimum and the median time per call of 9 samples of about `seconds`.
function measure(f::F, args::A, restore::R, seconds::Float64) where {F,A,R}
    sample(f, args, restore, 2)
    n = 1
    while sample(f, args, restore, n) < 1e9 * seconds && n < 1 << 24
        n *= 2
    end
    times = [sample(f, args, restore, n) / n for _ in 1:9]
    return minimum(times), median(times)
end

# The packages are loaded for this command only (at the end of the file), so
# that the other commands run without the package image of the tree.
time_cases(out::AbstractString, seconds::Float64, seed::Int) =
    time_cases(Main.InnerBLAS, Main.StableRNGs.StableRNG(seed), Main.Random.shuffle, out,
               seconds, seed)
# The storage of the operands: one allocation, from which the matrices of
# each element type and order are taken at fixed offsets from a page
# boundary, so that their addresses within a page, and so the alignment of
# every load and the distances between the operands modulo 4 KiB, are the
# same in every process and for every tree.
mutable struct Slab
    const memory::Vector{UInt8}
    next::UInt
    count::Int
end
# The slab starts at a multiple of 2 MiB and asks for transparent huge pages
# on Linux, so that the offsets of the operands within a huge page, and with
# them the sets of the second-level cache that they occupy, are fixed too.
function Slab(bytes::Integer)
    huge = UInt(2) << 20
    m = Vector{UInt8}(undef, bytes + huge)
    start = cld(UInt(pointer(m)), huge) * huge
    Sys.islinux() && ccall(:madvise, Cint, (Ptr{Cvoid}, Csize_t, Cint), Ptr{Cvoid}(start),
                           bytes, 14)
    return Slab(m, start, 0)
end
# The next matrix: at the next page boundary plus 192 bytes per matrix taken
# before it, which keeps the first elements of the operands of a call apart
# modulo 4 KiB.
function matrix!(s::Slab, ::Type{T}, m::Int, n::Int) where {T}
    p = cld(s.next, UInt(4096)) * UInt(4096) + UInt(192 * (s.count % 16))
    s.next = p + UInt(m * n * sizeof(T))
    s.count += 1
    s.next <= UInt(pointer(s.memory)) + UInt(length(s.memory)) || error("the slab is full")
    return unsafe_wrap(Array, Ptr{T}(p), (m, n))
end

function time_cases(IB::Module, rng, shuffle, out::AbstractString, seconds::Float64,
                    seed::Int; types=(Float32, Float64, ComplexF32, ComplexF64),
                    orders=(2, 4, 8, 16, 32, 64, 128))
    cases = Any[]
    slab = Slab(64 << 20)
    ws = vec(matrix!(slab, UInt8, 1 << 22, 1))
    add(kernel, T, flags, n, f, args, restore=NoRestore()) =
        push!(cases, (Timing(kernel, string(T), flags, n, 0.0, 0.0), f, args, restore))
    for T in types, n in orders
        R = real(T)
        entry() = T <: Complex ? complex(randn(rng, R), randn(rng, R)) : randn(rng, R)
        matrix() = map!(_ -> entry() / n, matrix!(slab, T, n, n), 1:(n * n))
        A, B, C = matrix(), matrix(), matrix()
        # A triangle with a dominant diagonal, so that the solves stay bounded.
        S = matrix()
        for i in 1:n
            S[i, i] = 2
        end
        B0 = copyto!(matrix!(slab, T, n, n), B)
        a, b = R(0.5), R(0.25)
        ops = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        alg(f, arrays...) = IB.default_algorithm(f, arrays...)
        for ta in ops, tb in ops
            add("gemm!", T, "$ta$tb", n, IB.gemm!, (ta, tb, a, A, B, b, C, ws, alg(IB.gemm!, A, B, C)))
        end
        for uplo in ('U', 'L')
            for (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'))
                add("gemmt!", T, "$uplo$ta$tb", n, IB.gemmt!,
                    (uplo, ta, tb, a, A, B, b, C, ws, alg(IB.gemmt!, A, B, C)))
            end
            for side in ('L', 'R')
                add("symm!", T, "$side$uplo", n, IB.symm!,
                    (side, uplo, a, A, B, b, C, ws, alg(IB.symm!, A, B, C)))
                T <: Complex && add("hemm!", T, "$side$uplo", n, IB.hemm!,
                                    (side, uplo, a, A, B, b, C, ws, alg(IB.hemm!, A, B, C)))
                for trans in ops, diag in ('N', 'U')
                    add("trmm!", T, "$side$uplo$trans$diag", n, IB.trmm!,
                        (side, uplo, trans, diag, a, S, B, ws, alg(IB.trmm!, S, B)),
                        Restore(B, B0))
                    add("trsm!", T, "$side$uplo$trans$diag", n, IB.trsm!,
                        (side, uplo, trans, diag, a, S, B, ws, alg(IB.trsm!, S, B)),
                        Restore(B, B0))
                end
            end
            for trans in ('N', 'T')
                add("syrk!", T, "$uplo$trans", n, IB.syrk!,
                    (uplo, trans, a, A, b, C, ws, alg(IB.syrk!, A, C)))
                add("syr2k!", T, "$uplo$trans", n, IB.syr2k!,
                    (uplo, trans, a, A, B, b, C, ws, alg(IB.syr2k!, A, B, C)))
            end
            T <: Complex || continue
            for trans in ('N', 'C')
                add("herk!", T, "$uplo$trans", n, IB.herk!,
                    (uplo, trans, a, A, b, C, ws, alg(IB.herk!, A, C)))
                add("her2k!", T, "$uplo$trans", n, IB.her2k!,
                    (uplo, trans, a, A, B, b, C, ws, alg(IB.her2k!, A, B, C)))
            end
        end
    end
    # Two passes in a shuffled order and its reverse; each case keeps the
    # smaller of its minima and of its medians.
    order = shuffle(rng, collect(eachindex(cases)))
    results = [(Inf, Inf) for _ in cases]
    GC.@preserve slab for pass in (order, reverse(order)), i in pass
        _, f, args, restore = cases[i]
        lo, mid = measure(f, args, restore, seconds)
        results[i] = (min(results[i][1], lo), min(results[i][2], mid))
    end
    image = Base.pkgorigins[Base.PkgId(IB)].cachepath
    open(out, "w") do io
        println(io, "# tree=", dirname(@__DIR__))
        println(io, "# image=", image)
        println(io, "# julia=", VERSION, " cpu=", Sys.CPU_NAME, " threads=", Threads.nthreads())
        println(io, "# image_threads=", get(ENV, "JULIA_IMAGE_THREADS", "default"))
        println(io, "# seconds=", seconds, " seed=", seed)
        println(io, "kernel,eltype,flags,order,ns_min,ns_median")
        for ((t, _, _, _), (lo, mid)) in zip(cases, results)
            println(io, join((t.kernel, t.eltype, t.flags, t.order, round(lo; digits=3),
                              round(mid; digits=3)), ','))
        end
    end
    return nothing
end

function placement_main(args)
    isempty(args) && error("usage: placement.jl time|pad|compare|null ...")
    command, rest = args[1], args[2:end]
    option(name, default) =
        (v = filter(startswith("--$name="), rest); isempty(v) ? default : split(only(v), '=')[2])
    if command == "time"
        time_cases(rest[1], parse(Float64, option("seconds", "0.003")),
                   parse(Int, option("seed", "1")))
    elseif command == "pad"
        pad_tree(rest[1], parse(Int, rest[2]))
    elseif command == "compare"
        base, new = parse_builds(rest[1]), parse_builds(rest[2])
        report(judge(tree_times(base), tree_times(new), limits_for(base, new))) || exit(1)
    elseif command == "null"
        builds = map(only ∘ parse_builds, rest)
        foreach(k -> null_splits(builds, k), 1:(length(builds) ÷ 2))
    else
        error("unknown command $command")
    end
    return nothing
end

if abspath(PROGRAM_FILE) == @__FILE__()
    if get(ARGS, 1, "") == "time"
        using InnerBLAS, StableRNGs, Random
    end
    placement_main(ARGS)
end
