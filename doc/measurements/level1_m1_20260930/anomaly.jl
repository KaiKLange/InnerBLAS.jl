# Paired timing and generated-code evidence for the complex axpby! anomaly.
# Run from the repository root:
# julia --startup-file=no --project=bench -t 1 doc/measurements/level1_m1_20260930/anomaly.jl
# This script does not establish the cause of a timing difference by itself.
include(joinpath(@__DIR__, "explore.jl"))
using InteractiveUtils

function anomaly_code(path, f, argtypes)
    open(path * ".s", "w") do io
        code_native(io, f, argtypes; debuginfo=:none, syntax=:att)
    end
    open(path * ".ll", "w") do io
        code_llvm(io, f, argtypes; debuginfo=:none)
    end
    return nothing
end

function anomaly_capture(dir, label, b, c, ops)
    prefix = joinpath(dir, label)
    anomaly_code(prefix * "_call", call!, (typeof(b), typeof(c), typeof(ops)))
    anomaly_code(prefix * "_backend", bl_axpby!,
                 (typeof(b), typeof(c.alpha), typeof(ops.x), typeof(c.beta),
                  typeof(ops.y)))
    # The actual time_case specialization constructs its timed closure here.
    # Its listing need not include the out-of-line body of that closure.
    anomaly_code(prefix * "_time_case", time_case,
                 (typeof(b), typeof(c), typeof(ops)))
    # Keyword invocation as used by measure(), including the requested budget.
    kw = (; seconds=0.06)
    anomaly_code(prefix * "_time_case_keyword", Core.kwcall,
                 (typeof(kw), typeof(time_case), typeof(b), typeof(c), typeof(ops)))
    args = (typeof(c.alpha), typeof(ops.x), typeof(c.beta), typeof(ops.y))
    if b isa InnerBLASBackend
        anomaly_code(prefix * "_public", IB.axpby!, args)
        alg = IB.default_algorithm(IB.axpby!, ops.x, ops.y)
    else
        alg = b.alg
        anomaly_code(prefix * "_public", IB.axpby!, (args..., typeof(alg)))
    end
    anomaly_code(prefix * "_kernel", IB.axpby_kernel!,
                 (typeof(alg), typeof(IB.layout(ops.x, ops.y)), typeof(c.alpha),
                  typeof(ops.x), typeof(c.beta), typeof(ops.y), Int))
    return nothing
end

function anomaly_main()
    variants = Pair{String,Backend}[
        "default" => InnerBLASBackend(),
        "samev4x2" => AlgorithmBackend(IB.Vectorized{4,2}()),
    ]
    # Finish all measurements before requesting generated code: introspection
    # can compile additional methods and should not affect the paired timings.
    open(joinpath(@__DIR__, "anomaly.csv"), "w") do io
        println(io, "mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        for n in (4096, 65536)
            c = makecase(AxpbyKernel(), ComplexF64, n; scalar="complex")
            measure(io, "anomaly", c, variants; seconds=0.06, passes=4)
        end
    end
    dir = joinpath(@__DIR__, "anomaly_code")
    mkpath(dir)
    c = makecase(AxpbyKernel(), ComplexF64, 4096; scalar="complex")
    ops = make_operands(c, StableRNG(20260930 + c.n))
    for (label, b) in variants
        anomaly_capture(dir, label, b, c, ops)
    end
    open(joinpath(@__DIR__, "anomaly_metadata.toml"), "w") do io
        TOML.print(io, Dict(
            "commit" => strip(read(`git -C $ROOT rev-parse HEAD`, String)),
            "time_utc" => string(now(UTC)), "julia" => string(VERSION),
            "cpu" => Sys.CPU_NAME, "power_mode" => power_mode(),
            "blas" => string(BLAS.get_config()),
            "blas_threads" => BLAS.get_num_threads(),
            "julia_threads" => Threads.nthreads(),
            "bounds" => Int(Base.JLOptions().check_bounds),
            "seed" => 20260930, "source_file" => relpath(@__FILE__, joinpath(@__DIR__, "..", "..", "..")),
            "capture_note" => "Listings cover the actual call!, backend, public, kernel and time_case specializations. The out-of-line timed closure may require separate inspection. No cause is established by this capture alone."))
    end
    println("anomaly timings and generated code written to ", @__DIR__)
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && anomaly_main()
