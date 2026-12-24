# The time of the slowest caller in each round of `gemm!` of orders 32 and
# 128 for `Float64` against the time since the callers started, with every
# Julia thread as a caller, for `Fast()` and MKL in one process.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench busy_series.jl OUT.csv [REPEATS]
#
# The main task sleeps for 0.1 s and starts the callers. Each caller makes
# its operands and one warm-up round and then times rounds between barriers
# as `time_rounds` does without a busy period, for about 0.1 s. A row of OUT
# holds the minimum and the median of the rounds that start in one window of
# the time since the warm-up round of the first caller began. The window
# `first 20` holds the first 20 rounds, those of the record of December 22,
# and ends at the start of round 20. A series has REPEATS (4) repeats.
include(joinpath(@__DIR__, "..", "..", "matrix_callers.jl"))
using Printf, Statistics

const EDGES_MS = (0.0, 0.5, 1.0, 2.0, 3.0, 4.0, 6.0, 8.0, 16.0, 32.0, 64.0, 128.0)

# The slowest caller's seconds per call of each round, and the milliseconds
# from the start of the first caller's warm-up round to the start of each.
function series(b, c, make_ops, callers, rounds)
    nb = protocol_batch(c, make_ops())
    times = zeros(rounds, callers)
    at = zeros(rounds)
    barrier = SpinBarrier(callers)
    Threads.@threads :static for worker in 1:callers
        ops = make_ops()
        copies = reads_output(c) ? [with_output_copy(c, ops) for _ in 1:nb] : [ops]
        start = time_ns()
        run_round(b, c, copies, nb)
        for round in 1:rounds
            foreach(o -> restore!(c, o), copies)
            wait_barrier(barrier)
            t0 = time_ns()
            run_round(b, c, copies, nb)
            times[round, worker] = (time_ns() - t0) / 1e9 / nb
            worker == 1 && (at[round] = (t0 - start) / 1e6)
            wait_barrier(barrier)
        end
    end
    return [maximum(view(times, round, :)) for round in 1:rounds], at, nb
end

function series_main(args)
    out = args[1]
    repeats = length(args) >= 2 ? parse(Int, args[2]) : 4
    callers = Threads.nthreads()
    T = Float64
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    backends = Any[resolve_backend(InnerBLASBackend{:fast}(), [T]), mkl]
    open(out, "w") do io
        println(io, "callers,pinned,n,backend,batch,repeat,window,from_ms,to_ms,rounds,",
                "slowest_min_us,slowest_median_us")
        for n in (32, 128), b in backends
            c = Case(GemmKernel('N', 'N', n), T, n, n; alpha=1.0, beta=0.5)
            operands() = backend_operands(b, c, make_operands(c, input_rng(1, 1)))
            series(b, c, operands, callers, 50)    # compilation
            for repeat in 1:repeats
                sleep(0.1)
                slowest, at, nb = series(b, c, operands, callers, n == 32 ? 12000 : 1500)
                row(window, from, to, v) = isempty(v) || @printf(
                    io, "%d,%s,%d,%s,%d,%d,%s,%g,%.3f,%d,%.4f,%.4f\n", callers,
                    get(ENV, "JULIA_EXCLUSIVE", "0") == "1", n, backend_name(b), nb, repeat,
                    window, from, to, length(v), 1e6 * minimum(v), 1e6 * median(v))
                row("first 20", 0.0, at[20], slowest[1:20])
                for i in 1:length(EDGES_MS)-1
                    row("window", EDGES_MS[i], EDGES_MS[i+1],
                        [slowest[j] for j in eachindex(at) if EDGES_MS[i] <= at[j] < EDGES_MS[i+1]])
                end
                flush(io)
            end
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && series_main(ARGS)
