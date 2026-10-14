# julia --project=bench --check-bounds=auto end_to_end.jl baseline.toml
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
const IB = InnerBLAS
function probe(output)
    rng = StableRNG(916)
    rows = Dict{String,Any}[]
    load_before = load_snapshot()
    for T in (ComplexF32, ComplexF64), n in (7, 17, 31), k in (8, 16), beta in (zero(T), T(0.5))
        R = real(T)
        draw(m, n) = complex.(randn(rng, R, m, n), randn(rng, R, m, n))
        A, B, C = draw(k, n + 2), draw(n, k), draw(n + 2, n)
        alg = IB.Unpacked{32 ÷ sizeof(R),2,3,2}()
        alpha = T(0.7 + 0.2im)
        expected = IB.gemm!('T', 'T', alpha, A, B, beta, copy(C), IB.Reference())
        IB.gemm!('T', 'T', alpha, A, B, beta, C, alg)
        @assert isequal(C, expected)
        bench = Chairmarks.benchmark(() -> IB.gemm!('T', 'T', alpha, A, B, beta, C, alg); seconds=0.05)
        push!(rows, Dict("type"=>string(T), "m"=>n+2, "n"=>n, "k"=>k,
                         "beta"=>string(beta), "minimum_seconds"=>minimum(s.time for s in bench.samples),
                         "median_seconds"=>median(s.time for s in bench.samples)))
    end
    open(joinpath(@__DIR__, output), "w") do io
        TOML.print(io, Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "load_before"=>load_before, "load_after"=>load_snapshot(), "rows"=>rows,
            "tile_sha256"=>bytes2hex(sha256(read(joinpath(ROOT, "src/level3/gemm/tile.jl"))))); sorted=true)
    end
    println("24 TT products passed bitwise reference checks")
end
probe(only(ARGS))
