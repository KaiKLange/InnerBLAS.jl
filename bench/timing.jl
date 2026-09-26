# Timing of one case (implementation plan, sections 1.3 and 1.9). A single
# caller is timed with Chairmarks under one of three evaluation policies:
#
# - "any": the kernel does not read its output, so any number of evaluations
#   per sample is valid, and Chairmarks chooses it;
# - "restore": one evaluation per sample, and the setup restores the output
#   from an unchanged source; used when one call takes 1 µs or more;
# - "batch": one evaluation per sample, and the setup restores `b` independent
#   copies of the output; the timed expression calls the kernel once on each
#   copy, and the time per call is the sample time divided by `b`.
#
# Concurrent callers are timed in rounds: in each round every caller restores
# its operands, all callers pass a barrier, and each times a batch of calls on
# its own operands.

using Chairmarks

"""
    Timing

The result of timing a case: the minimum and median time per call in seconds,
the number of samples, the policy, the evaluations per sample, the batch size,
and whether any timed sample allocated.
"""
struct Timing
    seconds_min::Float64
    seconds_median::Float64
    samples::Int
    policy::String
    evals::Int
    batch::Int
    allocated::Bool
end

function timing_fields(t::Timing)
    return Dict{String,Any}("seconds_min" => t.seconds_min,
                            "seconds_median" => t.seconds_median, "samples" => t.samples,
                            "policy" => t.policy, "evals" => t.evals, "batch" => t.batch,
                            "ring_copies" => 0, "cache" => "warm", "allocated" => t.allocated)
end

# The time of one call on restored operands: the median of a few calls.
function pilot_seconds(b::Backend, c::Case, ops)
    call!(b, c, restore!(c, ops))
    times = map(1:5) do _
        restore!(c, ops)
        t0 = time_ns()
        call!(b, c, ops)
        (time_ns() - t0) / 1e9
    end
    return median(times)
end

# The batch size for a call that takes `t` seconds: enough calls for about
# 2 µs per sample, at most 256, and at most 16 MB of output copies.
function batch_size(t::Real, output_bytes::Integer)
    b = clamp(ceil(Int, 2e-6 / max(t, 1e-9)), 2, 256)
    return max(1, min(b, 16 * 2^20 ÷ max(output_bytes, 1)))
end

output_bytes(ops) = hasproperty(ops, :y) ? sizeof(eltype(ops.y)) * length(ops.y) : 0

"""
    time_case(backend, case, ops; seconds, quick) -> Timing

Time one case with one caller. `seconds` is the time budget of Chairmarks; with
`quick`, each case gets one sample of one evaluation.
"""
function time_case(b::Backend, c::Case, ops; seconds::Real=0.1, quick::Bool=false)
    kw = quick ? (; evals=1, samples=1) : (; seconds)
    if !reads_output(c)
        f = let b = b, c = c, ops = ops
            () -> call!(b, c, ops)
        end
        bench = Chairmarks.benchmark(nothing, nothing, f, nothing; kw...)
        return summarize(bench, "any", 1)
    end
    t = pilot_seconds(b, c, ops)
    if t >= 1e-6
        setup = let c = c, ops = ops
            () -> restore!(c, ops)
        end
        f = let b = b, c = c
            o -> call!(b, c, o)
        end
        bench = Chairmarks.benchmark(nothing, setup, f, nothing; evals=1,
                                     (quick ? (; samples=1) : (; seconds))...)
        return summarize(bench, "restore", 1)
    end
    nb = batch_size(t, output_bytes(ops))
    copies = [with_output_copy(c, ops) for _ in 1:nb]
    setup = let c = c, copies = copies
        () -> (foreach(o -> restore!(c, o), copies); copies)
    end
    f = let b = b, c = c
        cs -> (for o in cs
                   call!(b, c, o)
               end)
    end
    bench = Chairmarks.benchmark(nothing, setup, f, nothing; evals=1,
                                 (quick ? (; samples=1) : (; seconds))...)
    return summarize(bench, "batch", nb)
end

function summarize(bench, policy::String, batch::Int)
    times = [s.time / batch for s in bench.samples]
    evals = Int(first(bench.samples).evals)
    allocated = any(s -> s.allocs > 0 || s.bytes > 0, bench.samples)
    return Timing(minimum(times), median(times), length(times), policy, evals, batch, allocated)
end

"""
    SpinBarrier(n)

A reusable barrier for `n` tasks on distinct threads, which spin while they
wait, so that a round starts on every thread within a short time. The spin
loop reaches a garbage-collector safepoint in every iteration; without one, a
waiting thread would block a collection that another thread has started, and
both would wait forever.
"""
mutable struct SpinBarrier
    const n::Int
    @atomic count::Int
    @atomic generation::Int
end
SpinBarrier(n::Integer) = SpinBarrier(n, 0, 0)

function wait_barrier(bar::SpinBarrier)
    gen = @atomic bar.generation
    if (@atomic bar.count += 1) == bar.n
        @atomic bar.count = 0
        @atomic bar.generation += 1
    else
        while (@atomic bar.generation) == gen
            ccall(:jl_cpu_pause, Cvoid, ())
            GC.safepoint()
        end
    end
    return nothing
end

"""
    time_rounds(backend, case, make_ops, callers; rounds, seconds_per_round)
        -> (; seconds_median, seconds_min, batch, results)

Time `case` with `callers` concurrent callers, one per Julia thread, each with
its own operands from `make_ops()`. Every round restores the operands, passes
a barrier and times a batch of calls on each caller. Returns the median and
minimum over rounds and callers of the time per call, and the result of one
more call by each caller on restored operands, made after the rounds and
outside the timed interval, for the accuracy check.
"""
function time_rounds(b::Backend, c::Case, make_ops, callers::Integer; rounds::Integer=30,
                     seconds_per_round::Real=2e-4)
    callers <= Threads.nthreads() ||
        error("$callers callers need at least $callers Julia threads; start Julia with -t $callers")
    probe = make_ops()
    t = pilot_seconds(b, c, probe)
    # Calls per round: about `seconds_per_round`, and for a kernel that reads
    # its output at most 16 MB of output copies.
    nb = clamp(ceil(Int, seconds_per_round / max(t, 1e-9)), 1, 4096)
    if reads_output(c)
        nb = max(1, min(nb, 16 * 2^20 ÷ max(output_bytes(probe), 1)))
    end
    times = zeros(rounds, callers)
    results = Vector{Any}(undef, callers)
    bar = SpinBarrier(callers)
    Threads.@threads :static for w in 1:callers
        ops = make_ops()
        copies = reads_output(c) ? [with_output_copy(c, ops) for _ in 1:nb] : [ops]
        run_round(b, c, copies, nb)  # warm-up and compilation
        for r in 1:rounds
            foreach(o -> restore!(c, o), copies)
            wait_barrier(bar)
            t0 = time_ns()
            run_round(b, c, copies, nb)
            times[r, w] = (time_ns() - t0) / 1e9 / nb
        end
        o = copies[1]
        results[w] = snapshot(call!(b, c, restore!(c, o)))
    end
    return (; seconds_median=median(times), seconds_min=minimum(times), batch=nb, results)
end

# A result that later calls cannot change: a copy of an output array.
snapshot(r::AbstractArray) = collect(r)
snapshot(r) = r

function run_round(b::Backend, c::Case, copies, nb::Integer)
    if length(copies) == 1
        o = copies[1]
        for _ in 1:nb
            call!(b, c, o)
        end
    else
        for o in copies
            call!(b, c, o)
        end
    end
    return nothing
end
