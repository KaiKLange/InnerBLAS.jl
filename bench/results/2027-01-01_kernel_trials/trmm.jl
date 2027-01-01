# Run with julia --startup-file=no -t1 --project=. trmm.jl from InnerBLAS.
# Compare the two shipped algorithms. Restore B before each timed call.
using InnerBLAS, Random, LinearAlgebra
const IB=InnerBLAS
BLAS.set_num_threads(1)
median(x)=sort(x)[(length(x)+1)÷2]
function timed(f,B,B0)
    copyto!(B,B0)
    start=time_ns()
    f()
    return (time_ns()-start)/1e3
end
function trial(m,n,seed)
    rng=Xoshiro(seed)
    A,B0=randn(rng,Float32,m,m),randn(rng,Float32,m,n)
    B=copy(B0)
    p=IB.gemm_profile(Float32,:default).packed
    a=IB.Fast()
    b=IB.Packed{4,2,6,1}(p.mc,p.kc,p.nc)
    scratch(alg)=zeros(UInt8,IB.trmm_workspace_size(Float32,'L',m,n,alg))
    wa,wb=scratch(a),scratch(b)
    run(alg,ws)=IB.trmm!('L','L','N','N',0.7f0,A,B,ws,alg)
    fast()=run(a,wa)
    narrow()=run(b,wb)
    timed(fast,B,B0)
    y=copy(B)
    timed(narrow,B,B0)
    @assert reinterpret(UInt32,vec(B))==reinterpret(UInt32,vec(y))
    copyto!(B,B0)
    @assert (@allocated fast()) == 0
    copyto!(B,B0)
    @assert (@allocated narrow()) == 0
    x,y=zeros(101),zeros(101)
    for i in eachindex(x)
        if isodd(i)
            x[i]=timed(fast,B,B0)
            y[i]=timed(narrow,B,B0)
        else
            y[i]=timed(narrow,B,B0)
            x[i]=timed(fast,B,B0)
        end
    end
    println(join((m,n,seed,median(x),median(y),round(median(y./x),digits=4),sum(y.<x)),","))
    flush(stdout)
end
println("m,n,seed,fast_us,narrow_us,paired_ratio,narrow_wins_of_101")
for seed in (145,146), (m,n) in ((128,128),(127,95),(129,129),(128,8),(256,256),(512,512))
    trial(m,n,seed)
end
