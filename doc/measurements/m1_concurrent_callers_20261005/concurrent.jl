# Concurrent callers of in-cache `dot` and `axpy!`: InnerBLAS defaults against
# a BLAS library, with 1, 2 and 4 callers at once, one per Julia thread, each
# with its own vectors. On an Apple M1 the library is Accelerate, called
# through its ILP64 CBLAS entry points as in
# `doc/measurements/level1_accelerate_m1_20261004/measure.jl`: Accelerate's
# single-caller lead for in-cache Float32 `dot` and real `axpy!` may come from
# a unit that the cores of a cluster share, and this measures whether the lead
# holds when several threads call at once, as InnerBLAS's callers do.
# Elsewhere, for a smoke test of the script, the library is OpenBLAS through
# `LinearAlgebra.BLAS` with one thread.
#
# Each case runs rounds: in every round each variant, in alternating order,
# restores the output of `axpy!` on every caller, passes a barrier, times a
# batch of calls on every caller, and passes a barrier again, so the batches
# of the callers overlap. Writes CSV lines: op, type, vector bytes, callers,
# variant, round, the mean and the largest time per call over the callers
# (ns), the elapsed span from the first caller's start to the last caller's
# finish per call, and the batch size. Results are checked against the library
# before timing, and Julia allocations are probed on one caller.
#
# Usage, from the repository root, on the M1:
#   VECLIB_MAXIMUM_THREADS=1 julia --startup-file=no --project=bench -t4 \
#       doc/measurements/m1_concurrent_callers_20261005/concurrent.jl > run.csv
#   python3 doc/measurements/m1_concurrent_callers_20261005/summarize.py run.csv

include(joinpath(@__DIR__, "..", "level1_accelerate_m1_20261004", "measure.jl"))
include(joinpath(@__DIR__, "..", "..", "..", "bench", "barrier.jl"))

const LIBRARY = Sys.isapple() ? "accelerate" : "openblas"
const CALLERS = (1, 2, 4)
# Bytes per vector. A caller of `axpy!` holds three vectors, with the copy
# that restores its output: with 4 callers, 0.4, 3, 6 and 12 MiB, against the
# 128 KiB L1 of each core and the 12 MiB L2 that the four performance cores
# of an M1 share.
const SIZES = (2^15, 2^18, 2^19, 2^20)
const ROUNDS = 15
const BATCH_NS = 2_000_000

library_dot(x, y) = LIBRARY == "accelerate" ? apple_dotc(x, y) : BLAS.dot(x, y)
library_axpy!(a, x, y) = LIBRARY == "accelerate" ? apple_axpy!(a, x, y) : BLAS.axpy!(a, x, y)

# The operands of one caller and the calls of each variant on them.
function caller_case(op, ::Type{T}, bytes, seed) where {T}
    rng = Xoshiro(seed)
    n = bytes ÷ sizeof(T)
    x, y0 = randn(rng, T, n), randn(rng, T, n)
    y = copy(y0)
    a = T(0.625)
    if op == "dot"
        reset = () -> nothing
        calls = (innerblas=() -> IB.dot(x, y), library=() -> library_dot(x, y))
        check_reduction(calls.innerblas(), calls.library(), x, y)
    else
        reset = () -> copyto!(y, y0)
        calls = (innerblas=() -> IB.axpy!(a, x, y), library=() -> library_axpy!(a, x, y))
        for f in calls
            reset()
            f()
            all(isapprox.(y, a .* x .+ y0; rtol=32eps(T), atol=32eps(T))) ||
                error("axpy mismatch: $T, $bytes bytes per vector")
        end
    end
    return (; reset, calls)
end

# On macOS, the scheduling class of the calling thread: user-interactive, the
# highest, which the scheduler keeps on the performance cores where it can. A
# single caller in a four-thread process ran about 1.6 times as slow as in a
# one-thread process without it (REPORT.md), as on an efficiency core. Each
# caller sets it on its own thread; elsewhere it does nothing.
const QOS_CLASS_USER_INTERACTIVE = 0x21
function set_qos()
    Sys.isapple() || return nothing
    status = ccall(:pthread_set_qos_class_self_np, Cint, (Cuint, Cint),
                   QOS_CLASS_USER_INTERACTIVE, 0)
    status == 0 || error("pthread_set_qos_class_self_np failed with $status")
    return nothing
end

@noinline function batch_span(f::F, reps::Int) where {F}
    t0 = time_ns()
    for _ in 1:reps
        Base.donotdelete(f())
    end
    return t0, time_ns()
end

function batch_ns(f, reps::Int)
    t0, t1 = batch_span(f, reps)
    return (t1 - t0) / reps
end

function measure(op, ::Type{T}, bytes, callers) where {T}
    names = (:innerblas, :library)
    probe = caller_case(op, T, bytes, 1)
    allocated = map(f -> (probe.reset(); f(); probe.reset(); @allocated f()), probe.calls)
    pilot = minimum(f -> (probe.reset(); batch_ns(f, 4)), probe.calls)
    reps = clamp(ceil(Int, BATCH_NS / max(pilot, 50)), 1, 100_000)
    times = zeros(ROUNDS, length(names), callers)
    starts = zeros(UInt64, ROUNDS, length(names), callers)
    ends = zeros(UInt64, ROUNDS, length(names), callers)
    bar = SpinBarrier(callers)
    GC.gc()
    was_enabled = GC.enable(false)
    try
        Threads.@threads :static for w in 1:callers
            try
                set_qos()
                c = caller_case(op, T, bytes, 100 + w)
                foreach(f -> (c.reset(); batch_ns(f, 2)), c.calls)
                for r in 1:ROUNDS, k in (isodd(r) ? (1, 2) : (2, 1))
                    c.reset()
                    wait_barrier(bar)
                    t0, t1 = batch_span(c.calls[names[k]], reps)
                    starts[r, k, w] = t0
                    ends[r, k, w] = t1
                    times[r, k, w] = (t1 - t0) / reps
                    wait_barrier(bar)
                end
            catch
                abort_barrier!(bar)
                rethrow()
            end
        end
    finally
        GC.enable(was_enabled)
    end
    for r in 1:ROUNDS, (k, name) in enumerate(names)
        ts = times[r, k, :]
        span = (maximum(@view ends[r, k, :]) - minimum(@view starts[r, k, :])) / reps
        @printf("%s,%s,%d,%d,%s,%d,%.3f,%.3f,%.3f,%d,%d\n", op, string(T), bytes, callers,
                name == :library ? LIBRARY : "innerblas", r, sum(ts) / callers,
                maximum(ts), span, reps, allocated[name])
    end
    flush(stdout)
end

function concurrent_main()
    LIBRARY == "accelerate" && get(ENV, "VECLIB_MAXIMUM_THREADS", "") != "1" &&
        error("Set VECLIB_MAXIMUM_THREADS=1 before Julia starts")
    Threads.nthreads() >= maximum(CALLERS) ||
        error("Start Julia with -t $(maximum(CALLERS))")
    println("# time_utc=", now(UTC), " commit=", strip(read(`git rev-parse HEAD`, String)),
            " cpu=", Sys.CPU_NAME, " julia=", VERSION, " threads=", Threads.nthreads(),
            " library=", LIBRARY, " qos=", Sys.isapple() ? "user_interactive" : "none",
            " blas_threads=", BLAS.get_num_threads(),
            " veclib_maximum_threads=", get(ENV, "VECLIB_MAXIMUM_THREADS", ""))
    println("op,type,vector_bytes,callers,variant,round,mean_ns,max_ns,wall_ns,reps,allocated_bytes")
    for op in ("dot", "axpy"), T in (Float32, Float64), bytes in SIZES, c in CALLERS
        println(stderr, "$op $T $bytes bytes, $c callers")
        measure(op, T, bytes, c)
    end
end

abspath(PROGRAM_FILE) == @__FILE__() && concurrent_main()
