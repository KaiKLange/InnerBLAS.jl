using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT=normpath(joinpath(@__DIR__,"..","..",".."))
include(joinpath(ROOT,"bench","machine.jl"))
@noinline function solve!(flag,A,B0,B,ws,alg)
    copyto!(B,B0)
    IB.trsm!('R',flag == 'N' ? 'U' : 'L',flag,'N',real(eltype(A))(0.75),A,B,ws,alg)
    return B
end
allocated(args...)=@allocated solve!(args...)
function probe(label)
    rng=StableRNG(935); rows=Dict{String,Any}[]; before=load_snapshot()
    for T in (Float32,Float64,ComplexF32,ComplexF64), k in (128,256,512), m in (16,192), pad in (0,1), flag in ('N','T','C')
        owner=randn(rng,T,k+pad,k); A=view(owner,1:k,:)
        for i in 1:k; A[i,i]=T(2k+2); end
        B0=randn(rng,T,m,k); B=similar(B0)
        alg=IB.default_algorithm(IB.trsm!,A,B).right.packed
        ws=zeros(UInt8,IB.trsm_workspace_size(T,'R',m,k,alg))
        expected=IB.trsm!('R',flag == 'N' ? 'U' : 'L',flag,'N',real(T)(0.75),A,copy(B0),IB.Reference())
        @assert isequal(solve!(flag,A,B0,B,ws,alg),expected)
        @assert allocated(flag,A,B0,B,ws,alg)==0
        times=Float64[]
        for rep in 1:4
            t=Chairmarks.benchmark(() -> solve!(flag,A,B0,B,ws,alg);seconds=0.025)
            push!(times,median(x.time for x in t.samples))
        end
        push!(rows,Dict("type"=>string(T),"k"=>k,"m"=>m,"pad"=>pad,"flag"=>string(flag),"seconds"=>times))
    end
    open(joinpath(@__DIR__,label*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),
            "load_before"=>before,"load_after"=>load_snapshot(),"threads"=>Threads.nthreads(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "source_sha256"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in ("src/level3/trsm/packed.jl","src/level3/trsm/unpacked.jl")));sorted=true)
    end
    println("144 right-stride bitwise and zero-allocation cases passed")
end
probe(only(ARGS))
