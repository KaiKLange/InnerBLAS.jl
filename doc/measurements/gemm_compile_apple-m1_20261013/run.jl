# julia --project=bench doc/measurements/gemm_compile_apple-m1_20261013/run.jl [repeats]
using InteractiveUtils
repeats = isempty(ARGS) ? 3 : parse(Int, only(ARGS))
repeats >= 1 || error("repeats must be positive")
versioninfo()
project = dirname(Base.active_project())
probe = joinpath(@__DIR__, "probe.jl")
for repeat in 1:repeats, T in ("Float32", "Float64"), profile in ("neon", "avx512"),
    form in ("NN", "NT", "TN", "TT")
    println("case\t", repeat, '\t', T, '\t', profile, '\t', form)
    flush(stdout)
    cmd = `$(Base.julia_cmd()) --startup-file=no --compiled-modules=existing --project=$project $probe $T $profile $form`
    run(addenv(cmd, "JULIA_IMAGE_THREADS" => "1", "JULIA_NUM_THREADS" => "1",
               "OPENBLAS_NUM_THREADS" => "1"))
end
