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
output_bytes(::Case{GerKernel}, ops) = storage_bytes(ops.A)
output_bytes(::Case{<:Union{SwapKernel,RotKernel}}, ops) =
    output_bytes(ops) + storage_bytes(ops.x)

storage_bytes(v::SubArray) = sizeof(parent(v))
storage_bytes(v::AbstractArray) = sizeof(eltype(v)) * length(v)

# Warm the call, then measure it on restored operands. Restoration is outside
# the allocation count, as it is outside the timed interval.
function allocated_bytes(b::Backend, c::Case, ops)
    call!(b, c, restore!(c, ops))
    restore!(c, ops)
    return @allocated call!(b, c, ops)
end

"""
    time_rounds(backend, case, make_ops, callers; rounds, seconds_per_round)
        -> (; seconds_median, seconds_min, slowest_median, calls_per_second,
             batch, results, allocated)

Time `case` with `callers` concurrent callers, one per Julia thread, each with
its own operands from `make_ops()`. Every round restores the operands, passes
a barrier, times a batch of calls on each caller and passes a barrier again,
so that the timed batches of the callers overlap only each other. Returns the summary of
the rounds (`rounds_summary`), the batch size, and the result of one
more call by each caller on restored operands, made after the rounds and
outside the timed interval, for the accuracy check.
Each caller also measures allocations on restored operands. These checks run
one at a time while the other callers wait, because `@allocated` counts
allocations across the process. A caller that throws releases the others
from the barrier so that the measurement fails without hanging.
"""
function time_rounds(b::Backend, c::Case, make_ops, callers::Integer; rounds::Integer=30,
                     seconds_per_round::Real=2e-4)
    callers >= 1 || throw(ArgumentError("callers must be at least 1"))
    rounds >= 1 || throw(ArgumentError("rounds must be at least 1"))
    isfinite(seconds_per_round) && seconds_per_round > 0 ||
        throw(ArgumentError("seconds_per_round must be finite and positive"))
    callers <= Threads.nthreads() ||
        error("$callers callers need at least $callers Julia threads; " *
              "start Julia with -t $callers")
    probe = make_ops()
    t = pilot_seconds(b, c, probe)
    # Calls per round: about `seconds_per_round`, and for a kernel that reads
    # its output at most 16 MB of output copies.
    nb = clamp(ceil(Int, seconds_per_round / max(t, 1e-9)), 1, 4096)
    if reads_output(c)
        nb = max(1, min(nb, 16 * 2^20 ÷ max(output_bytes(c, probe), 1)))
    end
    times = zeros(rounds, callers)
    results = Vector{Any}(undef, callers)
    allocations = zeros(Int, callers)
    bar = SpinBarrier(callers)
    Threads.@threads :static for w in 1:callers
        try
            ops = make_ops()
            copies = reads_output(c) ? [with_output_copy(c, ops) for _ in 1:nb] : [ops]
            run_round(b, c, copies, nb)  # warm-up and compilation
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
        catch
            abort_barrier!(bar)
            rethrow()
        end
    end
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
