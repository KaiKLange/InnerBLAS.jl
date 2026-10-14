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
    rng = StableRNG(931)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), k in (300, 600), n in (1, 2, 4, 5, 6, 7, 11, 12)
        A = randn(rng, T, k, k)
        for i in 1:k; A[i,i] = T(2k+2); end
        B0 = randn(rng, T, k, n); B = similar(B0)
        default = IB.default_algorithm(IB.trsm!, A, B).left
        expected = IB.trsm!('L', 'L', 'N', 'N', real(T)(0.75), A, copy(B0), IB.Reference())
        times = Dict("packed"=>Float64[], "unpacked"=>Float64[])
        algs = (default.packed, default.unpacked)
        workspaces = map(a -> zeros(UInt8, IB.trsm_workspace_size(T, 'L', k, n, a)), algs)
        for (alg,ws) in zip(algs,workspaces)
            @assert isequal(solve!('L','N',A,B0,B,ws,alg),expected)
            @assert allocated('L','N',A,B0,B,ws,alg)==0
        end
        for rep in 1:6, j in (isodd(rep) ? (1,2) : (2,1))
            alg,ws=algs[j],workspaces[j]
            t=Chairmarks.benchmark(() -> solve!('L','N',A,B0,B,ws,alg); seconds=0.02)
            push!(times[j==1 ? "packed" : "unpacked"],median(x.time for x in t.samples))
        end
        push!(rows,Dict("type"=>string(T),"k"=>k,"n"=>n,"seconds"=>times,
            "packed"=>string(algs[1]),"unpacked"=>string(algs[2])))
    end
    open(joinpath(@__DIR__,label*".toml"),"w") do io
        TOML.print(io,Dict("rows"=>rows,"load_before"=>before,"load_after"=>load_snapshot(),
            "julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"threads"=>Threads.nthreads(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "source_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level3/trsm/packed.jl")))));sorted=true)
    end
    println("128 bitwise and zero-allocation cases passed")
end
probe(only(ARGS))
