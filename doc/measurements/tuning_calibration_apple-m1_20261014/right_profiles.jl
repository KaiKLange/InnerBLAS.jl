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
    rng=StableRNG(951); rows=Any[]; before=load_snapshot()
    for T in (ComplexF32,ComplexF64), (m,n) in ((7,7),(32,32),(64,64),(129,65),(64,192)), flag in ('N','T','C'), uplo in ('L','U')
        W=32÷sizeof(real(T)); A=randn(rng,T,n,n); B0=randn(rng,T,m,n)
        for i in 1:n; A[i,i]=T(2n+2); end
        algs=(IB.Unpacked{W,2,4,1}(),IB.Unpacked{W,1,6,1}())
        expected=IB.trsm!('R',uplo,flag,'N',0.75,A,copy(B0),IB.Reference())
        fs=Any[]
        for alg in algs
            B=similar(B0); solve!(flag,uplo,A,B0,B,alg)
            @assert isequal(B,expected)
            @assert allocated(solve!,flag,uplo,A,B0,B,alg)==0
            push!(fs,let B=B, alg=alg; ()->solve!(flag,uplo,A,B0,B,alg); end)
        end
        samples!(rows,fs,["2x4","1x6"],Dict("kind"=>"trsm","type"=>string(T),"m"=>m,"n"=>n,"flag"=>string(flag),"uplo"=>string(uplo)))
    end
    record=Dict("cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),"load_before"=>before,"load_after"=>load_snapshot(),"rows"=>rows,"script_sha256"=>bytes2hex(sha256(read(@__FILE__))),"sources"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in ("src/tuning.jl","src/level3/trsm/unpacked.jl","src/level3/gemm/packed.jl")))
    open(joinpath(@__DIR__,only(ARGS)*".toml"),"w") do io; TOML.print(io,record;sorted=true); end
    println("Validated ",length(rows)," tile cases, bitwise and zero allocation")
end
main()
