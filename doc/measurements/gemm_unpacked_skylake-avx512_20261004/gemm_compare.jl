# Time per call of `gemm!` on square matrices for one backend, one BLAS
# thread: `C = α*op(A)*op(B) + β*C` with `α = 1`, `β = 0.5`, the same arrays in
# every call, so that they stay in the cache that holds them. For InnerBLAS,
# the default algorithm and the tiles in `TILES`; for a library, its `gemm!`.
# Writes tab-separated lines: backend, algorithm, type, flags, n, nanoseconds
# per call (the minimum over 3 Chairmarks runs of 0.15 s), GFLOP/s.
#
# Usage, from the repository root, one process per backend:
#   OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
#       julia --project=bench <this file> <innerblas|openblas|mkl>

backend = ARGS[1]
backend == "mkl" && using MKL
using Chairmarks, InnerBLAS, LinearAlgebra, Random
BLAS.set_num_threads(1)
const IB = InnerBLAS

const SIZES = [1, 2, 3, 4, 5, 6, 7, 8, 12, 16, 24, 32, 48, 64, 96, 128, 256, 512]
const FLAGS = [('N', 'N'), ('N', 'T'), ('T', 'N'), ('T', 'T')]
const TILES = [("32x6", T -> IB.Unpacked{64 ÷ sizeof(T),4,6,2}()),
               ("16x6", T -> IB.Unpacked{64 ÷ sizeof(T),2,6,1}())]

function seconds(f)
    f()
    return minimum((@b f() seconds = 0.15).time for _ in 1:3)
end

function run(::Type{T}) where {T}
    rng = Xoshiro(1)
    for (ta, tb) in FLAGS, n in SIZES
        A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
        α, β = one(T), T(0.5)
        cases = if backend == "innerblas"
            [("default", () -> IB.gemm!(ta, tb, α, A, B, β, C));
             [(name, (alg = tile(T); () -> IB.gemm!(ta, tb, α, A, B, β, C, alg)))
              for (name, tile) in TILES]]
        else
            [("library", () -> BLAS.gemm!(ta, tb, α, A, B, β, C))]
        end
        for (name, f) in cases
            t = seconds(f)
            println(join((backend, name, T, "$ta$tb", n, round(t * 1e9; sigdigits=4),
                          round(2n^3 / t / 1e9; sigdigits=3)), '\t'))
        end
    end
end

run(Float64)
run(Float32)
