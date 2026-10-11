# Args: source snapshot of 207e3e0 containing src/.
include(joinpath(@__DIR__, "benchmark_common.jl"))

function gemvtime(f,A,x,y,y0; seconds=0.015)
    setup=() -> (copyto!(y,y0); y)
    reps=max(size(A)...) <= 64 ? 32 : 1
    timed=z -> (for _ in 1:reps; Base.donotdelete(f(z)); end)
    bm=Chairmarks.benchmark(nothing,setup,timed,nothing;seconds,evals=1)
    return minimum(s.time for s in bm.samples)*1e9/reps,median(s.time for s in bm.samples)*1e9/reps,any(s.allocs>0 for s in bm.samples)
end

function gemvcase(io,checks,T,m,n,flag,beta; alg=nothing)
    rng=Xoshiro(17+m+n)
    A=rand(rng,T,m,n)
    x=rand(rng,T,flag=='N' ? n : m)
    y0=rand(rng,T,flag=='N' ? m : n)
    iszero(beta) && fill!(y0,T(NaN))
    y=copy(y0)
    a=T<:Complex ? T(0.6,0.2) : T(0.6)
    b=T(beta)
    old=z -> OLD.gemv!(flag,a,A,x,b,z)
    new=alg===nothing ? (z -> NEW.gemv!(flag,a,A,x,b,z)) : (z -> NEW.gemv!(flag,a,A,x,b,z,alg))
    selected=alg===nothing ? NEW.default_algorithm(NEW.gemv!,A,x,y) : alg
    ws=zeros(UInt8,NEW.gemv_workspace_size(T,length(y),length(x),selected))
    work=z -> NEW.gemv!(flag,a,A,x,b,z,ws,selected)
    expected=copy(y0);old(expected)
    config=alg===nothing ? "default" : join(typeof(alg).parameters,"x")
    for (name,f) in (("old",old),("new",new),("workspace",work))
        copyto!(y,y0);f(y)
        err=maximum(abs.(y-expected);init=zero(real(T)))
        tol=64eps(real(T))*max(length(x),1)*max(maximum(abs,expected;init=zero(real(T))),one(real(T)))
        println(checks,join((T,m,n,flag,beta,config,name,err<=tol,all(isequal.(y,expected)),err),','));flush(checks)
    end
    vars=(("old",old),("new",new),("workspace",work))
    for round in 1:4, (name,f) in (isodd(round) ? vars : reverse(vars))
        mn,md,alloc=gemvtime(f,A,x,y,y0)
        println(io,join((T,m,n,flag,beta,config,round,name,mn,md,alloc),','));flush(io)
    end
end

open(joinpath(@__DIR__,"gemv_checks.csv"),"w") do checks
    println(checks,"type,m,n,flag,beta,config,version,approx_match,bits_match,max_error")
    open(joinpath(@__DIR__,"gemv.csv"),"w") do io
        println(io,"type,m,n,flag,beta,config,round,version,min_ns,median_ns,allocated")
        for T in (Float64,ComplexF64), (m,n) in ((4,4),(31,17),(128,128),(512,512),(2048,512)), flag in ('N','T','C'), beta in (0.0,0.5)
            gemvcase(io,checks,T,m,n,flag,beta)
        end
        println("default gemv comparisons complete");flush(stdout)
        # Explicit supported unrolls at a row remainder below one full block.
        for (m,alg) in ((2,NEW.Vectorized{1,3}()),(23,NEW.Vectorized{8,3}()))
            gemvcase(io,checks,Float64,m,1,'N',0.0;alg)
        end
    end
end
println("gemv comparisons complete")
