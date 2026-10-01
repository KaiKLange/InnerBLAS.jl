# Before/after measurements of the interleaved complex update kernels.
# Run from the repository root with the bench project and one Julia thread.
# The argument names the output files, for example implementation_before.
include(joinpath(@__DIR__, "focused.jl"))

function measure_updates(label)
    open(joinpath(@__DIR__, label * "_checks.csv"), "w") do checkio
        println(checkio, "kernel,type,n,stride,scalar,matches_reference")
        open(joinpath(@__DIR__, label * ".csv"), "w") do io
            println(io, "mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
            for T in (ComplexF32, ComplexF64), k in (AxpyKernel(), AxpbyKernel(), ScalKernel(), RotKernel()),
                scalar in ("real", "complex"), (stride, sizes) in ((1, (7, 32, 65, 4096, 65536)), (2, (65, 4096)))
                for n in sizes
                    c = makecase(k, T, n; stride, scalar)
                    ops = make_operands(c, StableRNG(20260930 + n))
                    expected = snapshot(call!(AlgorithmBackend(IB.Reference()), c, restore!(c, ops)))
                    result = snapshot(call!(InnerBLASBackend(), c, restore!(c, ops)))
                    matches = equalbits(result, expected)
                    println(checkio, join((kernel_name(c), T, n, stride, scalar, matches), ','))
                    matches || error("benchmark output differs from Reference")
                    for pass in 1:4
                        t = fixed_time(InnerBLASBackend(), c, ops; seconds=0.025)
                        emit(io, label, pass, "default", c, t)
                    end
                end
            end
        end
    end
    open(joinpath(@__DIR__, label * "_metadata.toml"), "w") do io
        TOML.print(io, Dict("commit" => strip(read(`git -C $ROOT rev-parse HEAD`, String)),
            "source_diff" => read(`git -C $ROOT diff -- src`, String),
            "time_utc" => string(now(UTC)), "julia" => string(VERSION),
            "cpu" => Sys.CPU_NAME, "power_mode" => power_mode(),
            "julia_threads" => Threads.nthreads(), "blas_threads" => BLAS.get_num_threads(),
            "seed" => 20260930, "mode" => label))
    end
    println(label, " complete")
end

measure_updates(first(ARGS))
