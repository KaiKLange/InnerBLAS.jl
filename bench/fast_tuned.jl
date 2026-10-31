# Compare `Fast()`, `Fast(Tuned())`, `Fast(tuned_profile(T))` and `Tuned()`
# for `sycong!` and `hecong!` over square and tall shapes, and for `gemm!` and
# `trsm!` at three orders. Each line prints the minimum time per call of each
# policy in microseconds and its ratio to `Fast()`, measured interleaved; a
# ratio below one is faster. The loops run in `@noinline` functions with
# concrete arguments. Run pinned to one core:
#
#     taskset -c 7 julia -t1 --project=bench bench/fast_tuned.jl [split]
#
# `split` restricts the run to the tall shapes of the congruences.
using InnerBLAS, LinearAlgebra, Printf, Random
const IB = InnerBLAS

@noinline function run_congruence(f::F, calls::Int, trans, A, U, C, ws, alg) where {F}
    for _ in 1:calls
        f('U', trans, 'L', 0.5, A, U, 0.25, C, ws, alg)
    end
    return C
end
@noinline function run_gemm(calls::Int, A, B, C, ws, alg)
    for _ in 1:calls
        IB.gemm!('N', 'N', 0.5, A, B, 0.25, C, ws, alg)
    end
    return C
end
@noinline function run_trsm(calls::Int, side, L, B, ws, alg)
    for _ in 1:calls
        IB.trsm!(side, 'L', 'N', 'N', 1.0, L, B, ws, alg)
    end
    return B
end

# The variants in rounds of batches of about 50 ms each.
function compare(label, variants::Vector{<:Pair})
    foreach(v -> last(v)(1), variants)
    once = minimum(@elapsed(last(variants[1])(1)) for _ in 1:3)
    calls = max(1, round(Int, 0.05 / max(once, 1e-7)))
    best = fill(Inf, length(variants))
    for _ in 1:7, (i, (_, run)) in enumerate(variants)
        best[i] = min(best[i], @elapsed(run(calls)) / calls)
    end
    print(rpad(label, 38))
    for (i, (name, _)) in enumerate(variants)
        @printf("  %s %9.1f us (%.2f)", name, 1e6 * best[i], best[i] / best[1])
    end
    println()
    flush(stdout)
end

function main(split_only::Bool)
    rng = MersenneTwister(1)
    tall = [(256, 64), (512, 128), (512, 64), (1024, 256), (1024, 128)]
    shapes = split_only ? tall : [[(n, n) for n in (64, 128, 256, 512, 1024)]; tall]
    for T in (Float64, ComplexF64)
        profile = IB.tuned_profile(T)
        policies = ["Fast" => IB.Fast(), "Fast(Tuned)" => IB.Fast(IB.Tuned()),
                    "Fast(p)" => IB.Fast(profile), "Tuned" => IB.Tuned()]
        f = T <: Real ? IB.sycong! : IB.hecong!
        println("== $T, profile ", typeof(profile.bysize.unpacked))
        for (m, n) in shapes, trans in (T <: Real ? 'T' : 'C', 'N')
            left = trans != 'N'
            A, C = randn(rng, T, m, m), randn(rng, T, n, n)
            U = left ? randn(rng, T, m, n) : randn(rng, T, n, m)
            ws = zeros(UInt8, maximum(p -> IB.sycong_workspace_size(T, trans, m, n, last(p)),
                                      policies))
            route = IB.congruence_fast_route(T, left, m, n)
            compare("$(nameof(f)) $trans m=$m n=$n ($route)",
                    [name => (k -> run_congruence(f, k, trans, A, U, C, ws, alg))
                     for (name, alg) in policies])
        end
        split_only && continue
        for s in (64, 256, 1024)
            A, B, C = randn(rng, T, s, s), randn(rng, T, s, s), randn(rng, T, s, s)
            ws = zeros(UInt8, maximum(p -> IB.gemm_workspace_size(T, s, s, s, last(p)),
                                      policies))
            compare("gemm! n=$s", [name => (k -> run_gemm(k, A, B, C, ws, alg))
                                   for (name, alg) in policies])
        end
        for s in (64, 256, 1024), side in ('L', 'R')
            # The identity keeps the values of B over repeated solves.
            L, B = Matrix{T}(I, s, s), randn(rng, T, s, s)
            ws = zeros(UInt8, maximum(p -> IB.trsm_workspace_size(T, side, s, s, last(p)),
                                      policies))
            compare("trsm! $side n=$s", [name => (k -> run_trsm(k, side, L, B, ws, alg))
                                         for (name, alg) in policies])
        end
    end
end

main("split" in ARGS)
