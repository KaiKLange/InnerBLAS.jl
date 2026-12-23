# Machine calibration (bench/README.md, section 1.2): the FMA peak and the
# number of independent chains that reach it, the same for the split complex
# multiply-add, the vector loads per FMA slot from L1, the bandwidth per cache
# level for the access patterns of the kernels (`STREAM_KINDS`) with one
# caller and with several, the load latency per level, and the time of an empty call, which
# sets the latency threshold `t_min`. The result
# is a dictionary that a record stores and `Machine` (bench/model.jl) reads.
# Rates use decimal units: GB/s is 1e9 bytes and GF/s 1e9 flops per second;
# sizes are bytes, written in KiB and MiB in prose.

using InnerBLAS
using LinearAlgebra
using Random: Xoshiro
using SIMD

"""
    fma_chains(Val(K), a, b, iters) -> Float64

Run `K` independent chains `acc = fma(a, b, acc)` on vectors `a` and `b` for
`iters` steps and return a sum of the results, so that the loop is not
removed. The accumulator is the addend, as in the kernels: on some cores a
chain through the multiplicand has a longer latency and a lower throughput.
With small `a b` the values grow slowly and stay normal.
"""
@generated function fma_chains(::Val{K}, a::V, b::V, iters::Int) where {K,V<:Vec}
    accs = [Symbol(:acc, i) for i in 1:K]
    init = [:($(accs[i]) = b * convert(eltype(V), $i)) for i in 1:K]
    body = [:($(accs[i]) = fma(a, b, $(accs[i]))) for i in 1:K]
    total = foldl((x, y) -> :($x + $y), accs)
    return quote
        $(init...)
        for _ in 1:iters
            $(body...)
        end
        return Float64(sum($total))
    end
end

# Seconds per call of `f()`: the minimum over `reps` repetitions.
best_seconds(f, reps::Integer) = minimum(@elapsed(f()) for _ in 1:reps)

"""
    fma_rate(T, W, K; vector_fmas = 2^22) -> Float64

The rate in flops per second of `K` independent chains of `Vec{W,T}` FMAs,
each FMA counted as `2W` flops.
"""
function fma_rate(::Type{T}, W::Integer, K::Integer; vector_fmas::Integer=2^22) where {T}
    a = Vec{W,T}(T(1 - 2.0^-10))
    b = Vec{W,T}(T(1e-3))
    iters = max(1, vector_fmas ÷ K)
    fma_chains(Val(K), a, b, 1)
    t = best_seconds(() -> fma_chains(Val(K), a, b, iters), 5)
    return 2W * K * iters / t
end

"""
    fma_calibration(T; widths, chains, callers) -> Dict

The FMA sweep for the real type `T`. The rate of 16 chains for every vector
width in `widths` selects the width; widths beyond the hardware's are split by
LLVM into the vectors it has, so the native width shows as the fastest or as
one no slower than a wider one. At that width, the rate of every chain count
in `chains` gives the peak and the smallest chain count that reaches 95% of
it. Also: the latency of one dependent FMA of the narrowest width in
nanoseconds, and the peak per caller with each count in `callers` running the
best width and chain count at once.
"""
function fma_calibration(::Type{T}; widths, chains=1:32, callers=[1],
                         vector_fmas::Integer=2^22) where {T}
    by_width = [(W, fma_rate(T, W, 16; vector_fmas)) for W in widths]
    best_rate = maximum(last, by_width)
    # The narrowest width within 5% of the best: wider vectors only add work
    # per instruction when the hardware splits them.
    Wb = first(first(filter(p -> p[2] >= 0.95 * best_rate, by_width)))
    sweep = [Float64[W, 16, r / 1e9] for (W, r) in by_width]
    rates = Dict{Int,Float64}()
    for K in chains
        rates[K] = fma_rate(T, Wb, K; vector_fmas)
        push!(sweep, [Wb, K, rates[K] / 1e9])
    end
    Kb, peak = argmax(last, collect(rates)) |> p -> (p[1], p[2])
    needed = minimum(K for (K, r) in rates if r >= 0.95 * peak)
    Wmin = minimum(widths)
    iters = max(1, vector_fmas)
    a = Vec{Wmin,T}(T(1 - 2.0^-10))
    b = Vec{Wmin,T}(T(1e-3))
    fma_chains(Val(1), a, b, 1)
    latency = best_seconds(() -> fma_chains(Val(1), a, b, iters), 3) / iters
    per_caller = Dict{String,Any}()
    for c in callers
        per_caller[string(c)] = concurrent_fma_rate(T, Wb, Kb, c; vector_fmas) / 1e9
    end
    return Dict{String,Any}("sweep" => sweep, "peak_gflops" => peak / 1e9,
                            "best_width" => Wb, "best_chains" => Kb,
                            "chains_needed" => needed, "latency_ns" => 1e9 * latency,
                            "peak_gflops_per_caller" => per_caller)
end

# The FMA rate per caller with `c` callers running at once: the minimum over
# the callers of their rate.
function concurrent_fma_rate(::Type{T}, W, K, c; vector_fmas) where {T}
    c == 1 && return fma_rate(T, W, K; vector_fmas)
    rates = zeros(c)
    bar = SpinBarrier(c)
    failure, failure_lock = Ref{Any}(nothing), ReentrantLock()
    Threads.@threads :static for w in 1:c
        try
            a = Vec{W,T}(T(1 - 2.0^-10))
            b = Vec{W,T}(T(1e-3))
            iters = max(1, vector_fmas ÷ K)
            fma_chains(Val(K), a, b, 1)
            best = Inf
            for _ in 1:5
                wait_barrier(bar)
                best = min(best, @elapsed(fma_chains(Val(K), a, b, iters)))
            end
            rates[w] = 2W * K * iters / best
        catch err
            fail_barrier!(bar, failure, failure_lock, err)
        end
    end
    failure[] === nothing || throw(failure[])
    return minimum(rates)
end

"""
    split_chains(Val(K), a, b, iters) -> Float64

Run `K` independent chains of the split complex multiply-add `split_fma`, the
sequence of the complex kernels, on vectors of real and imaginary parts for
`iters` steps, and return a sum of the results. Each step of a chain is four
vector FMAs, two dependent ones per part.
"""
@generated function split_chains(::Val{K}, a::V, b::V, iters::Int) where {K,V<:Vec}
    re = [Symbol(:re, i) for i in 1:K]
    im = [Symbol(:im, i) for i in 1:K]
    init = [:($(re[i]) = b * convert(eltype(V), $i); $(im[i]) = a * convert(eltype(V), $i))
            for i in 1:K]
    body = [:(($(re[i]), $(im[i])) = InnerBLAS.split_fma(Val(false), $(re[i]), $(im[i]),
                                                            a, b, b, a)) for i in 1:K]
    total = foldl((x, y) -> :($x + $y), [re; im])
    return quote
        $(init...)
        for _ in 1:iters
            $(body...)
        end
        return Float64(sum($total))
    end
end

"""
    split_calibration(T, W; chains, vector_fmas) -> Dict

The rate of the split complex multiply-add for `K` chains of `Vec{W,T}`, each
step counted as `8W` flops, for every `K` in `chains`; the peak and the
smallest chain count that reaches 95% of it.
"""
function split_calibration(::Type{T}, W::Integer; chains=1:16,
                           vector_fmas::Integer=2^22) where {T}
    a = Vec{W,T}(T(1e-3))
    b = Vec{W,T}(T(2e-3))
    rates = Dict{Int,Float64}()
    for K in chains
        iters = max(1, vector_fmas ÷ (4K))
        split_chains(Val(K), a, b, 1)
        t = best_seconds(() -> split_chains(Val(K), a, b, iters), 5)
        rates[K] = 8W * K * iters / t
    end
    peak = maximum(values(rates))
    return Dict{String,Any}("width" => W, "peak_gflops" => peak / 1e9,
                            "chains_needed" =>
                                minimum(K for (K, r) in rates if r >= 0.95peak),
                            "sweep" => [[K, rates[K] / 1e9]
                                        for K in sort!(collect(keys(rates)))])
end

"""
    load_sum(Vec{W,T}, x, reps) -> Float64

Sum a buffer held in L1 with eight independent vector accumulators, `reps`
times. The measured rate includes floating-point addition and loop overhead.
This is the floating-point comparison for the integer load calibration;
`calibrate` does not use it.
"""
function load_sum(::Type{Vec{W,T}}, x::Vector{T}, reps::Int) where {W,T}
    z = zero(Vec{W,T})
    s1 = s2 = s3 = s4 = s5 = s6 = s7 = s8 = z
    n = length(x)
    GC.@preserve x for _ in 1:reps
        i = 1
        while i + 8W - 1 <= n
            p = pointer(x, i)
            s1 += vload(Vec{W,T}, p)
            s2 += vload(Vec{W,T}, p + W * sizeof(T))
            s3 += vload(Vec{W,T}, p + 2W * sizeof(T))
            s4 += vload(Vec{W,T}, p + 3W * sizeof(T))
            s5 += vload(Vec{W,T}, p + 4W * sizeof(T))
            s6 += vload(Vec{W,T}, p + 5W * sizeof(T))
            s7 += vload(Vec{W,T}, p + 6W * sizeof(T))
            s8 += vload(Vec{W,T}, p + 7W * sizeof(T))
            i += 8W
        end
    end
    return Float64(sum(((s1 + s2) + (s3 + s4)) + ((s5 + s6) + (s7 + s8))))
end

# Unsigned accumulation preserves every loaded bit without floating-point latency.
# The calibration caller supplies complete groups; there is no partial tail.
@generated function integer_load_sum(::Type{Vec{W,T}}, x::Vector{T}, reps::Int,
                                    ::Val{K}) where {W,T,K}
    U = T === Float32 ? UInt32 : UInt64
    V = Vec{W,U}
    sums = [Symbol(:s, j) for j in 1:K]
    init = [:($(sums[j]) = zero($V)) for j in 1:K]
    body = [:($(sums[j]) += vload($V, p + $((j - 1) * W * sizeof(T))))
            for j in 1:K]
    result = reduce((a, b) -> :($a + $b), sums)
    return quote
        $(init...)
        GC.@preserve x for _ in 1:reps
            i = 1
            while i + $K * $W - 1 <= length(x)
                p = Ptr{$U}(pointer(x, i))
                $(body...)
                i += $K * $W
            end
        end
        return sum($result)
    end
end

"""
    load_calibration(T, W, fma_peak_gflops; chains=(4, 8, 16)) -> Dict

Measure source-vector loads of `Vec{W,T}` from an 8 KiB buffer using independent
unsigned sums of the loaded bits. Sweep `chains` and record the fastest observed
rate and its ratio to the measured vector FMA rate. Each count must divide the
buffer into complete vector groups. `T` is Float32 or Float64.

Integer addition, register pressure and loop overhead can limit the rate; a
source vector can require multiple hardware loads. `peak_verified = false`
identifies an achieved rate. Substituting this ratio for `N_ld / P` does not
establish an upper bound on a kernel's attainable fraction of FMA throughput.
"""
function load_calibration(::Type{T}, W::Integer, fma_peak_gflops::Real;
                          chains=(4, 8, 16)) where {T}
    T in (Float32, Float64) || throw(ArgumentError("load calibration requires Float32 or Float64"))
    isfinite(fma_peak_gflops) && fma_peak_gflops > 0 ||
        throw(ArgumentError("FMA rate must be finite and positive"))
    counts = unique(collect(chains))
    n = 8192 ÷ sizeof(T)
    0 < W <= n && ispow2(W) || throw(ArgumentError("load width must be a power of two within the buffer"))
    !isempty(counts) && all(K -> K isa Integer && 0 < K <= n ÷ W && n % (K * W) == 0, counts) ||
        throw(ArgumentError("load chain counts must form complete groups in the buffer"))
    x = rand(T, n)
    loads_per_rep = n ÷ W
    reps = max(1, 2^22 ÷ loads_per_rep)
    sweep = Dict{String,Any}[]
    for K in counts
        count = Val(Int(K))
        integer_load_sum(Vec{W,T}, x, 1, count)
        seconds = best_seconds(() -> integer_load_sum(Vec{W,T}, x, reps, count), 5)
        push!(sweep, Dict("chains" => Int(K), "seconds" => seconds,
                         "vector_loads_per_second" => loads_per_rep * reps / seconds))
    end
    selected = sweep[argmax([row["vector_loads_per_second"] for row in sweep])]
    rate = selected["vector_loads_per_second"]
    fma_rate = 1e9 * fma_peak_gflops / (2W)
    return Dict{String,Any}("width" => W, "vector_loads_per_second" => rate,
                            "loads_per_fma" => rate / fma_rate,
                            "method" => "integer_sum_chain_sweep",
                            "rate_scope" => "achieved_source_vector_loads",
                            "peak_verified" => false, "sweep" => sweep,
                            "buffer_bytes" => sizeof(x), "chains" => selected["chains"])
end

"""
    chase_ring(bytes, line; rng) -> Vector{Int}

A pointer-chasing ring over a working set of `bytes` bytes: one node per cache
line of `line` bytes, each holding the index of the next node, in the order
of a random single cycle (Sattolo's algorithm), so that the prefetchers
cannot predict the next address and every node is visited before the ring
repeats.
"""
function chase_ring(bytes::Integer, line::Integer; rng=Xoshiro(3))
    stride = max(1, line ÷ 8)
    nodes = max(2, bytes ÷ line)
    order = collect(1:nodes)
    for i in nodes:-1:2
        j = rand(rng, 1:(i - 1))
        order[i], order[j] = order[j], order[i]
    end
    next = zeros(Int, nodes * stride)
    for k in 1:nodes
        next[(k - 1) * stride + 1] = (order[k] - 1) * stride + 1
    end
    return next
end

# Follow the ring for `steps` steps and return the last index.
function chase(next::Vector{Int}, steps::Int)
    i = 1
    @inbounds for _ in 1:steps
        i = next[i]
    end
    return i
end

"""
    latency_sweep(sizes, line; min_seconds) -> Vector

The load latency in nanoseconds for each working-set size in `sizes`, by a
pointer chase: pairs `[bytes, ns]`.
"""
function latency_sweep(sizes, line::Integer; min_seconds::Real=2e-2)
    points = Vector{Float64}[]
    sink = 0
    for bytes in sizes
        next = chase_ring(bytes, line)
        # Steps per timed block: at least twice around the ring, and at least
        # 2^14 loads, so that the clock read after each block is a negligible
        # part of the block's time on the smallest rings.
        steps = max(2 * length(next) ÷ max(1, line ÷ 8), 1 << 14)
        sink += chase(next, steps)
        best = Inf
        for _ in 1:3
            n = 0
            t0 = time_ns()
            while (time_ns() - t0) / 1e9 < min_seconds
                # The result is used, so that the chase is not removed.
                sink += chase(next, steps)
                n += steps
            end
            best = min(best, (time_ns() - t0) / n)
        end
        push!(points, [bytes, best])
    end
    sink == -1 && println(sink)
    return points
end

# Streaming kernels of the bandwidth sweep, over the first `n` elements of
# their buffers, `n` a multiple of 32. Each touches its working set once per
# pass with 64-byte vectors, four per iteration, as the kernels' defaults do;
# the byte counts are the bytes read and written. The kinds are the access
# patterns of the kernels (`counts` in bench/kernels.jl):
#
# - `"sum"` reads one array. It adds the loaded bits as integers, whose
#   additions take a cycle or two, so that the loads limit it: a sum of
#   floating-point numbers can instead be limited by addition latency.
# - `"copy"` reads one array and writes another, which the processor first
#   reads into its cache (write-allocate).
# - `"update"` reads two arrays and writes one of them in place,
#   `a = a + b/2`: the pattern of `axpy!` and `axpby!`, whose written lines
#   are already in the cache, so this pattern has different traffic from a
#   copy or triad into a separate output.
# - `"scale"` reads one array and writes it in place, `a = -a`: the pattern
#   of `scal!`, `rot!` and `swap!`, which read and write equal amounts.
#   Negation preserves magnitude across repeated passes, avoiding gradual
#   decay into subnormal values when the same buffer serves many sizes.
# - `"fill"` writes one array without reading it.
#
# The copy and fill loops use ordinary stores. The default `copy!` and `fill!`
# of InnerBLAS use non-temporal stores when their arrays hold at least
# `DEFAULT_STREAMING_BYTES`, which skip the write-allocate read, so in memory
# they can exceed these bandwidths and report a roofline fraction above one.
function stream_sum(a::Vector{Float64}, n::Int)
    V = Vec{8,UInt64}
    s1 = s2 = s3 = s4 = zero(V)
    GC.@preserve a begin
        p = Ptr{UInt64}(pointer(a))
        i = 0
        while i + 32 <= n
            s1 += vload(V, p + 8i)
            s2 += vload(V, p + 8(i + 8))
            s3 += vload(V, p + 8(i + 16))
            s4 += vload(V, p + 8(i + 24))
            i += 32
        end
    end
    return reduce(+, Tuple((s1 + s2) + (s3 + s4)))
end
function stream_copy(dst::Vector{Float64}, src::Vector{Float64}, n::Int)
    V = Vec{8,Float64}
    GC.@preserve dst src begin
        pd = pointer(dst)
        ps = pointer(src)
        i = 0
        while i + 32 <= n
            v1 = vload(V, ps + 8i)
            v2 = vload(V, ps + 8(i + 8))
            v3 = vload(V, ps + 8(i + 16))
            v4 = vload(V, ps + 8(i + 24))
            vstore(v1, pd + 8i)
            vstore(v2, pd + 8(i + 8))
            vstore(v3, pd + 8(i + 16))
            vstore(v4, pd + 8(i + 24))
            i += 32
        end
    end
    return nothing
end
function stream_update(a::Vector{Float64}, b::Vector{Float64}, n::Int)
    V = Vec{8,Float64}
    h = V(0.5)
    GC.@preserve a b begin
        pa = pointer(a)
        pb = pointer(b)
        i = 0
        while i + 32 <= n
            for k in 0:8:24
                vstore(fma(h, vload(V, pb + 8(i + k)), vload(V, pa + 8(i + k))),
                       pa + 8(i + k))
            end
            i += 32
        end
    end
    return nothing
end
function stream_scale(a::Vector{Float64}, n::Int)
    V = Vec{8,Float64}
    h = V(-1.0)
    GC.@preserve a begin
        pa = pointer(a)
        i = 0
        while i + 32 <= n
            for k in 0:8:24
                vstore(h * vload(V, pa + 8(i + k)), pa + 8(i + k))
            end
            i += 32
        end
    end
    return nothing
end
function stream_fill(a::Vector{Float64}, n::Int)
    v = Vec{8,Float64}(0.25)
    GC.@preserve a begin
        pa = pointer(a)
        i = 0
        while i + 32 <= n
            for k in 0:8:24
                vstore(v, pa + 8(i + k))
            end
            i += 32
        end
    end
    return nothing
end

"""
    STREAM_KINDS

The kinds of the bandwidth sweep: `"sum"`, `"copy"`, `"update"`, `"scale"`
and `"fill"`.
"""
const STREAM_KINDS = ("sum", "copy", "update", "scale", "fill")

"""
    CalibrationBuffers(callers, max_bytes)

The storage of the bandwidth sweeps: one array of `max_bytes` bytes for each
of `callers` callers, allocated and filled by the caller's thread, so that
its pages are mapped near that thread. A run passes the same buffers to its
calibrations before and after its cases, so that both measure the same
physical pages: on a Xeon W-2145 a new allocation changed the L2 bandwidth by
up to 10%, because the physical pages of a buffer decide how it fills the
sets of the cache.
"""
struct CalibrationBuffers
    storage::Vector{Vector{Float64}}
    max_bytes::Int
end
function CalibrationBuffers(callers::Integer, max_bytes::Integer)
    storage = Vector{Vector{Float64}}(undef, callers)
    Threads.@threads :static for w in 1:callers
        storage[w] = rand(max(96, max_bytes ÷ 8))
    end
    return CalibrationBuffers(storage, max_bytes)
end

"""
    stream_buffers(kind, storage) -> NamedTuple

The arrays of the kernel `kind` in `storage`: one for `"sum"`, `"scale"` and
`"fill"`, and two halves for `"copy"` and `"update"`. The arrays share the memory of
`storage`, which must stay alive while they are used.
"""
function stream_buffers(kind::String, storage::Vector{Float64})
    arrays = kind in ("sum", "scale", "fill") ? 1 : 2
    n = length(storage) ÷ arrays
    part(k) = unsafe_wrap(Array, pointer(storage, (k - 1) * n + 1), n)
    return (; a=part(1), b=arrays == 2 ? part(2) : Float64[])
end

"""
    stream_pass(kind, buffers, bytes) -> (run, bytes_moved)

A closure that makes passes of the kernel `kind` over a working set of about
`bytes` bytes in `buffers`, and the bytes it reads and writes per call. The
number of elements per array is a multiple of 32. A call makes as many passes
as cover at least 64 KiB, so that the time of the call itself is a small part
even for working sets in L1. The sum is kept, so that the compiler does not
remove the loads.
"""
function stream_pass(kind::String, buf, bytes::Integer)
    arrays = kind in ("sum", "scale", "fill") ? 1 : 2
    n = max(32, 32 * (bytes ÷ (8 * arrays * 32)))
    moved = (kind == "update" ? 3 : kind == "scale" ? 2 : arrays) * 8n
    p = max(1, cld(65536, moved))
    # The closures capture values that are assigned once, which the compiler
    # keeps in registers rather than in boxes.
    run = if kind == "sum"
        let a = buf.a, n = n, p = p, sink = Ref(zero(UInt64))
            () -> (for _ in 1:p; sink[] ⊻= stream_sum(a, n); end)
        end
    elseif kind == "copy"
        let a = buf.a, b = buf.b, n = n, p = p
            () -> (for _ in 1:p; stream_copy(b, a, n); end)
        end
    elseif kind == "update"
        let a = buf.a, b = buf.b, n = n, p = p
            () -> (for _ in 1:p; stream_update(a, b, n); end)
        end
    elseif kind == "scale"
        let a = buf.a, n = n, p = p
            () -> (for _ in 1:p; stream_scale(a, n); end)
        end
    elseif kind == "fill"
        let a = buf.a, n = n, p = p
            () -> (for _ in 1:p; stream_fill(a, n); end)
        end
    else
        throw(ArgumentError("unknown bandwidth kind $kind"))
    end
    return (run, moved * p)
end

# Seconds per pass: the minimum over batches of passes, each batch long enough
# (about 20 µs) that reading the clock is negligible, until at least
# `min_seconds` and five batches have elapsed.
function seconds_per_pass(run; min_seconds::Real=2e-2)
    run()
    t0 = time_ns()
    run()
    single = max((time_ns() - t0) / 1e9, 1e-9)
    reps = max(1, ceil(Int, 2e-5 / single))
    best = Inf
    batches = 0
    start = time_ns()
    while batches < 5 || (time_ns() - start) / 1e9 < min_seconds
        t0 = time_ns()
        for _ in 1:reps
            run()
        end
        best = min(best, (time_ns() - t0) / 1e9 / reps)
        batches += 1
    end
    return best
end

"""
    bandwidth_sweep(sizes, callers; min_seconds, buffers) -> Dict

The bandwidth per caller in GB/s of each kind of `STREAM_KINDS` for each
working-set size in bytes, with `callers` callers at
once, each on its own buffers from `buffers`. Each entry is a pair
`[bytes, GB/s]`. Every caller finishes a size before any caller warms the
next size.
"""
function bandwidth_sweep(sizes, callers::Integer; min_seconds::Real=2e-2,
                         buffers::CalibrationBuffers=CalibrationBuffers(callers,
                                                                        maximum(sizes)))
    (length(buffers.storage) >= callers && buffers.max_bytes >= maximum(sizes)) ||
        throw(ArgumentError(
            "the calibration buffers are too small for $callers callers and " *
            "$(maximum(sizes)) bytes"))
    result = Dict{String,Any}()
    for kind in STREAM_KINDS
        rates = zeros(length(sizes), callers)
        bar = SpinBarrier(callers)
        failure, failure_lock = Ref{Any}(nothing), ReentrantLock()
        Threads.@threads :static for w in 1:callers
            try
                storage = buffers.storage[w]
                GC.@preserve storage begin
                    buf = stream_buffers(kind, storage)
                    for (i, bytes) in enumerate(sizes)
                        run, moved = stream_pass(kind, buf, bytes)
                        run()
                        wait_barrier(bar)
                        rates[i, w] = moved / seconds_per_pass(run; min_seconds)
                        wait_barrier(bar)
                    end
                end
            catch err
                fail_barrier!(bar, failure, failure_lock, err)
            end
        end
        failure[] === nothing || throw(failure[])
        result[kind] = [[bytes, minimum(rates[i, :]) / 1e9]
                        for (i, bytes) in enumerate(sizes)]
    end
    return result
end

"""
    level_values(points, levels, callers) -> Dict

The value of each cache level and of memory from a sweep of `[bytes, value]`
pairs with `callers` callers: for a cache level, the median over the working
sets that exceed the previous level's share and fit in half of its own share,
where a shared level is divided among the callers; for memory, the median
over the working sets of at least four times the last level. A level without
a working set in that range uses the nearest sample within the level, still
above the previous level. A level without such a sample is unmeasured (`NaN`).
"""
function level_values(points, levels, callers::Integer)
    result = Dict{String,Any}()
    isempty(levels) && return Dict{String,Any}("memory" => NaN)
    lower = 0.0
    for level in levels
        share = level["bytes"] / min(callers, level["shared_by"])
        inside = [p[2] for p in points if lower < p[1] <= share / 2]
        if isempty(inside)
            target = share / 4
            candidates = [p for p in points if lower < p[1] <= share]
            isempty(candidates) ||
                (inside = [argmin(p -> abs(log(p[1] / target)), candidates)[2]])
        end
        result[level["name"]] = isempty(inside) ? NaN : median(inside)
        lower = share
    end
    last_share = levels[end]["bytes"]
    outside = [p[2] for p in points if p[1] >= 4 * last_share]
    result["memory"] = isempty(outside) ? NaN : median(outside)
    return result
end

"""
    level_bandwidth(sweep, levels, callers) -> Dict

The bandwidth of each level and kind from a bandwidth sweep, as
`level => kind => GB/s`, by `level_values`.
"""
function level_bandwidth(sweep::AbstractDict, levels, callers::Integer)
    by_kind = Dict(k => level_values(sweep[k], levels, callers) for k in STREAM_KINDS)
    names = [[l["name"] for l in levels]; "memory"]
    return Dict{String,Any}(n => Dict{String,Any}(k => by_kind[k][n] for k in keys(by_kind))
                            for n in names)
end

"""
    empty_call_seconds() -> Float64

The time of `LinearAlgebra.BLAS.dot` on empty Float64 vectors, the call
overhead of a library call through the BLAS wrappers: the minimum over many
calls.
"""
function empty_call_seconds()
    x = Float64[]
    BLAS.dot(x, x)
    best = Inf
    for _ in 1:1000
        t0 = time_ns()
        for _ in 1:100
            BLAS.dot(x, x)
        end
        best = min(best, (time_ns() - t0) / 1e9 / 100)
    end
    return best
end

"""
    clock_tick_seconds() -> Float64

The resolution of `time_ns`, the timer of Chairmarks and of the rounds, from
the steps between 100 000 consecutive readings (`clock_resolution`): the
counter period on a timer coarser than one reading (41.67 ns on Apple M1,
40 ns with the 25 MHz generic timer of Neoverse N1 machines), and 1 ns on
x86 with an invariant TSC, where one reading takes about 20 ns.
"""
function clock_tick_seconds()
    steps = Vector{UInt64}(undef, 100_000)
    t0 = time_ns()
    for i in eachindex(steps)
        t1 = time_ns()
        steps[i] = t1 - t0
        t0 = t1
    end
    return clock_resolution(steps) / 1e9
end

"""
    clock_resolution(steps) -> Float64

The resolution in nanoseconds of a timer from the steps between consecutive
readings. Equal readings (a zero step) mean that the counter is coarser than
one reading: the resolution is the smallest positive step. Otherwise every
step holds at least one reading, and the resolution is the smallest difference
between two distinct steps, or the step itself when all are equal. The
smallest step alone would give the time of one reading on a fine timer.
"""
function clock_resolution(steps::AbstractVector{<:Integer})
    positive = sort!(unique(filter(>(0), steps)))
    isempty(positive) && return NaN
    (any(iszero, steps) || length(positive) == 1) && return Float64(first(positive))
    return Float64(minimum(diff(positive)))
end

"""
    calibration_sizes(; quick = false, levels = cache_levels()) -> (sizes, max_bytes)

The working-set sizes of the sweeps, from 4 KiB to `max_bytes`, eight times
the last cache level and at least 256 MiB (32 MiB with `quick`), in steps of
`√2` (2 with `quick`): the sizes `4096 · 2^(k/2)` up to `max_bytes`. The
exponents are counted in integers, so that a `max_bytes` that is one of the
sizes is the last one; a logarithm in floating point can fall just below an
integer and drop it.
"""
function calibration_sizes(; quick::Bool=false, levels=cache_levels())
    last = isempty(levels) ? 32 * 2^20 : levels[end]["bytes"]
    max_bytes = quick ? max(8 * last, 32 * 2^20) : max(8 * last, 256 * 2^20)
    per_octave = quick ? 1 : 2
    k = 0
    while round(Int, 4096 * 2.0^((k + 1) / per_octave)) <= max_bytes
        k += 1
    end
    sizes = unique(round.(Int, 4096 .* 2.0 .^ ((0:k) ./ per_octave)))
    return (sizes, max_bytes)
end

"""
    calibration_buffers(; callers, quick = false) -> CalibrationBuffers

Buffers for the bandwidth sweeps of `calibrate` with up to `callers` callers.
"""
calibration_buffers(; callers::Integer, quick::Bool=false) =
    CalibrationBuffers(callers, calibration_sizes(; quick)[2])

"""
    calibrate(; callers = [1], quick = false, buffers) -> Dict

A calibration for the given caller counts. With `quick`, the sweeps are
reduced to a few points, for smoke runs; such a calibration does not support
a performance claim. The latency threshold is `t_min = max(50 ns, 5 t_empty)`
(bench/README.md, section 1.4). The bandwidth sweeps use `buffers`; a run
passes the same buffers to the calibrations before and after its cases. Each size is
timed for at least 20 ms: with 2 ms, two sweeps in a row on an idle machine
differed by up to 16% in the L2 bandwidth.
"""
function calibrate(; callers=[1], quick::Bool=false,
                   buffers::CalibrationBuffers=
                       calibration_buffers(; callers=maximum(callers), quick))
    load_before = load_snapshot()
    discovery = Sys.isapple() ? apple_cache_metadata() :
                Sys.islinux() ? linux_cache_metadata() :
                Dict{String,Any}("levels" => cache_levels(), "source" => "OS cache hierarchy")
    levels = discovery["levels"]
    maxc = maximum(callers)
    maxc <= Threads.nthreads() ||
        error("calibrating $maxc callers needs at least $maxc Julia threads")
    # The quick sweep keeps the chain counts that cores typically need, powers
    # of two up to 32 and 12 and 24 between them, so that it finds the peak.
    chains = quick ? [1, 2, 4, 8, 12, 16, 24, 32] : (1:32)
    vector_fmas = quick ? 2^18 : 2^22
    fma = Dict{String,Any}(
        "Float64" => fma_calibration(Float64; widths=(2, 4, 8), chains, callers,
                                     vector_fmas),
        "Float32" => fma_calibration(Float32; widths=(4, 8, 16), chains, callers,
                                     vector_fmas))
    split_complex = Dict{String,Any}()
    loads = Dict{String,Any}()
    for (name, T) in (("Float64", Float64), ("Float32", Float32))
        W = fma[name]["best_width"]
        split_complex[name] = split_calibration(T, W; chains=quick ? (1:2:9) : (1:16),
                                                vector_fmas)
        loads[name] = load_calibration(T, W, fma[name]["peak_gflops"])
    end
    sizes, _ = calibration_sizes(; quick, levels)
    min_seconds = quick ? 5e-4 : 2e-2
    bandwidth = Dict{String,Any}()
    per_level = Dict{String,Any}()
    for c in callers
        sweep = bandwidth_sweep(sizes, c; min_seconds, buffers)
        bandwidth[string(c)] = sweep
        per_level[string(c)] = level_bandwidth(sweep, levels, c)
    end
    line = get(discovery, "cache_line", cache_line_bytes())
    latency = latency_sweep(sizes, line; min_seconds)
    t_empty = empty_call_seconds()
    tick = clock_tick_seconds()
    load_after = load_snapshot()
    return Dict{String,Any}("load_before" => load_before, "load_after" => load_after,
                            "fma" => fma, "split_complex" => split_complex,
                            "loads" => loads, "latency" => latency,
                            "level_latency_ns" => level_values(latency, levels, 1),
                            "bandwidth" => bandwidth,
                            "level_bandwidth" => per_level, "levels" => levels,
                            "cache_line" => line, "cache_discovery" => discovery,
                            "calibration_version" => 2,
                            "calibration_complete" => !isempty(levels),
                            "empty_call_seconds" => t_empty,
                            "clock_tick_seconds" => tick,
                            "t_min" => max(50e-9, 5 * t_empty), "quick" => quick,
                            "threads" => Threads.nthreads(), "power_mode" => power_mode(),
                            "machine_settings" => machine_settings(),
                            "core_class" => Sys.isapple() ? "perflevel0, not pinned" :
                                            "not pinned")
end

"""
    calibration_drift(before, after) -> Float64

The largest relative difference between two calibrations in the FMA peaks
and the bandwidths of the last cache level and memory, for every recorded
caller count and kind. These reveal a change of the machine, such as a
lower clock or another process competing for the shared cache or memory.
A non-finite or missing value gives infinite drift, with one exception: a
bandwidth of the last cache level that both calibrations report unmeasured
(`NaN`, see `level_values`) is not compared. The level is unmeasured for a
caller count at which the share of one caller holds no working set of the
sweep above the previous level, as with eight callers on 11 MiB of L3 beside
1 MiB of L2 per core. The memory bandwidth and the FMA peaks are required for
every caller count.
Cache levels before the last are excluded because their dependence on preceding
working sets can obscure stable throughput. On a machine whose last cache is
L2, that L2 is watched. All levels remain in the record for inspection.
"""
function calibration_drift(before::AbstractDict, after::AbstractDict)
    levels = get(before, "levels", [])
    (isempty(levels) || levels != get(after, "levels", [])) && return Inf
    version = get(before, "calibration_version", 1)
    version == get(after, "calibration_version", 1) || return Inf
    fa, fb = get(before, "fma", Dict()), get(after, "fma", Dict())
    ba, bb = get(before, "level_bandwidth", Dict()), get(after, "level_bandwidth", Dict())
    (isempty(fa) || isempty(ba) || keys(fa) != keys(fb) || keys(ba) != keys(bb)) && return Inf
    rel(a, b) = !isfinite(a) || !isfinite(b) ? Inf :
                a == b ? 0.0 : abs(a - b) / max(abs(a), abs(b))
    drift = 0.0
    for (T, a) in fa
        b = fb[T]
        drift = max(drift, rel(get(a, "peak_gflops", NaN), get(b, "peak_gflops", NaN)))
        pa = get(a, "peak_gflops_per_caller", Dict())
        pb = get(b, "peak_gflops_per_caller", Dict())
        keys(pa) == keys(pb) || return Inf
        version >= 2 && keys(pa) != keys(ba) && return Inf
        for (callers, v) in pa
            drift = max(drift, rel(v, pb[callers]))
        end
    end
    cache = get(levels[end], "name", nothing)
    cache === nothing && return Inf
    for (callers, a) in ba, level in (cache, "memory")
        left = get(a, level, Dict())
        right = get(bb[callers], level, Dict())
        (isempty(left) || keys(left) != keys(right)) && return Inf
        for (kind, v) in left
            w = right[kind]
            level != "memory" && isnan(v) && isnan(w) && continue
            drift = max(drift, rel(v, w))
        end
    end
    return drift
end
