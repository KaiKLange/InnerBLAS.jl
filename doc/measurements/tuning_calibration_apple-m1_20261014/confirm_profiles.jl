using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT,"bench","machine.jl"))
@noinline function solve!(flag, uplo, A, B0, B, alg)
    copyto!(B,B0)
    IB.trsm!('R',uplo,flag,'N',0.75,A,B,alg)
end
@noinline function product!(flag,A,B,C,ws,alg)
    IB.gemm!(flag,'N',1,A,B,0,C,ws,alg)
end
allocated(f,args...) = @allocated f(args...)
function samples!(rows, funcs, labels, info)
    times=[Float64[] for _ in funcs]
    for round in 1:7
        for j in (isodd(round) ? eachindex(funcs) : reverse(eachindex(funcs)))
            t=Chairmarks.benchmark(funcs[j]; seconds=0.004, evals=8)
            push!(times[j],minimum(t).time)
        end
    end
    for j in eachindex(funcs)
        push!(rows,merge(info,Dict("candidate"=>labels[j],"seconds"=>times[j])))
    end
end
function main()
    rng=StableRNG(953); rows=Any[]; before=load_snapshot()
    for T in (ComplexF32,ComplexF64), (m,n,k) in ((17,23,37),(65,97,129),(160,80,384),(384,384,511)), flag in ('N','C')
        W=32÷sizeof(real(T)); A=randn(rng,T,flag=='N' ? (m,k) : (k,m)); B=randn(rng,T,k,n)
        expected=zeros(T,m,n)
        for pc in 1:IB.PROFILE_KC:k
            stop=min(pc+IB.PROFILE_KC-1,k)
            a=flag=='N' ? view(A,:,pc:stop) : view(A,pc:stop,:)
            IB.gemm!(flag,'N',1,a,view(B,pc:stop,:),pc==1 ? 0 : 1,expected,IB.Reference())
        end
        fs=Any[]; labels=String[]
        for (R,NR) in ((2,4),(1,6),(3,4),(2,6))
            alg=last(IB.profile_algorithms(T,(32,R,NR,1),IB.row_block_bytes(T,:neon)))
            C=similar(expected); ws=zeros(UInt8,IB.gemm_workspace_size(T,m,n,k,alg))
            product!(flag,A,B,C,ws,alg)
            @assert isequal(C,expected)
            @assert allocated(product!,flag,A,B,C,ws,alg)==0
            push!(fs,let C=C, ws=ws, alg=alg; ()->product!(flag,A,B,C,ws,alg); end)
            push!(labels,"$(R)x$(NR)")
        end
        samples!(rows,fs,labels,Dict("kind"=>"gemm","type"=>string(T),"m"=>m,"n"=>n,"k"=>k,"flag"=>string(flag)))
    end
    record=Dict("cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),"load_before"=>before,"load_after"=>load_snapshot(),"rows"=>rows,"script_sha256"=>bytes2hex(sha256(read(@__FILE__))),"sources"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in ("src/tuning.jl","src/level3/trsm/unpacked.jl","src/level3/gemm/packed.jl")))
    open(joinpath(@__DIR__,only(ARGS)*".toml"),"w") do io; TOML.print(io,record;sorted=true); end
    println("Validated ",length(rows)," tile cases, bitwise and zero allocation")
end
main()
