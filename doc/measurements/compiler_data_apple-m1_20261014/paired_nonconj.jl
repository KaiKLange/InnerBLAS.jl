using InnerBLAS, Chairmarks, StableRNGs, Random, TOML, SHA, Dates
const ROOT=normpath(joinpath(@__DIR__,"..","..",".."))
push!(LOAD_PATH,ROOT)
include(joinpath(ROOT,"bench","machine.jl"))
const BASELINE=mktempdir() do directory
    cp(joinpath(ROOT,"src"),joinpath(directory,"src"))
    command=Cmd(Cmd(["patch","--batch","-R","-p1","-i",joinpath(@__DIR__,"complexf32_nonconj.patch")]);dir=directory)
    run(pipeline(command;stdout=devnull))
    parent=Module(:TrsmBaseline)
    Base.include(parent,joinpath(directory,"src","InnerBLAS.jl"))
    Base.invokelatest(getproperty,parent,:InnerBLAS)
end
@noinline function solve!(kernel,uplo,flag,diag,A,B0,B,ws,alg)
    copyto!(B,B0)
    kernel('L',uplo,flag,diag,0.75,A,B,ws,alg)
    return B
end
allocated(args...)=@allocated solve!(args...)
function main()
    rng=StableRNG(956);rows=Any[];before=load_snapshot()
    for T in (ComplexF32,Float64), (m,n) in ((7,1),(17,5),(64,6),(96,12),(129,7)),
        uplo in ('L','U'), flag in ('N','T','C'), diag in ('N','U'), path in (:packed,:unpacked)
        A=randn(rng,T,m,m)./T(4m);B0=randn(rng,T,m,n);B=similar(B0)
        for i in 1:m;A[i,i]=T(2);end
        expected=InnerBLAS.trsm!('L',uplo,flag,diag,0.75,A,copy(B0),InnerBLAS.Reference())
        choices=Any[]
        for mod in (BASELINE,InnerBLAS)
            alg=getproperty(mod.default_algorithm(mod.trsm!,A,B).left,path)
            ws=zeros(UInt8,mod.trsm_workspace_size(T,'L',m,n,alg))
            @assert isequal(solve!(mod.trsm!,uplo,flag,diag,A,B0,B,ws,alg),expected)
            @assert allocated(mod.trsm!,uplo,flag,diag,A,B0,B,ws,alg)==0
            push!(choices,(mod.trsm!,ws,alg))
        end
        times=[Float64[],Float64[]]
        for round in 1:7, index in (isodd(round) ? (1,2) : (2,1))
            kernel,ws,alg=choices[index]
            t=@be solve!($kernel,$uplo,$flag,$diag,$A,$B0,$B,$ws,$alg) seconds=0.003 evals=16
            push!(times[index],minimum(t).time)
        end
        push!(rows,Dict("type"=>string(T),"m"=>m,"n"=>n,"uplo"=>string(uplo),"flag"=>string(flag),"diag"=>string(diag),"path"=>string(path),"baseline_seconds"=>times[1],"candidate_seconds"=>times[2]))
    end
    open(joinpath(@__DIR__,"paired_nonconj.toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),"load_before"=>before,"load_after"=>load_snapshot(),"script_sha256"=>bytes2hex(sha256(read(@__FILE__))),"patch_sha256"=>bytes2hex(sha256(read(joinpath(@__DIR__,"complexf32_nonconj.patch")))));sorted=true)
    end
    println("Validated ",2length(rows)," paired algorithm cases")
end
main()
