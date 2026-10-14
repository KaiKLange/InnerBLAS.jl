# Process-local complex scalar-store candidate with unchanged NN controls.
using InnerBLAS, Chairmarks, StableRNGs, Random, Statistics, TOML, SHA, Dates
const IB = InnerBLAS
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
include(joinpath(ROOT, "bench", "machine.jl"))
variant, phase, label = ARGS
variant in ("baseline", "tuple") || error("expected baseline or tuple")
phase in ("validate", "time") || error("expected validate or time")
if variant == "tuple"
    @eval IB begin
        @inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                                     rows::Int, sr::Vec{W,R}, si::Vec{W,R}) where {W,R}
            re, im = Tuple(sr), Tuple(si)
            for l in 1:rows
                t = iszero(β) ? complex(-zero(R), -zero(R)) : scale(β, y[i + l - 1])
                y[i + l - 1] = fma_axpy(α, complex((@inbounds re[l]), (@inbounds im[l])), t)
            end
            return nothing
        end
        @inline function store_rows!(::Layout, ::Val{W}, α::Number, β::Number, y, i::Int,
                                     (first, last)::Tuple{Int,Int}, sr::Vec{W,R},
                                     si::Vec{W,R}) where {W,R}
            re, im = Tuple(sr), Tuple(si)
            for l in first:last
                t = iszero(β) ? complex(-zero(R), -zero(R)) : scale(β, y[i + l - 1])
                y[i + l - 1] = fma_axpy(α, complex((@inbounds re[l]), (@inbounds im[l])), t)
            end
            return nothing
        end
    end
end
@noinline product!(ta, tb, alpha, A, B, beta, C, alg) = IB.gemm!(ta, tb, alpha, A, B, beta, C, alg)
allocated(args...) = @allocated product!(args...)
draw(rng, ::Type{T}, m, n) where {T} = complex.(randn(rng, real(T), m, n), randn(rng, real(T), m, n))
@noinline store!(w, alpha, beta, y, lanes, sr, si) =
    IB.store_rows!(IB.NonUnitStride(), w, alpha, beta, y, 2, lanes, sr, si)
store_allocated(args...) = @allocated store!(args...)
function validate_stores()
    checks = 0
    for T in (ComplexF32, ComplexF64), bytes in (32, 64)
        R = real(T)
        W = bytes ÷ sizeof(R)
        sr = IB.Vec{W,R}(ntuple(i -> R(i / 7), W))
        si = IB.Vec{W,R}(ntuple(i -> R(-i / 9), W))
        for first in 1:(W + 1), last in (first - 1):W,
            beta in (zero(T), T(0.5 + 0.2im))
            alpha = T(0.7 + 0.2im)
            initial = iszero(beta) ? T(NaN) : T(0.2 - 0.1im)
            expected = fill(initial, 3, W + 2)
            for l in first:last
                t = iszero(beta) ? complex(-zero(R), -zero(R)) : IB.scale(beta, expected[2, l + 1])
                expected[2, l + 1] = IB.fma_axpy(alpha, complex(sr[l], si[l]), t)
            end
            for lanes in (first == 1 ? (last, (first, last)) : ((first, last),))
                owner = fill(initial, 3, W + 2)
                y = view(owner, 2, :)
                store!(Val(W), alpha, beta, y, lanes, sr, si)
                @assert isequal(owner, expected) (T, W, lanes, beta)
                @assert store_allocated(Val(W), alpha, beta, y, lanes, sr, si) == 0
                checks += 1
            end
        end
    end
    return checks
end
function validate()
    rng = StableRNG(924)
    checks = 0
    for T in (ComplexF32, ComplexF64)
        W = 32 ÷ sizeof(real(T))
        alg = IB.Unpacked{W,2,3,2}()
        for n in 0:(6W + 1), k in (0, 1, 3, 17), ta in ('T', 'C'), tb in ('T', 'C'),
            beta in (zero(T), T(0.5 + 0.2im))
            m = n + 2
            A, B = draw(rng, T, k, m), draw(rng, T, n, k)
            owner = fill(T(123), m + 2, n + 2)
            C = view(owner, 2:(m + 1), 2:(n + 1))
            C .= iszero(beta) ? T(NaN) : T(0.2 - 0.1im)
            alpha = T(0.7 + 0.2im)
            expected = IB.gemm!(ta, tb, alpha, A, B, beta, copy(C), IB.Reference())
            product!(ta, tb, alpha, A, B, beta, C, alg)
            @assert isequal(C, expected) (T, n, k, ta, tb, beta)
            @assert all(==(T(123)), owner[[1, m + 2], :])
            @assert all(==(T(123)), owner[:, [1, n + 2]])
            @assert allocated(ta, tb, alpha, A, B, beta, C, alg) == 0
            checks += 1
        end
    end
    return Dict{String,Any}("cases" => checks, "store_cases" => validate_stores())
end
function timings()
    rng = StableRNG(925)
    rows = Dict{String,Any}[]
    for T in (ComplexF32, ComplexF64), n in (7, 17, 31), k in (8, 16), beta in (zero(T), T(0.5))
        A, B, C0 = draw(rng, T, k, n + 2), draw(rng, T, n, k), draw(rng, T, n + 2, n)
        An, Bn = copy(transpose(A)), copy(transpose(B))
        C, D = copy(C0), copy(C0)
        alg = IB.Unpacked{32 ÷ sizeof(real(T)),2,3,2}()
        alpha = T(0.7 + 0.2im)
        expected = IB.gemm!('T', 'T', alpha, A, B, beta, copy(C0), IB.Reference())
        first = @timed product!('T', 'T', alpha, A, B, beta, C, alg)
        product!('N', 'N', alpha, An, Bn, beta, D, alg)
        @assert isequal(C, expected) && isequal(D, expected)
        @assert allocated('T', 'T', alpha, A, B, beta, C, alg) == 0
        @assert allocated('N', 'N', alpha, An, Bn, beta, D, alg) == 0
        tt, nn = Float64[], Float64[]
        for rep in 1:6
            for trans in (isodd(rep) ? ('T', 'N') : ('N', 'T'))
                a, b, c, times = trans == 'T' ? (A, B, C, tt) : (An, Bn, D, nn)
                copyto!(c, C0)
                trial = Chairmarks.benchmark(() -> product!(trans, trans, alpha, a, b, beta, c, alg); seconds=0.04)
                push!(times, median(s.time for s in trial.samples))
            end
        end
        push!(rows, Dict("type" => string(T), "n" => n, "m" => n + 2, "k" => k,
            "beta" => string(beta), "tt_seconds" => tt, "nn_seconds" => nn,
            "first_seconds" => first.time, "first_compile_seconds" => first.compile_time,
            "first_bytes" => first.bytes))
    end
    return Dict{String,Any}("rows" => rows)
end
before = load_snapshot()
result = phase == "validate" ? validate() : timings()
merge!(result, Dict("variant" => variant, "phase" => phase, "cpu" => Sys.CPU_NAME,
    "julia" => string(VERSION), "threads" => Threads.nthreads(),
    "bounds_mode" => string(Base.JLOptions().check_bounds),
    "load_before" => before, "load_after" => load_snapshot(),
    "source_sha256" => Dict(f => bytes2hex(sha256(read(joinpath(ROOT, f)))) for f in
        ("src/level3/gemm/tile.jl", "src/level3/gemm/unpacked.jl", "src/arithmetic.jl")),
    "experiment_sha256" => Dict("confirm.jl" => bytes2hex(sha256(read(@__FILE__))))))
open(joinpath(@__DIR__, "confirm-$(label).toml"), "w") do io
    TOML.print(io, result; sorted=true)
end
println(variant, " ", phase, " ", label, ": passed")
