# Concurrent timing and allocation checks. These helpers use only the
# standard library, so the package tests can exercise the worker paths.

# The time of one call on restored operands: the median of a few calls.
function pilot_seconds(b::Backend, c::Case, ops)
    call!(b, c, restore!(c, ops))
    times = map(1:5) do _
        restore!(c, ops)
        t0 = time_ns()
        Base.donotdelete(call!(b, c, ops))
        (time_ns() - t0) / 1e9
    end
    return median(times)
end

# Output storage copied for a batch. `swap!` and `rot!` copy both operands.
# `layout_copy` copies the whole parent of a view, so a view counts its
# parent: at stride 2 about twice its elements.
output_bytes(ops) = hasproperty(ops, :y) ? storage_bytes(ops.y) : 0
output_bytes(c::Case, ops) = output_bytes(ops)
output_bytes(::Case{<:Union{GerKernel,SyrKernel,Syr2Kernel,PotrfKernel,GetrfKernel,GeqrfKernel,
                            TrtriKernel,PotriKernel}},
             ops) =
    storage_bytes(ops.A)
output_bytes(::Case{<:Union{TrmmKernel,TrsmKernel,PotrsKernel,GetrsKernel}}, ops) = storage_bytes(ops.B)
output_bytes(::Case{<:Union{SwapKernel,RotKernel}}, ops) =
    output_bytes(ops) + storage_bytes(ops.x)

storage_bytes(v::SubArray) = sizeof(parent(v))
storage_bytes(v::AbstractArray) = sizeof(eltype(v)) * length(v)

# The protocol depends only on the case, never on a backend's pilot timing.
# Mutable outputs enlarge a small case to at most 16 KiB, capped at 256
# copies; a case already above that size uses one copy for every caller count.
function protocol_batch(c::Case, ops; seconds_per_round::Real=2e-4)
    if reads_output(c)
        extra = max(0, 16 * 2^10 - counts(c).footprint)
        return clamp(1 + extra ÷ max(output_bytes(c, ops), 1), 1, 256)
    end
    work = counts(c)
    nominal = max(50e-9, work.flops / 1e10, work.bytes / 1e10)
    return clamp(ceil(Int, seconds_per_round / nominal), 1, 4096)
end

# Warm the call, then measure it on restored operands. Restoration is outside
# the allocation count, as it is outside the timed interval.
function allocated_bytes(b::Backend, c::Case, ops)
    call!(b, c, restore!(c, ops))
    restore!(c, ops)
    return @allocated call!(b, c, ops)
end

# Whether a caller is still in its busy period, which ends at `deadline` on
# the clock of `time_ns`.
busy(deadline::UInt64) = time_ns() < deadline

# The time of `time_ns` that lies `seconds` after `start`.
busy_deadline(start::UInt64, seconds::Real) = start + round(UInt64, 1e9 * seconds)

function check_busy_seconds(busy_seconds::Real)
    valid_busy_seconds(busy_seconds) ||
        throw(ArgumentError("busy_seconds must be between 0 and $MAX_BUSY_SECONDS"))
    return nothing
end

"""
    time_rounds(backend, case, make_ops, callers; rounds, seconds_per_round,
                busy_seconds = 0.03)
        -> (; seconds_median, seconds_min, slowest_median, slowest_min,
             calls_per_second, batch, results, allocated)

Time `case` with `callers` concurrent callers, one per Julia thread, each with
its own operands from `make_ops()`. Every round restores the operands, passes
a barrier, times a batch of calls on each caller and passes a barrier again,
so that the timed batches of the callers overlap only each other. Returns the summary of
the rounds (`rounds_summary`), the batch size, and the result of one
more call by each caller on restored operands, made after the rounds and
outside the timed interval, for the accuracy check.

Before the first timed round each caller runs untimed rounds on restored
operands until `busy_seconds` have passed since the start of its warm-up
round, and a caller that is ready spins at the barrier. A thread that slept
before the case then times no round while its core still raises its clock
frequency, which can take longer than every round of a case of a few
microseconds. With `busy_seconds = 0` the first timed round follows the
warm-up round.

Each caller also measures allocations on restored operands. These checks run
one at a time while the other callers wait, because `@allocated` counts
allocations across the process. A caller that throws releases the others
from the barrier so that the measurement fails without hanging.
"""
function time_rounds(b::Backend, c::Case, make_ops, callers::Integer; rounds::Integer=30,
                     seconds_per_round::Real=2e-4, busy_seconds::Real=0.03)
    callers >= 1 || throw(ArgumentError("callers must be at least 1"))
    rounds >= 1 || throw(ArgumentError("rounds must be at least 1"))
    isfinite(seconds_per_round) && seconds_per_round > 0 ||
        throw(ArgumentError("seconds_per_round must be finite and positive"))
    check_busy_seconds(busy_seconds)
    callers <= Threads.nthreads() ||
        error("$callers callers need at least $callers Julia threads; " *
              "start Julia with -t $callers")
    probe = make_ops()
    nb = protocol_batch(c, probe; seconds_per_round)
    times = zeros(rounds, callers)
    results = Vector{Any}(undef, callers)
    allocations = zeros(Int, callers)
    bar = SpinBarrier(callers)
    failure = Ref{Any}(nothing)
    failure_lock = ReentrantLock()
    Threads.@threads :static for w in 1:callers
        try
            ops = make_ops()
            copies = reads_output(c) ? [with_output_copy(c, ops) for _ in 1:nb] : [ops]
            deadline = busy_deadline(time_ns(), busy_seconds)
            run_round(b, c, copies, nb)  # warm-up and compilation
            while busy(deadline)
                foreach(o -> restore!(c, o), copies)
                run_round(b, c, copies, nb)
            end
            for r in 1:rounds
                foreach(o -> restore!(c, o), copies)
                wait_barrier(bar)
                t0 = time_ns()
                run_round(b, c, copies, nb)
                times[r, w] = (time_ns() - t0) / 1e9 / nb
                # Every caller ends its round before any restores the next,
                # so that no restoration competes with a caller still timing.
                wait_barrier(bar)
            end
            o = copies[1]
            for worker in 1:callers
                wait_barrier(bar)
                w == worker && (allocations[w] = allocated_bytes(b, c, o))
                wait_barrier(bar)
            end
            results[w] = snapshot(call!(b, c, restore!(c, o)))
        catch err
            fail_barrier!(bar, failure, failure_lock, err)
        end
    end
    failure[] === nothing || throw(failure[])
    return (; rounds_summary(times)..., batch=nb, results, allocated=any(>(0), allocations))
end

# A result that later calls cannot change: a copy of an output array, or of
# each output of a kernel with several, such as `swap!`.
snapshot(r::AbstractArray) = collect(r)
snapshot(r::Tuple) = map(snapshot, r)
snapshot(r) = r

# The results are passed to `Base.donotdelete`: a discarded result lets the
# compiler delete an inlined call without side effects, such as an InnerBLAS
# reduction of an empty vector, and the round then times an empty loop.
function run_round(b::Backend, c::Case, copies, nb::Integer)
    if length(copies) == 1
        o = copies[1]
        for _ in 1:nb
            Base.donotdelete(call!(b, c, o))
        end
    else
        for o in copies
            Base.donotdelete(call!(b, c, o))
        end
    end
    return nothing
end

"""
    time_composed_rounds(backend, case, ops; rounds=30, busy_seconds=0.03)

Time the shared composed workload with workers started once, outside the timed
rounds. Each round includes the phase barriers and fixed-order reductions.
Worker 1 measures the whole operation; partial outputs belong to disjoint
chunks. Untimed rounds warm every worker: one, and further ones until
`busy_seconds` have passed on the clock of worker 1 since the workers first
met (`time_rounds` gives the reason). Failures release all barriers.
The allocation flag measures a one-caller call, excluding worker orchestration.
"""
function time_composed_rounds(b::Backend, c::Case{ComposedKernel,T}, ops;
                              rounds::Integer=30, busy_seconds::Real=0.03) where {T}
    callers = ops.callers
    1 <= callers <= Threads.nthreads() ||
        throw(ArgumentError("composed callers must be in 1:Threads.nthreads()"))
    rounds >= 1 || throw(ArgumentError("rounds must be at least 1"))
    check_busy_seconds(busy_seconds)
    times = zeros(rounds)
    # Measure before the rounds so the returned operands retain the workers'
    # final outputs for the correctness check.
    allocated = allocated_bytes(b, c, merge(ops, (; callers=1))) > 0
    result = Ref((s=zero(T), r=zero(real(T))))
    bar = SpinBarrier(callers)
    failure = Ref{Any}(nothing)
    failure_lock = ReentrantLock()
    nchunks = size(ops.H, 2)
    # Worker 1 writes between the last two barriers of a round whether the
    # next round is another warm-up round; every worker reads it after the
    # last barrier.
    warming = Threads.Atomic{Bool}(false)
    Threads.@threads :static for w in 1:callers
        try
            lo = div((w - 1) * nchunks, callers) + 1
            hi = div(w * nchunks, callers)
            round = 0
            deadline = typemax(UInt64)
            while round <= rounds
                wait_barrier(bar)
                start = time_ns()
                w == 1 && deadline == typemax(UInt64) &&
                    (deadline = busy_deadline(start, busy_seconds))
                wait_barrier(bar)
                for r in lo:hi
                    composed_partial!(b, c, ops, r)
                end
                wait_barrier(bar)
                w == 1 && composed_combine!(b, ops)
                wait_barrier(bar)
                for r in lo:hi
                    composed_update!(b, c, ops, r)
                end
                wait_barrier(bar)
                if w == 1
                    result[] = composed_result(b, ops)
                    round > 0 && (times[round] = (time_ns() - start) / 1e9)
                    warming[] = round == 0 && busy(deadline)
                end
                wait_barrier(bar)
                warming[] || (round += 1)
            end
        catch err
            fail_barrier!(bar, failure, failure_lock, err)
        end
    end
    failure[] === nothing || throw(failure[])
    return (; seconds_min=minimum(times), seconds_median=median(times), samples=rounds,
            result=result[], allocated)
end
