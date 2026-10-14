using TOML, SHA, Statistics
const ROOT=normpath(joinpath(@__DIR__,"..","..",".."))
include(joinpath(ROOT,"bench","common.jl"))
include(joinpath(ROOT,"bench","calibration.jl"))
@noinline function timed(f::F) where F
    start=time_ns(); value=f(); return (time_ns()-start)/1e9,value
end
function main()
    rows=Any[]; before=load_snapshot()
    for T in (Float32,Float64), bytes in (16,32,64)
        W=bytes÷sizeof(T); calibration=load_calibration(T,W,1)
        K=calibration["chains"]; x=rand(Xoshiro(954),T,8192÷sizeof(T))
        reps=2^22÷(length(x)÷W); V=Vec{W,T}; U=T===Float32 ? UInt32 : UInt64
        old=()->load_sum(V,x,reps); new=()->integer_load_sum(V,x,reps,Val(K))
        @assert new()===foldl(+,reinterpret(U,x);init=zero(U))*U(reps)
        @assert isapprox(old(),Float64(sum(x))*reps;rtol=T===Float32 ? 0.05 : 1e-9)
        timed(old);timed(new); times=[Float64[],Float64[]]
        for round in 1:9, j in (isodd(round) ? (1,2) : (2,1))
            seconds,value=timed(j==1 ? old : new)
            @assert isfinite(value)
            push!(times[j],seconds)
        end
        push!(rows,Dict("type"=>string(T),"bytes"=>bytes,"calibration"=>calibration,
            "baseline_seconds"=>times[1],"selected_seconds"=>times[2],
            "median_paired_ratio"=>median(times[2]./times[1])))
    end
    open(joinpath(@__DIR__,only(ARGS)*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),
            "fma_denominator_gflops"=>1,"fma_denominator_scope"=>"synthetic; compare load rates only",
            "load_before"=>before,"load_after"=>load_snapshot(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "calibration_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"bench","calibration.jl")))));sorted=true)
    end
    println("Validated six production calibration cases")
end
main()
