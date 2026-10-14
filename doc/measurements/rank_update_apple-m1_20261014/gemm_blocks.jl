using InnerBLAS, Chairmarks, StableRNGs, Random, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT,"bench","machine.jl"))
@noinline function product!(fa,fb,A,B,C0,C,ws,alg)
    copyto!(C,C0)
    if ws === nothing
        IB.gemm!(fa,fb,0.75,A,B,0.25,C,alg)
    else
        IB.gemm!(fa,fb,0.75,A,B,0.25,C,ws,alg)
    end
    return C
end
allocated(args...) = @allocated product!(args...)
function probe(label)
    rng=StableRNG(942); rows=Any[]; before=load_snapshot()
    for T in (Float32,Float64,ComplexF32,ComplexF64), (m,n,k) in
        ((7,5,13),(64,64,13),(64,64,257),(129,65,257)),
        (fa,fb) in (('N','N'),('T','N'),('N','T'),('T','T'))
        A=randn(rng,T,fa=='N' ? (m,k) : (k,m))
        B=randn(rng,T,fb=='N' ? (k,n) : (n,k))
        C0=randn(rng,T,m,n); C=similar(C0)
        bysize=IB.default_algorithm(IB.gemm!,A,B,C)
        expected=copy(C0)
        for pc in 1:bysize.packed.kc:k
            stop=min(pc+bysize.packed.kc-1,k)
            a=fa=='N' ? view(A,:,pc:stop) : view(A,pc:stop,:)
            b=fb=='N' ? view(B,pc:stop,:) : view(B,:,pc:stop)
            IB.gemm!(fa,fb,0.75,a,b,pc==1 ? 0.25 : 1.0,expected,IB.Reference())
        end
        for (name,alg,ws) in (("packed",bysize.packed,zeros(UInt8,IB.gemm_workspace_size(T,m,n,k,bysize.packed))),
                              ("unpacked_blocks",bysize,nothing))
            product!(fa,fb,A,B,C0,C,ws,alg)
            @assert isequal(C,expected)
            @assert allocated(fa,fb,A,B,C0,C,ws,alg)==0
            times=Float64[]
            for _ in 1:5
                t=@be product!($fa,$fb,$A,$B,$C0,$C,$ws,$alg) seconds=0.003 evals=16
                push!(times,minimum(t).time)
            end
            push!(rows,Dict("type"=>string(T),"m"=>m,"n"=>n,"k"=>k,
                "fa"=>string(fa),"fb"=>string(fb),"path"=>name,"seconds"=>times))
        end
    end
    record=Dict("julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
        "load_before"=>before,"load_after"=>load_snapshot(),"rows"=>rows,
        "sources"=>Dict(f=>bytes2hex(sha256(read(joinpath(ROOT,f)))) for f in
            ("src/level3/gemm/packed.jl","src/level3/gemm/unpacked.jl")),
        "script_sha256"=>bytes2hex(sha256(read(@__FILE__))))
    open(joinpath(@__DIR__,"gemm_"*label*".toml"),"w") do io;TOML.print(io,record;sorted=true);end
    println("Validated ",length(rows)," GEMM cases")
end
probe(only(ARGS))
