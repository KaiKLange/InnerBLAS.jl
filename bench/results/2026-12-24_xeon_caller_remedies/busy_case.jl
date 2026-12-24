# `gemm!` of orders 32 and 128 for `Float64` with every Julia thread as a
# caller, after 0.1 s of sleep, for several busy periods of `time_rounds`,
# for `Fast()` and MKL in one process.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench busy_case.jl OUT.csv [REPEATS]
#
# Each cell of order, busy period and backend has REPEATS calls (10) of
# `time_rounds` with 20 rounds in each of two passes; the second pass
# reverses the order of the busy periods and of the backends.
include(joinpath(@__DIR__, "..", "..", "matrix_callers.jl"))
using Printf

function case_main(args)
    out = args[1]
    repeats = length(args) >= 2 ? parse(Int, args[2]) : 10
    callers = Threads.nthreads()
    T = Float64
    cases = [Case(GemmKernel('N', 'N', n), T, n, n; alpha=1.0, beta=0.5) for n in (32, 128)]
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    backends = Any[resolve_backend(InnerBLASBackend{:fast}(), [T]), mkl]
    operands(b, c) = backend_operands(b, c, make_operands(c, input_rng(1, 1)))
    rounds(b, c, busy) = time_rounds(b, c, () -> operands(b, c), callers; rounds=20,
                                     busy_seconds=busy)
    periods = (0.0, 0.003, 0.01, 0.03, 0.1)
    for c in cases, b in backends, busy in (0.0, 0.03)    # compilation
        rounds(b, c, busy)
    end
    open(out, "w") do io
        println(io, "callers,pinned,pass,n,busy_seconds,backend,repeat,batch,",
                "slowest_min_us,slowest_median_us,fastest_us")
        for pass in 1:2, c in cases, busy in (isodd(pass) ? periods : reverse(periods)),
            b in (isodd(pass) ? backends : reverse(backends)), repeat in 1:repeats

            sleep(0.1)
            t = rounds(b, c, busy)
            t.allocated && error("$(backend_name(b)) allocates")
            @printf(io, "%d,%s,%d,%d,%s,%s,%d,%d,%.4f,%.4f,%.4f\n", callers,
                    get(ENV, "JULIA_EXCLUSIVE", "0") == "1", pass, c.n, string(busy),
                    backend_name(b), repeat, t.batch, 1e6 * t.slowest_min,
                    1e6 * t.slowest_median, 1e6 * t.seconds_min)
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && case_main(ARGS)
