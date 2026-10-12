# The spin barrier that releases concurrent callers together.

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
    @atomic failed::Bool
end
function SpinBarrier(n::Integer)
    n >= 1 || throw(ArgumentError("a barrier needs at least one caller"))
    return SpinBarrier(n, 0, 0, false)
end

# Release waiting callers when another caller fails before reaching the barrier.
abort_barrier!(bar::SpinBarrier) = (@atomic bar.failed = true; nothing)

function wait_barrier(bar::SpinBarrier)
    (@atomic bar.failed) && error("another caller failed during the concurrent measurement")
    gen = @atomic bar.generation
    if (@atomic bar.count += 1) == bar.n
        @atomic bar.count = 0
        @atomic bar.generation += 1
    else
        while (@atomic bar.generation) == gen
            (@atomic bar.failed) &&
                error("another caller failed during the concurrent measurement")
            ccall(:jl_cpu_pause, Cvoid, ())
            GC.safepoint()
        end
    end
    return nothing
end

# Save the initiating failure before releasing peers, whose barrier errors must
# not replace it. The caller throws the saved error after all workers finish.
function fail_barrier!(bar::SpinBarrier, failure, failure_lock, err)
    lock(failure_lock) do
        failure[] === nothing && (failure[] = err)
        abort_barrier!(bar)
    end
    return nothing
end
