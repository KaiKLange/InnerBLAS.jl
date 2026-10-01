# Run from the repository root with --startup-file=no --project=bench -t 1.
# The optional argument names the CSV output; historical results are separate.
include(joinpath(@__DIR__, "..", "level1_m1_20260930", "focused.jl"))
include(joinpath(@__DIR__, "..", "level1_m1_20260930", "proto_iamax.jl"))
include(joinpath(@__DIR__, "proto_iamax_recovery.jl"))

struct RecoveryBackend{B,M} <: Backend end
bl_iamax(::RecoveryBackend{B,:scalar}, x) where {B} =
    BlockIamaxPrototype.block_iamax(x, Val(B), IB.Vectorized{8,2}())
bl_iamax(::RecoveryBackend{B,M}, x) where {B,M} =
    VectorIamaxRecovery.block_iamax(x, Val(B), IB.Vectorized{8,2}(), Val(M))

label = isempty(ARGS) ? "recovery" : first(ARGS)
open(joinpath(@__DIR__, label * "_checks.csv"), "w") do checkio
    println(checkio, "mode,profile,variant,kernel,type,n,bits_match_default")
    open(joinpath(@__DIR__, label * ".csv"), "w") do io
        println(io, "mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        for T in (Float64, ComplexF64), profile in ("random", "increasing", "ties", "nan"), n in (4096, 65536)
            variants = Pair{String,Backend}[
                "default" => InnerBLASBackend(),
                "scalar256" => RecoveryBackend{256,:scalar}(),
                "minimum256" => RecoveryBackend{256,:minimum}(),
                "bits256" => RecoveryBackend{256,:bits}(),
                "minimum1024" => RecoveryBackend{1024,:minimum}(),
                "bits1024" => RecoveryBackend{1024,:bits}()]
            fixed_compare(io, checkio, "recovery", makecase(IamaxKernel(), T, n), variants;
                          profile, passes=4, seconds=0.025)
        end
    end
end
open(joinpath(@__DIR__, label * "_metadata.toml"), "w") do io
    TOML.print(io, Dict("commit" => strip(read(`git -C $ROOT rev-parse HEAD`, String)),
        "source_diff" => read(`git -C $ROOT diff -- src bench`, String),
        "time_utc" => string(now(UTC)), "julia" => string(VERSION),
        "cpu" => Sys.CPU_NAME, "power_mode" => power_mode(),
        "julia_threads" => Threads.nthreads(), "blas_threads" => BLAS.get_num_threads(),
        "seed" => 20260930, "mode" => label))
end
println(label, " comparisons complete")
