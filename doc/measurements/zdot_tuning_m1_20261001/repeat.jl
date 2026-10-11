# Focused repeat of the supplied sweep: W=8, U=1/2/4, six alternating-order
# rounds retained separately. Run with innerblas; prints CSV.
const MODE = ARGS[1]
const NARROW = "narrow" in ARGS
MODE == "mkl" && using MKL
using InnerBLAS, LinearAlgebra, Printf, Random
BLAS.set_num_threads(1)
const IB = InnerBLAS
const T = ComplexF64

const CONFIGS = [(8, 1), (8, 2), (8, 4)]
const SIZES = NARROW ? (32, 100, 512, 1000, 8192, 20000) :
              (8, 32, 100, 512, 1000, 8192, 20000, 131072, 2^21)

kernel(::Val{0}, ::Val{0}) = (x, y) -> BLAS.dotc(x, y)
kernel(::Val{W}, ::Val{U}) where {W,U} = (x, y) -> IB.dotc(x, y, IB.Vectorized{W,U}())

function loop(f::F, x, y, N) where {F}
    s = zero(T)
    for _ in 1:N
        s += f(x, y)
    end
    return s
end

# The minimum time per call of batches of N calls, N about 20000 elements'
# worth, for `budget` seconds.
function timeit(f, x, y, budget)
    N = max(1, 20_000 ÷ length(x))
    loop(f, x, y, 1)
    best = Inf
    t0 = time()
    while time() - t0 < budget
        t1 = time_ns()
        s = loop(f, x, y, N)
        best = min(best, (time_ns() - t1) / N)
        isfinite(real(s)) || error("bad sum")
    end
    return best
end

# An operand of n elements that starts `shift` bytes after a multiple of 64.
function operand(rng, n, shift)
    buf = rand(rng, T, n + 8)
    k = findfirst(j -> UInt(pointer(buf, j)) % 64 == shift, 1:8)
    return view(buf, k:(k + n - 1))
end

rng = Xoshiro(7)
fs = [kernel(Val(W), Val(U)) for (W, U) in CONFIGS]
println("mode,n,alignment,W,U,ns,round")
for n in SIZES, (label, shift) in (("aligned", 0), ("offset", 16))
    x = operand(rng, n, shift)
    y = operand(rng, n, shift)
    ref = dot(Vector(x), Vector(y))
    for f in fs
        abs(f(x, y) - ref) <= 1e-12 * n * sum(abs, x) || error("wrong result")
    end
    best = fill(Inf, length(fs))
    budget = n >= 131072 ? 0.15 : 0.04
    for round in 1:6
        order = isodd(round) ? eachindex(fs) : reverse(eachindex(fs))
        for k in order
            t = timeit(fs[k], x, y, budget)
            W, U = CONFIGS[k]
            @printf("%s,%d,%s,%d,%d,%.6g,%d\n", MODE, n, label, W, U, t, round)
        end
    end
end
