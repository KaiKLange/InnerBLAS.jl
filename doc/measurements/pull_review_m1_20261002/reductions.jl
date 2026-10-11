# Args: snapshot of 207e3e0, snapshot of f4b7052 (both contain src/).
include(joinpath(@__DIR__, "benchmark_common.jl"))
module Historical
    include(joinpath(ARGS[2], "src", "InnerBLAS.jl"))
end
open(joinpath(@__DIR__,"reductions_checks.csv"),"w") do checks
    println(checks,"kernel,type,n,stride,offset,profile,bits_match")
    open(joinpath(@__DIR__,"reductions.csv"),"w") do io
        println(io,"kernel,type,n,stride,offset,profile,round,version,min_ns,median_ns,allocated")
        for T in (Float64,ComplexF64,Float32,ComplexF32), k in (:dotc,:asum,:iamax,:nrm2), n in (7,100,512,4096,65536), offset in (0,sizeof(T))
            measure(io,checks,k,T,n,1,offset,"random")
        end
        println("contiguous reductions complete");flush(stdout)
        for T in (Float64,ComplexF64,Float32,ComplexF32), k in (:dotc,:asum,:nrm2), n in (7,4096)
            measure(io,checks,k,T,n,2,0,"random")
        end
        for T in (Float64,ComplexF64), n in (4096,65536)
            measure(io,checks,:nrm2,T,n,1,0,"small")
        end
    end
end
open(joinpath(@__DIR__,"nrm2_historical.csv"),"w") do io
    println(io,"type,n,profile,round,version,min_ns,median_ns,allocated")
    for T in (Float64,ComplexF64,Float32,ComplexF32), n in (4096,65536), profile in ("random","small")
        x=operand(Xoshiro(17+n),T,n,1,0)
        profile=="small" && (x .*= sqrt(floatmin(real(T))))
        variants=(("historical",Historical.InnerBLAS.nrm2),("previous",OLD.nrm2),("current",NEW.nrm2))
        for round in 1:4, (label,f) in (isodd(round) ? variants : reverse(variants))
            mn,md,alloc=timecase(f,Val(:nrm2),x,x;seconds=0.025)
            println(io,join((T,n,profile,round,label,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
end
open(joinpath(@__DIR__,"metadata.toml"),"w") do io
    TOML.print(io,Dict("baseline"=>"207e3e0b13a00582571762b84e9035d795f61811",
        "historical"=>"f4b705217ad73de04e0e66b5aeb503e823ea41dd",
        "current"=>strip(read(`git -C $ROOT rev-parse HEAD`,String)),"cpu"=>Sys.CPU_NAME,
        "julia"=>string(VERSION),"time_utc"=>string(now(UTC)),"rounds"=>4,
        "threads"=>Threads.nthreads(),"blas_threads"=>BLAS.get_num_threads(),
        "power"=>read(`pmset -g custom`,String),"pinning"=>"none"))
end
println("reduction comparisons complete")
