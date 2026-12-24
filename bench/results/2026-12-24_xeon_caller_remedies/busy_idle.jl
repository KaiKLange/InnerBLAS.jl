# `gemm!` of order 32 for `Float64` with every Julia thread as a caller: the
# time of the slowest caller when the threads slept before the case, with and
# without the busy period of `time_rounds`, for `Fast()` and MKL in one
# process.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench busy_idle.jl OUT.csv [REPEATS] [BENCH]
#
# The main task sleeps for the idle time and then calls `time_rounds` with 20
# rounds, as the record of December 22 did. Each cell of idle time, busy
# period and backend has REPEATS calls (20) in each of two passes; the second
# pass reverses the order of the busy periods and of the backends. BENCH is
# the directory of the harness (`bench` of this tree). With a harness that has
# no busy period the column `busy_seconds` holds `none`.
const BENCH = length(ARGS) >= 3 ? ARGS[3] : joinpath(@__DIR__, "..", "..")
include(joinpath(BENCH, "matrix_callers.jl"))
using Printf

const HAS_BUSY = :busy_seconds in Base.kwarg_decl(first(methods(time_rounds)))

function idle_main(args)
    out = args[1]
    repeats = length(args) >= 2 ? parse(Int, args[2]) : 20
    callers = Threads.nthreads()
    T = Float64
    c = Case(GemmKernel('N', 'N', 32), T, 32, 32; alpha=1.0, beta=0.5)
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    backends = Any[resolve_backend(InnerBLASBackend{:fast}(), [T]), mkl]
    operands(b) = backend_operands(b, c, make_operands(c, input_rng(1, 1)))
    rounds(b, busy) = busy === nothing ? time_rounds(b, c, () -> operands(b), callers; rounds=20) :
                      time_rounds(b, c, () -> operands(b), callers; rounds=20, busy_seconds=busy)
    periods = HAS_BUSY ? (0.0, 0.03) : (nothing,)
    for b in backends, busy in periods    # compilation
        rounds(b, busy)
    end
    open(out, "w") do io
        println(io, "callers,pinned,pass,idle_seconds,busy_seconds,backend,repeat,",
                "slowest_min_us,slowest_median_us,fastest_us")
        for pass in 1:2, idle in (0.0, 0.01, 0.1, 0.5),
            busy in (isodd(pass) ? periods : reverse(periods)),
            b in (isodd(pass) ? backends : reverse(backends)), repeat in 1:repeats

            idle > 0 && sleep(idle)
            t = rounds(b, busy)
            t.allocated && error("$(backend_name(b)) allocates")
            @printf(io, "%d,%s,%d,%g,%s,%s,%d,%.4f,%.4f,%.4f\n", callers,
                    get(ENV, "JULIA_EXCLUSIVE", "0") == "1", pass, idle,
                    busy === nothing ? "none" : string(busy), backend_name(b), repeat,
                    1e6 * t.slowest_min, 1e6 * t.slowest_median, 1e6 * t.seconds_min)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && idle_main(ARGS)
