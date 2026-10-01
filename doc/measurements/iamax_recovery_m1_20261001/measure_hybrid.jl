include(joinpath(@__DIR__, "..", "level1_m1_20260930", "focused.jl"))
include(joinpath(@__DIR__, "..", "level1_m1_20260930", "proto_iamax.jl"))
include(joinpath(@__DIR__, "proto_iamax_recovery.jl"))

struct HybridBackend{B,W,U,M} <: Backend end
bl_iamax(::HybridBackend{B,W,U,M}, x) where {B,W,U,M} =
    VectorIamaxRecovery.block_iamax(x, Val(B), IB.Vectorized{W,U}(), Val(M))

open(joinpath(@__DIR__, "hybrid_checks.csv"), "w") do checkio
    println(checkio, "mode,profile,variant,kernel,type,n,bits_match_default")
    open(joinpath(@__DIR__, "hybrid.csv"), "w") do io
        println(io, "mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        for T in (Float64, ComplexF64), profile in ("random", "increasing", "ties", "nan"), n in (4096, 65536)
            variants = Pair{String,Backend}[
                "default" => InnerBLASBackend(),
                "vector256" => HybridBackend{256,8,2,:minimum}(),
                "hybrid8x2" => HybridBackend{256,8,2,:hybrid}(),
                "hybrid4x2" => HybridBackend{256,4,2,:hybrid}(),
                "hybrid4x4" => HybridBackend{256,4,4,:hybrid}()]
            fixed_compare(io, checkio, "hybrid", makecase(IamaxKernel(), T, n), variants;
                          profile, passes=4, seconds=0.025)
        end
    end
end
println("hybrid comparisons complete")
