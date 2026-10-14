using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
using InteractiveUtils: code_native
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
@generated function binary_tail!(::Val{W}, ::Val{R}, ::Val{L}, alpha, A, x, beta, y, n) where {W,R,L}
    widths = fill(W, R)
    w = W ÷ 2
    while w > 0
        L & w != 0 && push!(widths, w)
        w ÷= 2
    end
    init, steps, stores = Expr[], Expr[], Expr[]
    offset = 1
    for (index, width) in enumerate(widths)
        acc = Symbol(:acc, index)
        push!(init, :($acc = zero(IB.Vec{$width,T})))
        push!(steps, :($acc = IB.fma(IB.aget(IB.UnitStride(), IB.Vec{$width,T}, A, $offset, j), IB.Vec{$width,T}(x[j]), $acc)))
        push!(stores, :(IB.store_block!(IB.UnitStride(), Val($width), alpha, beta, y, $offset, $acc)))
        offset += width
    end
    return quote
        $(Expr(:meta, :inline))
        T = eltype(A)
        $(init...)
        IB.@nounroll for j in 1:n
            $(steps...)
        end
        $(stores...)
        return nothing
    end
end
@generated function choose_tail!(w::Val{W}, r::Val{R}, alpha, A, x, beta, y, n, tail) where {W,R}
    branches = [:(tail == $l && return binary_tail!(w, r, Val($l), alpha, A, x, beta, y, n)) for l in 0:(W - 1)]
    return quote
        $(Expr(:meta, :inline))
        $(branches...)
        error("tail outside vector width")
    end
end
@noinline function rest!(::Val{M}, w::Val{W}, r::Val{R}, alpha, A, x, beta, y, tail) where {M,W,R}
    GC.@preserve A x y begin
        a, xa, ya = IB.ColumnAddress(A), IB.Contiguous(x), IB.Contiguous(y)
        if M == :masked
            IB.gemv_n_partial!(w, r, alpha, a, xa, beta, ya, 1, size(A, 2), tail)
        else
            choose_tail!(w, r, alpha, a, xa, beta, ya, size(A, 2), tail)
        end
    end
    return y
end
allocated(args...) = @allocated rest!(args...)
function probe()
    rng = StableRNG(930)
    checks = 0
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64), W in (4, 8, 16), R in (0, 1, 2),
        tail in 1:(W - 1), n in (1, 3, 17), beta in (zero(T), T(0.3))
        m = R * W + tail
        A, x = randn(rng, T, m, n), randn(rng, T, n)
        y0 = iszero(beta) ? fill(T(NaN), m) : randn(rng, T, m)
        alpha = T(-0.7)
        expected = IB.gemv!('N', alpha, A, x, beta, copy(y0), IB.Reference())
        for mode in (:masked, :binary)
            y = copy(y0)
            rest!(Val(mode), Val(W), Val(R), alpha, A, x, beta, y, tail)
            @assert isequal(y, expected) (T, W, R, tail, n, beta, mode)
            @assert allocated(Val(mode), Val(W), Val(R), alpha, A, x, beta, y, tail) == 0
            checks += 1
        end
    end
    for T in (Float32, Float64), m in (7, 23), n in (32, 256, 1024)
        W = 64 ÷ sizeof(T)
        R, tail = divrem(m, W)
        R == 0 && (W = nextpow(2, m); tail = m)
        A, x, y = randn(rng, T, m, n), randn(rng, T, n), zeros(T, m)
        native = Dict{String,Int}()
        if n == 32
            for mode in (:masked, :binary)
                io = IOBuffer()
                code_native(io, rest!, Tuple{typeof(Val(mode)),typeof(Val(W)),typeof(Val(R)),
                    T,typeof(A),typeof(x),T,typeof(y),Int}; debuginfo=:none, binary=false)
                text = String(take!(io))
                write(joinpath(@__DIR__, "$(T)-m$(m)-$(mode).s"), text)
                native[string(mode)] = count(line -> occursin(r"^\t[a-z][a-z0-9.]*\b", line), split(text, '\n'))
            end
        end
        times = Dict("masked"=>Float64[], "binary"=>Float64[])
        for mode in (:masked, :binary)
            rest!(Val(mode), Val(W), Val(R), one(T), A, x, zero(T), y, tail)
        end
        for rep in 1:8
            for mode in (isodd(rep) ? (:masked, :binary) : (:binary, :masked))
                trial = Chairmarks.benchmark(() -> rest!(Val(mode), Val(W), Val(R), one(T), A, x, zero(T), y, tail); seconds=0.04)
                push!(times[string(mode)], median(s.time for s in trial.samples))
            end
        end
        push!(rows, Dict("type"=>string(T), "m"=>m, "n"=>n, "W"=>W, "R"=>R,
            "seconds"=>times, "native_instruction_lines"=>native, "ratio"=>median(times["binary"] ./ times["masked"])))
    end
    open(joinpath(@__DIR__, "results.toml"), "w") do io
        TOML.print(io, Dict("checks"=>checks, "rows"=>rows, "julia"=>string(VERSION),
            "cpu"=>Sys.CPU_NAME, "load_before"=>before, "load_after"=>load_snapshot(),
            "script_sha256"=>bytes2hex(sha256(read(@__FILE__))),
            "blocks_sha256"=>bytes2hex(sha256(read(joinpath(ROOT,"src/level2/gemv/blocks.jl"))))); sorted=true)
    end
    println(checks, " masked/binary cases pass; 12 timings recorded")
end
probe()
