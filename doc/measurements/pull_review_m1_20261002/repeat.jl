# Args: snapshot of 207e3e0, snapshot of f4b7052.
include(joinpath(@__DIR__, "benchmark_common.jl"))
module Historical
    include(joinpath(ARGS[2], "src", "InnerBLAS.jl"))
end
open(joinpath(@__DIR__,"repeat.csv"),"w") do io
    println(io,"kernel,type,n,offset,round,version,min_ns,median_ns,allocated")
    for T in (Float64,Float32), k in (:asum,:dotc), n in (4096,8192,65536), offset in (0,sizeof(T))
        x=operand(Xoshiro(17+n),T,n,1,offset);y=operand(Xoshiro(29+n),T,n,1,offset)
        variants=(("previous",getfield(OLD,k)),("current",getfield(NEW,k)))
        for round in 1:6, (label,f) in (isodd(round) ? variants : reverse(variants))
            mn,md,alloc=timecase(f,Val(k),x,y;seconds=0.025)
            println(io,join((k,T,n,offset,round,label,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
    for T in (Float64,ComplexF64), n in (4096,16384)
        x=operand(Xoshiro(17+n),T,n,1,0)
        variants=(("historical",Historical.InnerBLAS.nrm2),("previous",OLD.nrm2),("current",NEW.nrm2))
        for round in 1:6, (label,f) in (isodd(round) ? variants : reverse(variants))
            mn,md,alloc=timecase(f,Val(:nrm2),x,x;seconds=0.025)
            println(io,join((:nrm2,T,n,0,round,label,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
end
println("focused repeat complete")
