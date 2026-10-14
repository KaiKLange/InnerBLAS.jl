using SIMD: Vec, vload
using Random, Statistics, TOML, SHA, InteractiveUtils, Dates
const ROOT=normpath(joinpath(@__DIR__,"..","..",".."))
include(joinpath(ROOT,"bench","machine.jl"))
@generated function load_chains(::Type{Vec{W,T}}, x::Vector{T}, reps::Int, ::Val{K}, ::Val{INTEGER}) where {W,T,K,INTEGER}
    U=INTEGER ? (T===Float32 ? UInt32 : UInt64) : T
    V=Vec{W,U}; s=[Symbol(:s,j) for j in 1:K]
    init=[:($(s[j])=zero($V)) for j in 1:K]
    body=[:($(s[j]) += vload($V, p + $((j-1)*W*sizeof(T)))) for j in 1:K]
    result=reduce((a,b)->:($a+$b),s)
    return quote
        $(init...)
        GC.@preserve x for _ in 1:reps
            i=1
            while i+$K*$W-1<=length(x)
                p=Ptr{$U}(pointer(x,i))
                $(body...)
                i+=$K*$W
            end
        end
        return sum($result)
    end
end
@noinline function timed(V,x,reps,k,kind)
    start=time_ns(); value=load_chains(V,x,reps,k,kind)
    return (time_ns()-start)/1e9,value
end
function main()
    before=load_snapshot(); rows=Any[]
    configs=collect(Iterators.product((Float32,Float64),(16,32,64),(4,8,16,32),(false,true)))
    order=occursin("repeat",only(ARGS)) ? reverse(vec(configs)) : vec(configs)
    for (T,bytes,K,integer) in order
        W=bytes÷sizeof(T); V=Vec{W,T}; U=T===Float32 ? UInt32 : UInt64
        x=rand(Xoshiro(952),T,8192÷sizeof(T)); reps=2^22÷(length(x)÷W)
        value=load_chains(V,x,reps,Val(K),Val(integer))
        if integer
            @assert value===foldl(+,reinterpret(U,x);init=zero(U))*U(reps)
        else
            @assert isapprox(value,Float64(sum(x))*reps;rtol=T===Float32 ? 0.05 : 1e-9)
        end
        times=Float64[]
        for _ in 1:9
            seconds,v=timed(V,x,reps,Val(K),Val(integer)); @assert isequal(v,value)
            push!(times,seconds)
        end
        name="$(T)_$(bytes)_$(K)_$(integer)"
        open(joinpath(@__DIR__,name*".s"),"w") do io
            code_native(io,load_chains,(Type{V},Vector{T},Int,Val{K},Val{integer});debuginfo=:none)
        end
        push!(rows,Dict("type"=>string(T),"bytes"=>bytes,"chains"=>K,"integer"=>integer,"seconds"=>times,"loads_per_call"=>reps*length(x)÷W))
    end
    open(joinpath(@__DIR__,only(ARGS)*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"cpu"=>Sys.CPU_NAME,"julia"=>string(VERSION),"load_before"=>before,"load_after"=>load_snapshot(),"script_sha256"=>bytes2hex(sha256(read(@__FILE__))));sorted=true)
    end
    println("Validated ",length(rows)," load variants")
end
main()
