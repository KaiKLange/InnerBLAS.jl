using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@noinline function solve!(side, flag, A, B0, B, ws, alg)
    copyto!(B, B0)
    IB.trsm!(side, 'L', flag, 'N', real(eltype(A))(0.75), A, B, ws, alg)
    return B
end
allocated(args...) = @allocated solve!(args...)
function probe(label)
    rng = StableRNG(937)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), k in (8, 32, 96), n in (1, 6, 12), flag in ('N', 'T')
        A = randn(rng, T, k, k)
        for i in 1:k; A[i,i] = T(2k+2); end
        B0 = randn(rng, T, k, n); B = similar(B0)
        default = IB.default_algorithm(IB.trsm!, A, B).left
        expected = IB.trsm!('L', 'L', flag, 'N', real(T)(0.75), A, copy(B0), IB.Reference())
        times = Dict("packed"=>Float64[], "unpacked"=>Float64[])
        compilation = Dict{String,Any}[]
        algs = (default.packed, default.unpacked)
        workspaces = map(a -> zeros(UInt8, IB.trsm_workspace_size(T, 'L', k, n, a)), algs)
        for (alg,ws) in zip(algs,workspaces)
            first = @timed solve!('L',flag,A,B0,B,ws,alg)
            push!(compilation, Dict("seconds"=>first.time,"bytes"=>first.bytes))
            @assert isequal(B,expected)
            @assert allocated('L',flag,A,B0,B,ws,alg)==0
        end
        for rep in 1:6, j in (isodd(rep) ? (1,2) : (2,1))
            alg,ws=algs[j],workspaces[j]
            t=Chairmarks.benchmark(() -> solve!('L',flag,A,B0,B,ws,alg); seconds=0.015)
            push!(times[j==1 ? "packed" : "unpacked"],median(x.time for x in t.samples))
        end
        push!(rows,Dict("type"=>string(T),"k"=>k,"n"=>n,"flag"=>string(flag),"seconds"=>times,"first_calls"=>compilation,
            "packed"=>string(algs[1]),"unpacked"=>string(algs[2])))
    end
    open(joinpath(@__DIR__,label*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"load_before"=>before,"load_after"=>load_snapshot(),
            "julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "source_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level3/trsm/tile.jl")))));sorted=true)
    end
    println("144 bitwise and zero-allocation cases passed")
end
probe(only(ARGS))
