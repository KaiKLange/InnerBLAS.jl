using InnerBLAS, Chairmarks, StableRNGs, Random, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__,"..","..",".."))
include(joinpath(ROOT,"bench","machine.jl"))
@noinline function update!(uplo,A,C,ws,alg)
    if ws === nothing
        IB.syrk!(uplo,'T',1f0,A,0f0,C,alg)
    else
        IB.syrk!(uplo,'T',1f0,A,0f0,C,ws,alg)
    end
    return C
end
allocated(args...) = @allocated update!(args...)
function probe()
    rows=Any[];before=load_snapshot();alg=IB.gemm_profile(Float32,:neon).bysize
    for (set,seed) in (("train",944),("validate",945),("holdout",946))
        rng=StableRNG(seed)
        shapes=[isodd(i) ? (round(Int,exp(rand(rng)*log(768))),round(Int,exp(rand(rng)*log(768)))) :
                           (rand(rng,48:288),rand(rng,16:384)) for i in 1:80]
        set=="holdout" && append!(shapes,[(n,k) for n in (48,64,96,128,192,256) for k in (8,32,64,256)])
        for (index,(n,k)) in enumerate(shapes)
            uplo=isodd(index) ? 'L' : 'U'
            A=randn(rng,Float32,k,n);C=zeros(Float32,n,n)
            ws=zeros(UInt8,IB.syrk_workspace_size(Float32,n,k,alg.packed))
            expected=copy(update!(uplo,A,C,nothing,alg))
            @assert isequal(update!(uplo,A,C,ws,alg.packed),expected)
            @assert allocated(uplo,A,C,nothing,alg)==0
            @assert allocated(uplo,A,C,ws,alg.packed)==0
            times=[Float64[],Float64[]]
            choices=((nothing,alg),(ws,alg.packed))
            for round in 1:5, j in (isodd(round) ? (1,2) : (2,1))
                workspace,algorithm=choices[j]
                t=@be update!($uplo,$A,$C,$workspace,$algorithm) seconds=0.006 evals=16
                push!(times[j],minimum(t).time)
            end
            push!(rows,Dict("set"=>set,"n"=>n,"k"=>k,"uplo"=>string(uplo),
                "unpacked"=>times[1],"packed"=>times[2]))
        end
        println(set," complete");flush(stdout)
    end
    record=Dict("julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
        "load_before"=>before,"load_after"=>load_snapshot(),"rows"=>rows,
        "script_sha256"=>bytes2hex(sha256(read(@__FILE__))))
    open(joinpath(@__DIR__,"neon_threshold.toml"),"w") do io;TOML.print(io,record;sorted=true);end
    println("Validated ",2length(rows)," threshold algorithm cases")
end
probe()
