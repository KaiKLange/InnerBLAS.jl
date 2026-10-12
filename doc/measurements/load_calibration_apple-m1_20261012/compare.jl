# Compare the floating-point load calibration with integer accumulation.
# From the repository root:
# julia --startup-file=no --project=bench doc/measurements/load_calibration_apple-m1_20261012/compare.jl
using SIMD: Vec, vload
using Random, Statistics, TOML, SHA, InteractiveUtils

function float_load_sum(::Type{Vec{W,T}}, x::Vector{T}, reps::Int) where {W,T}
    z = zero(Vec{W,T})
    s1 = s2 = s3 = s4 = s5 = s6 = s7 = s8 = z
    n = length(x)
    GC.@preserve x for _ in 1:reps
        i = 1
        while i + 8W - 1 <= n
            p = pointer(x, i)
            s1 += vload(Vec{W,T}, p)
            s2 += vload(Vec{W,T}, p + W * sizeof(T))
            s3 += vload(Vec{W,T}, p + 2W * sizeof(T))
            s4 += vload(Vec{W,T}, p + 3W * sizeof(T))
            s5 += vload(Vec{W,T}, p + 4W * sizeof(T))
            s6 += vload(Vec{W,T}, p + 5W * sizeof(T))
            s7 += vload(Vec{W,T}, p + 6W * sizeof(T))
            s8 += vload(Vec{W,T}, p + 7W * sizeof(T))
            i += 8W
        end
    end
    return Float64(sum(((s1 + s2) + (s3 + s4)) + ((s5 + s6) + (s7 + s8))))
end

function integer_load_sum(::Type{Vec{W,T}}, x::Vector{T}, reps::Int) where {W,T}
    U = T === Float32 ? UInt32 : UInt64
    V = Vec{W,U}
    z = zero(V)
    s1 = s2 = s3 = s4 = s5 = s6 = s7 = s8 = z
    n = length(x)
    GC.@preserve x for _ in 1:reps
        i = 1
        while i + 8W - 1 <= n
            p = Ptr{U}(pointer(x, i))
            s1 += vload(V, p)
            s2 += vload(V, p + W * sizeof(T))
            s3 += vload(V, p + 2W * sizeof(T))
            s4 += vload(V, p + 3W * sizeof(T))
            s5 += vload(V, p + 4W * sizeof(T))
            s6 += vload(V, p + 5W * sizeof(T))
            s7 += vload(V, p + 6W * sizeof(T))
            s8 += vload(V, p + 7W * sizeof(T))
            i += 8W
        end
    end
    return sum(((s1 + s2) + (s3 + s4)) + ((s5 + s6) + (s7 + s8)))
end

@noinline function timed(f::F, ::Type{V}, x, reps) where {F,V}
    t0 = time_ns()
    value = f(V, x, reps)
    elapsed = (time_ns() - t0) / 1e9
    return elapsed, value
end

function measure(::Type{T}, W) where {T}
    V = Vec{W,T}
    U = T === Float32 ? UInt32 : UInt64
    x = rand(Xoshiro(2701), T, 8192 ÷ sizeof(T))
    loads = 8 * (length(x) ÷ (8W))
    reps = max(1, 2^24 ÷ loads)
    expected = foldl(+, reinterpret(U, x); init=zero(U)) * U(reps)
    @assert integer_load_sum(V, x, reps) === expected
    @assert isapprox(float_load_sum(V, x, reps), Float64(sum(x)) * reps;
                     rtol=T === Float32 ? 0.05 : 1e-9)
    timed(float_load_sum, V, x, reps)
    timed(integer_load_sum, V, x, reps)
    floating, integer = Float64[], Float64[]
    sink = zero(U)
    for round in 1:12
        order = isodd(round) ? (float_load_sum, integer_load_sum) :
                              (integer_load_sum, float_load_sum)
        for f in order
            seconds, value = timed(f, V, x, reps)
            if f === float_load_sum
                push!(floating, seconds)
                @assert isfinite(value)
            else
                push!(integer, seconds)
                sink ⊻= value
            end
        end
    end
    row = Dict("type"=>string(T), "width"=>W, "reps"=>reps,
               "loads_per_call"=>loads * reps, "float_seconds"=>floating,
               "integer_seconds"=>integer,
               "integer_over_float_min"=>minimum(integer)/minimum(floating),
               "integer_over_float_median"=>median(integer)/median(floating),
               "checksum_sink"=>string(sink))
    println(T, " W=", W, " integer/float min=", round(row["integer_over_float_min"]; digits=3),
            " median=", round(row["integer_over_float_median"]; digits=3))
    return row
end

Sys.ARCH === :aarch64 || error("This record is an AArch64 measurement")
Base.JLOptions().check_bounds == 1 && error("Use automatic bounds checks")
versioninfo()
rows = [measure(T, W) for (T, widths) in ((Float64, (2, 4, 8)), (Float32, (4, 8, 16)))
                       for W in widths]
metadata = Dict("julia"=>string(VERSION), "cpu"=>Sys.CPU_NAME,
                "source_commit"=>strip(read(`git rev-parse HEAD`, String)),
                "calibration_source_sha256"=>bytes2hex(sha256(read("bench/calibration.jl"))),
                "bounds_check"=>Int(Base.JLOptions().check_bounds),
                "threads"=>Threads.nthreads(), "rows"=>rows)
output = isempty(ARGS) ? joinpath(@__DIR__, "results.toml") : only(ARGS)
open(output, "w") do io
    TOML.print(io, metadata; sorted=true)
end
