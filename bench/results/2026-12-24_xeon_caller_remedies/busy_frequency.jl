# The clock frequency that Linux reports for the CPUs of the callers while
# every Julia thread runs one workload without pause: integer arithmetic,
# and `gemm!` of orders 32 and 128 for `Float64` with `Fast()` and with MKL.
#
#     JULIA_EXCLUSIVE=1 julia -t 8 --project=bench busy_frequency.jl OUT.csv [REPEATS]
#
# The threads must be pinned: thread `i` runs on CPU `i - 1`. The main task
# sleeps for 0.1 s and starts the callers, which repeat the workload on
# restored operands for 1 s. Every 0.1 s the first caller reads
# `scaling_cur_freq` of each caller's CPU, the frequency that the kernel
# derives from the cycle counters of the last scheduler tick, and its own
# time per call since the previous sample. A workload has REPEATS (3)
# repeats.
include(joinpath(@__DIR__, "..", "..", "matrix_callers.jl"))
using Printf, Statistics

frequency(cpu) = parse(Int, readchomp(
    "/sys/devices/system/cpu/cpu$cpu/cpufreq/scaling_cur_freq"))

function integer_work(x::UInt64)
    for _ in 1:4096
        x = x * 6364136223846793005 + 1442695040888963407
    end
    return x
end

# One second of `work` on one caller. The first caller adds a sample
# `(seconds, kHz of each CPU, seconds per call)` every 0.1 s.
function caller_loop!(samples, work, state, worker, callers)
    start = last = time_ns()
    calls = 0
    while (now = time_ns()) - start < 1_000_000_000
        state = work(state)
        calls += 1
        if worker == 1 && now - last >= 100_000_000
            push!(samples, ((now - start) / 1e9, frequency.(0:callers-1),
                            (now - last) / 1e9 / calls))
            last = time_ns()
            calls = 0
        end
    end
    return nothing
end

function sample(work, callers)
    samples = Tuple{Float64,Vector{Int},Float64}[]
    Threads.@threads :static for worker in 1:callers
        caller_loop!(samples, work, work(nothing), worker, callers)
    end
    return samples
end

function frequency_main(args)
    out = args[1]
    repeats = length(args) >= 2 ? parse(Int, args[2]) : 3
    get(ENV, "JULIA_EXCLUSIVE", "0") == "1" || error("the threads must be pinned")
    callers = Threads.nthreads()
    T = Float64
    mkl = MKLBackend()
    prepare_backend!(mkl, Inf)
    fast = resolve_backend(InnerBLASBackend{:fast}(), [T])
    function gemm_work(b, n)
        c = Case(GemmKernel('N', 'N', n), T, n, n; alpha=1.0, beta=0.5)
        return function (ops)
            ops === nothing &&
                return backend_operands(b, c, make_operands(c, input_rng(1, 1)))
            call!(b, c, restore!(c, ops))
            return ops
        end
    end
    workloads = Any["integer" => state -> integer_work(state === nothing ? UInt64(1) : state)]
    for n in (32, 128), b in (fast, mkl)
        push!(workloads, "gemm! $n $(backend_name(b))" => gemm_work(b, n))
    end
    open(out, "w") do io
        println(io, "callers,workload,repeat,at_seconds,khz_min,khz_median,khz_max,call_us")
        for repeat in 1:repeats, (name, work) in workloads
            sleep(0.1)
            for (at, khz, seconds) in sample(work, callers)
                @printf(io, "%d,%s,%d,%.2f,%d,%d,%d,%.4f\n", callers, name, repeat, at,
                        minimum(khz), round(Int, median(khz)), maximum(khz), 1e6 * seconds)
            end
            flush(io)
        end
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && frequency_main(ARGS)
