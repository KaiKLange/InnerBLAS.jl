using InnerBLAS, Chairmarks, StableRNGs, Random, TOML, SHA, Dates
const ROOT = normpath(joinpath(@__DIR__,"..","..",".."))
push!(LOAD_PATH, ROOT) # Resolve the source-loaded module's declared dependencies.
include(joinpath(ROOT,"bench","machine.jl"))
# Load both source variants in separate modules; the working tree is untouched.
const BASELINE = mktempdir() do directory
    cp(joinpath(ROOT,"src"),joinpath(directory,"src"))
    command = Cmd(Cmd(["patch","--batch","-R","-p1","-i",joinpath(@__DIR__,"final.patch")]);dir=directory)
    run(pipeline(command;stdout=devnull))
    parent = Module(:RankBaseline)
    Base.include(parent,joinpath(directory,"src","InnerBLAS.jl"))
    Base.invokelatest(getproperty,parent,:InnerBLAS)
end
@noinline function update!(kernel,uplo,flag,A,initial,C,ws,alg)
    copyto!(C,initial)
    if ws === nothing
        kernel(uplo,flag,0.75,A,0.25,C,alg)
    else
        kernel(uplo,flag,0.75,A,0.25,C,ws,alg)
    end
    return C
end
allocated(args...) = @allocated update!(args...)
function probe()
    rng=StableRNG(943);rows=Any[];before=load_snapshot()
    for T in (Float32,Float64,ComplexF32,ComplexF64), file in (:default,:neon,:avx512),
        n in (3,29,64,192), uplo in ('L','U'), flag in ('N',T <: Complex ? 'C' : 'T')
        k=n<96 ? 17 : 64
        A=randn(rng,T,flag=='N' ? (n,k) : (k,n));initial=randn(rng,T,n,n);C=similar(initial)
        for path in (:packed,:unpacked)
            choices=Any[]
            for mod in (BASELINE,InnerBLAS)
                profile=file==:default ? mod.default_algorithm(mod.syrk!,A,C) : mod.gemm_profile(T,file)
                algorithm=getproperty(profile,path)
                ws=path==:packed ? zeros(UInt8,mod.syrk_workspace_size(T,n,k,algorithm)) : nothing
                kernel=T <: Complex ? mod.herk! : mod.syrk!
                push!(choices,(kernel,ws,algorithm))
            end
            expected=update!(T <: Complex ? InnerBLAS.herk! : InnerBLAS.syrk!,uplo,flag,A,
                             initial,similar(initial),nothing,InnerBLAS.Reference())
            for (kernel,ws,alg) in choices
                @assert isequal(update!(kernel,uplo,flag,A,initial,C,ws,alg),expected)
                @assert allocated(kernel,uplo,flag,A,initial,C,ws,alg)==0
            end
            times=[Float64[],Float64[]]
            for round in 1:7, index in (isodd(round) ? (1,2) : (2,1))
                kernel,ws,alg=choices[index]
                t=@be update!($kernel,$uplo,$flag,$A,$initial,$C,$ws,$alg) seconds=0.005 evals=16
                push!(times[index],minimum(t).time)
            end
            push!(rows,Dict("type"=>string(T),"file"=>string(file),"n"=>n,"k"=>k,
                "uplo"=>string(uplo),"flag"=>string(flag),"path"=>string(path),
                "baseline_seconds"=>times[1],"final_seconds"=>times[2]))
        end
    end
    record=Dict("julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
        "load_before"=>before,"load_after"=>load_snapshot(),"rows"=>rows,
        "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
        "patch_sha256"=>bytes2hex(sha256(read(joinpath(@__DIR__,"final.patch")))))
    open(joinpath(@__DIR__,"paired.toml"),"w") do io;TOML.print(io,record;sorted=true);end
    println("Validated ",2length(rows)," paired algorithm cases")
end
get(ENV,"RANK_SETUP_ONLY","0") == "1" || probe()
