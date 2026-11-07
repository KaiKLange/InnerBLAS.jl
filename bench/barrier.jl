# The spin barrier that releases concurrent callers together.

"""
    SpinBarrier(n)

Synchronize `n` benchmark tasks on distinct threads between timing rounds.
Waiting tasks spin and reach a GC safepoint on every iteration so they cannot
block a collection needed by a peer. `abort_barrier!` releases waiting tasks
with an error when another caller fails. This barrier is benchmark machinery;
kernels do not start or synchronize tasks.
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
    # A generation distinguishes this round from the next. Reset the count
    # before publishing the release, so fast callers can safely enter again.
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
