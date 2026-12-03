# The default algorithm of symv! against the fused columns of Fast by order,
# for the orders up to which Fast keeps the default (FAST_SYMV_DEFAULT_ORDERS).
#
#   [SEED=1] taskset -c 5 julia --startup-file=no --project=. -t1 \
#       bench/results/2026-12-03_xeon_symv_blocks/symv_crossover.jl
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS

@noinline function run!(f::F, reps::Int) where {F}
    t = time_ns()
    for _ in 1:reps
        f()
    end
    return (time_ns() - t) / reps
end
function best(f::F, reps::Int) where {F}
    f()
    b = Inf
    for _ in 1:11
        b = min(b, run!(f, reps))
    end
    return b
end
struct Call{T,G}
    uplo::Char
    A::Matrix{T}
    x::Vector{T}
    beta::T
    y::Vector{T}
    alg::G
end
(c::Call)() = IB.symv!(c.uplo, one(eltype(c.x)), c.A, c.x, c.beta, c.y, c.alg)

function main()
    rng = Xoshiro(parse(Int, get(ENV, "SEED", "1")))
    println("T,uplo,beta,n,default_ns,fused_ns,ratio")
    for T in (Float64, Float32, ComplexF64, ComplexF32), uplo in ('L', 'U'), beta in (0.0, 0.5),
        n in [4:2:40; 44:4:112]

        A, x, y = randn(rng, T, n, n), randn(rng, T, n), zeros(T, n)
        d = IB.default_algorithm(IB.symv!, A, x, y)
        fused = IB.fused_symv(d, T)
        reps = max(200, 1_000_000 ÷ (n * n))
        a = best(Call(uplo, A, x, T(beta), y, d), reps)
        y .= 0
        b = best(Call(uplo, A, x, T(beta), y, fused), reps)
        println(T, ",", uplo, ",", beta, ",", n, ",", round(a; digits=1), ",",
                round(b; digits=1), ",", round(b / a; digits=3))
    end
end
main()
