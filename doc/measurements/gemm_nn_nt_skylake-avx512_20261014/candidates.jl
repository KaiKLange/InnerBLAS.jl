# Compare process-local NN candidates without changing production methods.
module Candidates
include("broadcasts.jl")
@inline function rowfirst(w, r, nr, ::Val{K}, form, k, a, b) where {K}
    accs = IB.tile_zeros(w, r, nr, IB.tile_eltype(typeof(a)))
    p = 1
    while p + K - 1 <= k
        for q in 0:(K - 1)
            accs = scheduled_step(Val(:rowfirst), w, r, nr, accs, a, b, p + q)
        end
        p += K
    end
    while p <= k
        accs = scheduled_step(Val(:rowfirst), w, r, nr, accs, a, b, p)
        p += 1
    end
    return accs
end
end
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA
const IB = InnerBLAS
const ROOT = Candidates.ROOT
variant, phase, label = ARGS
variant in ("baseline", "rowfirst", "advancing") || error("unknown candidate")
phase in ("validate", "time") || error("expected validate or time")
if variant == "rowfirst"
    @eval IB @inline function gemm_tile_accumulate(w::Val{W}, r::Val{R}, nr::Val{N}, ku::Val{K},
            form::TileProduct, k::Int, a::ColumnPanel{T}, b::ColumnPanel{T},
            rows::Nothing) where {W,R,N,K,T<:Union{Float32,Float64}}
        return Main.Candidates.rowfirst(w, r, nr, ku, form, k, a, b)
    end
elseif variant == "advancing"
    @eval IB @inline function gemm_tile_accumulate(w::Val{W}, r::Val{R}, nr::Val{N}, ku::Val{K},
            form::TileProduct, k::Int, a::ColumnPanel{T}, b::ColumnPanel{T},
            rows::Nothing) where {W,R,N,K,T<:Union{Float32,Float64}}
        return Main.Candidates.accumulate(Val(:advancing), w, r, nr, ku, form, k, a, b)
    end
end
@noinline product!(tb, alpha, A, B, beta, C, alg) = IB.gemm!('N', tb, alpha, A, B, beta, C, alg)
allocated(args...) = @allocated product!(args...)
function validate()
    rng = StableRNG(922)
    checks = 0
    for T in (Float32, Float64), K in (1, 2)
        W = 64 ÷ sizeof(T)
        alg = IB.Unpacked{W,2,3,K}()
        for m in 0:(6W + 1), n in 0:10, k in (0, 1, 3, 7, 65)
            A = randn(rng, T, m, k)
            bo = randn(rng, T, k + 1, n)
            B = view(bo, 1:k, :)
            for (alpha, beta) in ((one(T), zero(T)), (T(-0.7), T(0.3)), (zero(T), T(-0.4)))
                owner = fill(T(123), m + 2, n + 2)
                C = view(owner, 2:(m + 1), 2:(n + 1))
                C .= iszero(beta) ? T(NaN) : T(0.2)
                expected = IB.gemm!('N', 'N', alpha, A, B, beta, copy(C), IB.Reference())
                product!('N', alpha, A, B, beta, C, alg)
                @assert isequal(C, expected) (T, K, m, n, k, alpha, beta)
                @assert all(==(T(123)), owner[[1, m + 2], :])
                @assert all(==(T(123)), owner[:, [1, n + 2]])
                @assert allocated('N', alpha, A, B, beta, C, alg) == 0
                checks += 1
            end
        end
    end
    return Dict("cases" => checks, "scope" => "NN real two-row tiles, padded B/C, row/column edges, depth tails, alpha/beta, NaN overwrite, output sentinels, warm allocations")
end
function timings()
    rng = StableRNG(923)
    rows = Dict{String,Any}[]
    for T in (Float32, Float64), K in (1, 2), n in (64, 96)
        A, logical_b = randn(rng, T, n, n), randn(rng, T, n, n)
        owner, owner_t = zeros(T, n + 1, n), zeros(T, n + 1, n)
        B, Bt = view(owner, 1:n, :), view(owner_t, 1:n, :)
        B .= logical_b
        Bt .= transpose(logical_b)
        C, D = zeros(T, n, n), zeros(T, n, n)
        alg = IB.Unpacked{64 ÷ sizeof(T),2,3,K}()
        first = @timed product!('N', one(T), A, B, zero(T), C, alg)
        product!('T', one(T), A, Bt, zero(T), D, alg)
        expected = IB.gemm!('N', 'N', one(T), A, B, zero(T), similar(C), IB.Reference())
        @assert isequal(C, expected) && isequal(D, expected)
        @assert allocated('N', one(T), A, B, zero(T), C, alg) == 0
        @assert allocated('T', one(T), A, Bt, zero(T), D, alg) == 0
        nn, nt = Float64[], Float64[]
        for rep in 1:6
            for trans in (isodd(rep) ? ('N', 'T') : ('T', 'N'))
                b, c, times = trans == 'N' ? (B, C, nn) : (Bt, D, nt)
                trial = Chairmarks.benchmark(() -> product!(trans, one(T), A, b, zero(T), c, alg); seconds=0.08)
                push!(times, median(s.time for s in trial.samples))
            end
        end
        push!(rows, Dict("type" => string(T), "KU" => K, "n" => n,
            "nn_seconds" => nn, "nt_seconds" => nt, "first_seconds" => first.time,
            "first_compile_seconds" => first.compile_time,
            "first_recompile_seconds" => first.recompile_time, "first_bytes" => first.bytes))
    end
    return Dict{String,Any}("rows" => rows)
end
before = Candidates.load_snapshot()
result = phase == "validate" ? validate() : timings()
merge!(result, Dict("variant" => variant, "phase" => phase, "cpu" => Sys.CPU_NAME,
    "julia" => string(VERSION), "threads" => Threads.nthreads(),
    "bounds_mode" => string(Base.JLOptions().check_bounds),
    "load_before" => before, "load_after" => Candidates.load_snapshot(),
    "source_sha256" => Dict(f => bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
        ("src/level3/gemm/tile.jl", "src/level3/gemm/unpacked.jl", "src/arithmetic.jl")),
    "experiment_sha256" => Dict(f => bytes2hex(sha256(read(joinpath(@__DIR__, f)))) for f in
        ("pointers.jl", "broadcasts.jl", "candidates.jl"))))
open(joinpath(@__DIR__, "candidate-$(label).toml"), "w") do io
    TOML.print(io, result; sorted=true)
end
println(variant, " ", phase, " ", label, ": passed")
