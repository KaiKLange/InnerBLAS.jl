using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
variant, label = ARGS
variant in ("baseline", "isolated") || error("expected baseline or isolated")
if variant == "isolated"
    @eval IB begin
        @inline function gemv_column_remainder!(group::F, w::Val, ::Val{C}, remaining::Int,
                                                args...) where {F,C}
            if remaining == C
                group(w, Val(C), args...)
            else
                gemv_column_remainder!(group, w, Val(C - 1), remaining, args...)
            end
            return nothing
        end
        @inline gemv_column_remainder!(group, w::Val, ::Val{0}, remaining::Int, args...) = nothing
        @noinline function gemv_column_finish!(group::F, w::Val{W}, c::Val{C}, remaining::Int,
                                              args::Vararg{Any,N}) where {F,W,C,N}
            gemv_column_remainder!(group, w, c, remaining, args...)
            return nothing
        end
    end
    for (file, old, new) in (
        ("dot.jl", """    while j <= n
        gemv_t_group!(Val(W), Val(1), lay, flag, α, A, x, β, y, m, j)
        j += 1
    end""", """    j <= n && gemv_column_finish!(gemv_t_group!, Val(W), Val(U - 1), n - j + 1,
                           lay, flag, α, A, x, β, y, m, j)"""),
        ("columns.jl", """    while j <= n
        gemv_columns_group!(Val(W), Val(1), lay, A, x, acc, m, j)
        j += 1
    end""", """    j <= n && gemv_column_finish!(gemv_columns_group!, Val(W), Val(C - 1), n - j + 1,
                           lay, A, x, acc, m, j)"""),
    )
        path = joinpath(ROOT, "src", "level2", "gemv", file)
        source = read(path, String)
        pattern = r"(?ms)^    while j <= n\n.*?^    end"
        @assert length(collect(eachmatch(pattern, source))) == 1
        Base.include_string(IB, replace(source, pattern => new), path)
    end
end
@noinline call!(flag, A, x, y, alg) = IB.gemv!(flag, one(eltype(A)), A, x, zero(eltype(A)), y, alg)
allocated(args...) = @allocated call!(args...)
function probe()
    rng = StableRNG(926)
    rows = Dict{String,Any}[]
    before = load_snapshot()
    for T in (Float32, Float64, ComplexF32, ComplexF64), U in (4, 5),
        m in (96, 512), n in (U - 1, U, 2U - 1)
        W = 64 ÷ sizeof(T)
        A = randn(rng, T, m, n)
        x, y = randn(rng, T, m), zeros(T, n)
        flag = T <: Complex ? 'C' : 'T'
        alg = IB.Vectorized{W,U}()
        call!(flag, A, x, y, alg)
        expected = [IB.dotc(view(A, :, j), x, IB.Vectorized{W,1}()) for j in 1:n]
        @assert isequal(y, expected)
        @assert allocated(flag, A, x, y, alg) == 0 (T, U, m, n, allocated(flag, A, x, y, alg))
        times = Float64[]
        for rep in 1:6
            trial = Chairmarks.benchmark(() -> call!(flag, A, x, y, alg); seconds=0.025)
            push!(times, median(s.time for s in trial.samples))
        end
        push!(rows, Dict("type" => string(T), "U" => U, "m" => m, "n" => n,
            "form" => "dot", "seconds" => times))
        # Force the column form on matching logical N products.
        xn, yn = randn(rng, T, n), zeros(T, m)
        streaming = IB.Streaming{W,U}(0)
        call!('N', A, xn, yn, streaming)
        expected_n = IB.gemv!('N', one(T), A, xn, zero(T), similar(yn), IB.Reference())
        @assert isequal(yn, expected_n)
        @assert allocated('N', A, xn, yn, streaming) == 0
        times_n = Float64[]
        for rep in 1:6
            trial = Chairmarks.benchmark(() -> call!('N', A, xn, yn, streaming); seconds=0.025)
            push!(times_n, median(s.time for s in trial.samples))
        end
        push!(rows, Dict("type" => string(T), "U" => U, "m" => m, "n" => n,
            "form" => "columns", "seconds" => times_n))
    end
    open(joinpath(@__DIR__, "isolated-$(label).toml"), "w") do io
        TOML.print(io, Dict("variant" => variant, "rows" => rows, "julia" => string(VERSION),
            "cpu" => Sys.CPU_NAME, "threads" => Threads.nthreads(), "load_before" => before,
            "load_after" => load_snapshot(), "source_sha256" => Dict(f => bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
                ("src/level2/gemv/dot.jl", "src/level2/gemv/columns.jl", "src/level2/gemv_vectorized.jl")),
            "script_sha256" => bytes2hex(sha256(read(@__FILE__)))) ; sorted=true)
    end
    println(variant, ": ", length(rows), " bitwise and allocation cases passed")
end
probe()
