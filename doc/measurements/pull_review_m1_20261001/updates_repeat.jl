include(joinpath(@__DIR__, "compare.jl"))
open(joinpath(@__DIR__,"updates_repeat.csv"),"w") do io
    println(io,"kernel,type,n,xoffset,yoffset,round,version,min_ns,median_ns,allocated")
    for k in (:scal!,:axpby!), n in (256,512,1024,4096), (xo,yo) in ((0,0),(0,16),(16,0),(16,16))
        T=ComplexF64
        x=operand(Xoshiro(17+n),T,n,1,xo); y=operand(Xoshiro(29+n),T,n,1,yo)
        old=getfield(OLD,k);new=getfield(NEW,k)
        for round in 1:6, (label,f) in (isodd(round) ? (("old",old),("new",new)) : (("new",new),("old",old)))
            mn,md,alloc=timecase(f,Val(k),x,y;seconds=0.025,reps=16)
            println(io,join((k,T,n,xo,yo,round,label,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
end
println("update repeat complete")
