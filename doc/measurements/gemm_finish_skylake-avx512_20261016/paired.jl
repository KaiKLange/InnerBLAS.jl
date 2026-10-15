# Paired timings of the register tile of gemm! with kc = 16 and the four
# pairs of real and complex α and β, in two source trees loaded as separate
# modules in one process: the parent of step C4 of the refactoring plan and
# the step, whose tile stores go through the shared output finish. One tile
# of R W rows by NR columns with k = 16 makes the store a large part of the
# time, as in the complex tile record of 2026-10-04.
#
# Usage, from the repository root with the bench environment:
#
#     julia --project=bench --startup-file=no --check-bounds=auto \
#         doc/measurements/<this directory>/paired.jl BASE_SRC CANDIDATE_SRC
#
# `BASE_SRC` and `CANDIDATE_SRC` are the `src` directories of the two trees.
# Each case checks bitwise equality of the outputs and zero allocation in the
# warm call, then alternates the variants over seven rounds of 10 ms and
# keeps the minimum of each round. The record `paired.toml` holds the rounds.
using Chairmarks, StableRNGs, Random, TOML, SHA, Dates, Statistics
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
include(joinpath(ROOT, "bench", "machine.jl"))
const LABELS = ("base", "candidate")
const SOURCES = (abspath(ARGS[1]), abspath(ARGS[2]))
const MODULES = map(LABELS, SOURCES) do label, src
    parent = Module(Symbol(label))
    Base.include(parent, joinpath(src, "InnerBLAS.jl"))
    Base.invokelatest(getproperty, parent, :InnerBLAS)
end
@noinline function product!(kernel, α, a, b, β, c0, c, alg)
    copyto!(c, c0)
    kernel(α, a, b, β, c, alg)
end
allocated(args...) = @allocated product!(args...)
function main()
    before = load_snapshot()
    rng = StableRNG(2026)
    rows = Any[]
    for T in (Float32, Float64, ComplexF32, ComplexF64), profile in (:neon, :avx512)
        algs = map(m -> m.gemm_profile(T, profile).unpacked, MODULES)
        W, R, NR = typeof(algs[1]).parameters[1:3]
        m, n, k = R * W, NR, 16
        draw(dims...) = T <: Real ? randn(rng, T, dims...) :
                        T.(randn(rng, real(T), dims...), randn(rng, real(T), dims...))
        A, B, C0 = draw(m, k), draw(k, n), draw(m, n)
        scalars = T <: Real ? (T(0.75),) : (real(T)(0.75), T(0.75, -0.5))
        for α in scalars, β in (zero(real(T)), scalars...)
            outputs = map(_ -> copy(C0), MODULES)
            for j in 1:2
                product!(MODULES[j].gemm!, α, A, B, β, C0, outputs[j], algs[j])
                @assert isequal(outputs[j], outputs[1])
                @assert allocated(MODULES[j].gemm!, α, A, B, β, C0, outputs[j], algs[j]) == 0
            end
            times = [Float64[] for _ in 1:2]
            for round in 1:7, j in (isodd(round) ? (1, 2) : (2, 1))
                kernel = MODULES[j].gemm!
                c = outputs[j]
                alg = algs[j]
                trial = @be product!($kernel, $α, $A, $B, $β, $C0, $c, $alg) seconds = 0.01
                push!(times[j], minimum(trial).time)
            end
            kinds = (α isa Complex ? "c" : "r") * (iszero(β) ? "0" : β isa Complex ? "c" : "r")
            push!(rows, Dict("type" => string(T), "profile" => string(profile),
                             "scalars" => kinds, "m" => m, "n" => n, "k" => k,
                             "seconds" => Dict(LABELS[j] => times[j] for j in 1:2)))
        end
    end
    result = Dict("rows" => rows, "load_before" => before, "load_after" => load_snapshot(),
                  "julia" => string(VERSION), "cpu" => Sys.CPU_NAME,
                  "script_sha256" => bytes2hex(sha256(read(@__FILE__))),
                  "sources" => Dict(LABELS[j] => Dict("tile_sha256" =>
                                        bytes2hex(sha256(read(joinpath(SOURCES[j], "level3", "gemm", "tile.jl")))))
                                    for j in 1:2))
    open(joinpath(@__DIR__, "paired.toml"), "w") do io
        TOML.print(io, result; sorted=true)
    end
    println(length(rows), " cases: bitwise equal outputs and zero warm allocation in both trees")
    for row in rows
        a, b = (median(row["seconds"][l]) for l in LABELS)
        println(rpad(row["type"], 11), rpad(row["profile"], 8), rpad(row["scalars"], 4),
                "candidate/base ", round(b / a; digits=3))
    end
end
main()
