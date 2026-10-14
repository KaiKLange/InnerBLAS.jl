using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@noinline function solve!(flag, A, B0, B, alg)
    copyto!(B,B0)
    IB.trsm!('R','L',flag,'N',real(eltype(A))(0.75),A,B,alg)
    return B
end
allocated(args...) = @allocated solve!(args...)
function probe(label)
    rng=StableRNG(934); rows=Dict{String,Any}[]; before=load_snapshot()
    for T in (Float32,Float64,ComplexF32,ComplexF64), m in (7,64), n in (5,6,11,12,65), flag in ('N','T','C')
        A=randn(rng,T,n,n); for i in 1:n; A[i,i]=T(2n+2); end
        B0=randn(rng,T,m,n); B=similar(B0)
        base=IB.default_algorithm(IB.trsm!,A,B).right.unpacked
        W,R,NR,KU=typeof(base).parameters[1:4]
        expected=IB.trsm!('R','L',flag,'N',real(T)(0.75),A,copy(B0),IB.Reference())
        for alg in (base,IB.Unpacked{W,R,6,KU}())
            @assert isequal(solve!(flag,A,B0,B,alg),expected)
            @assert allocated(flag,A,B0,B,alg)==0
            times=Float64[]
            for rep in 1:4
                t=Chairmarks.benchmark(() -> solve!(flag,A,B0,B,alg);seconds=0.02)
                push!(times,median(x.time for x in t.samples))
            end
            push!(rows,Dict("type"=>string(T),"m"=>m,"n"=>n,"flag"=>string(flag),"NR"=>typeof(alg).parameters[3],"seconds"=>times))
        end
    end
    open(joinpath(@__DIR__,label*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),
            "load_before"=>before,"load_after"=>load_snapshot(),"threads"=>Threads.nthreads(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "source_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level3/trsm/unpacked.jl")))));sorted=true)
    end
    println("240 right-solve bitwise and zero-allocation cases passed")
end
probe(only(ARGS))
