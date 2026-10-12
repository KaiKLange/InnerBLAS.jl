# Timing of one case (implementation plan, sections 1.3 and 1.9). A single
# caller is timed with Chairmarks under one of three evaluation policies:
#
# - "any": the kernel does not read its output, so any number of evaluations
#   per sample is valid, and Chairmarks chooses it;
# - "restore": one evaluation per sample, and the setup restores the output
#   from an unchanged source when the case uses one output copy;
# - "batch": one evaluation per sample, and the setup restores `b` independent
#   copies of the output; the timed expression calls the kernel once on each
#   copy, and the time per call is the sample time divided by `b`.
#
# Concurrent callers are timed in rounds: in each round every caller restores
# its operands, all callers pass a barrier, each times a batch of calls on its
# own operands, and all pass a barrier again before the next restoration.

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
                            "ring_copies" => 0, "cache" => "warm",
                            "allocated" => t.allocated)
end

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
    nb = protocol_batch(c, ops)
    if nb == 1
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
    copies = [with_output_copy(c, ops) for _ in 1:nb]
    setup = let c = c, copies = copies
        () -> (foreach(o -> restore!(c, o), copies); copies)
    end
    f = let b = b, c = c
        cs -> (for o in cs
                   Base.donotdelete(call!(b, c, o))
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
    return Timing(minimum(times), median(times), length(times), policy, evals, batch,
                  allocated)
end
