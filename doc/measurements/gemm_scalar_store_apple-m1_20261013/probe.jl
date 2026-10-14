# Run from the repository root: julia --project=bench probe.jl
using InnerBLAS, SIMD, Chairmarks, Statistics, InteractiveUtils, TOML, SHA
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
using Dates
@noinline function original!(::Val{W}, alpha::Real, beta::Real, y, i, rows,
                             acc::Vec{W,T}) where {W,T}
    for l in 1:rows
        t = iszero(beta) ? -zero(T) : beta * y[i + l - 1]
        y[i + l - 1] = IB.fma(alpha, acc[l], t)
    end
end
@noinline function original!(::Val{W}, alpha, beta, y, i, rows,
                             sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    for l in 1:rows
        t = iszero(beta) ? complex(-zero(R), -zero(R)) : IB.scale(beta, y[i + l - 1])
        y[i + l - 1] = IB.fma_axpy(alpha, complex(sr[l], si[l]), t)
    end
end
@noinline function candidate!(::Val{W}, alpha::Real, beta::Real, y, i, rows,
                              acc::Vec{W,T}) where {W,T}
    values = Tuple(acc)
    for l in 1:rows
        t = iszero(beta) ? -zero(T) : beta * y[i + l - 1]
        y[i + l - 1] = IB.fma(alpha, (@inbounds values[l]), t)
    end
end
@noinline function candidate!(::Val{W}, alpha, beta, y, i, rows,
                              sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
    re, im = Tuple(sr), Tuple(si)
    for l in 1:rows
        t = iszero(beta) ? complex(-zero(R), -zero(R)) : IB.scale(beta, y[i + l - 1])
        v = complex((@inbounds re[l]), (@inbounds im[l]))
        y[i + l - 1] = IB.fma_axpy(alpha, v, t)
    end
end
function probe()
    rows = Dict{String,Any}[]
    load_before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), bytes in (32, 64)
        R = real(T)
        W = bytes ÷ sizeof(R)
        accs = T <: Real ? (Vec{W,R}(R(0.3)),) : (Vec{W,R}(R(0.3)), Vec{W,R}(R(-0.2)))
        for count in (1, W ÷ 2, W - 1), beta in (zero(T), T(0.5))
            a, b = fill(T(0.2), 3, W + 2), fill(T(0.2), 3, W + 2)
            y, z = view(a, 2, :), view(b, 2, :)
            alpha = T <: Real ? T(0.7) : T(0.7 + 0.2im)
            args = (Val(W), alpha, beta, y, 2, count, accs...)
            other = (Val(W), alpha, beta, z, 2, count, accs...)
            original!(args...); candidate!(other...)
            @assert isequal(a, b)
            old = Chairmarks.benchmark(() -> original!(args...); seconds=0.03)
            new = Chairmarks.benchmark(() -> candidate!(other...); seconds=0.03)
            push!(rows, Dict("type"=>string(T), "width"=>W, "rows"=>count,
                             "beta"=>string(beta), "original_minimum"=>minimum(s.time for s in old.samples),
                             "candidate_minimum"=>minimum(s.time for s in new.samples),
                             "original_median"=>median(s.time for s in old.samples),
                             "candidate_median"=>median(s.time for s in new.samples)))
        end
    end
    open(joinpath(@__DIR__, "results.toml"), "w") do io
        TOML.print(io, Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
            "load_before"=>load_before, "load_after"=>load_snapshot(), "rows"=>rows,
            "tile_sha256"=>bytes2hex(sha256(read(joinpath(ROOT, "src/level3/gemm/tile.jl"))))); sorted=true)
    end
    println("48 scalar-store comparisons passed; results.toml written")
end
abspath(PROGRAM_FILE) == @__FILE__() && probe()
