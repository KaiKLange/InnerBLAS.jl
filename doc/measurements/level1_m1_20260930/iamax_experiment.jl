include(joinpath(@__DIR__,"focused.jl"))
include(joinpath(@__DIR__,"proto_iamax.jl"))
struct BlockBackend{B,W,U} <: Backend end
bl_iamax(::BlockBackend{B,W,U},x) where {B,W,U} =
    BlockIamaxPrototype.block_iamax(x,Val(B),IB.Vectorized{W,U}())

open(joinpath(@__DIR__,"iamax_checks.csv"),"w") do checkio
    println(checkio,"mode,profile,variant,kernel,type,n,bits_match_default")
    open(joinpath(@__DIR__,"iamax.csv"),"w") do io
        println(io,"mode,pass,variant,kernel,type,n,stride,scalar,min_ns,median_ns,samples,policy,batch,allocated")
        for T in (Float64,ComplexF64), profile in ("random","increasing","ties","nan"), n in (4096,65536)
            variants = Pair{String,Backend}["default"=>InnerBLASBackend(),
                "block256"=>BlockBackend{256,8,2}(),
                "block1024"=>BlockBackend{1024,8,2}(),
                "block4096"=>BlockBackend{4096,8,2}()]
            fixed_compare(io,checkio,"iamax",makecase(IamaxKernel(),T,n),variants;
                          profile,passes=4,seconds=0.025)
        end
    end
end
println("blocked iamax comparisons complete")
