# Time per call of the complex `gemm!` on square matrices for one backend,
# one BLAS thread: `C = α*op(A)*op(B) + β*C` with `α = 1`, `β = 0.5`, the
# same arrays in every call, so that they stay in the cache that holds them.
# For InnerBLAS, the default algorithm, the tiles in `TILES` and, up to
# `REFERENCE_MAX`, the loops of the reference kernel, which complex types ran
# before the complex tile; for a library, its `gemm!`. Writes tab-separated
# lines: backend, algorithm, type, flags, n, nanoseconds per call (the minimum
# over 3 Chairmarks runs of 0.15 s), GFLOP/s at 8 flops per complex
# multiply-add.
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
const FLAGS = [('N', 'N'), ('N', 'T'), ('N', 'C'), ('T', 'N'), ('C', 'N'), ('T', 'T'),
               ('C', 'C')]
# Tiles of 64-byte vectors of parts: `W = 64 ÷ sizeof(real(T))` elements.
const TILES = [("W64x2x6", T -> IB.Unpacked{64 ÷ sizeof(real(T)),2,6,1}()),
               ("W64x1x6", T -> IB.Unpacked{64 ÷ sizeof(real(T)),1,6,1}())]
const REFERENCE_MAX = 128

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
              for (name, tile) in TILES];
             n <= REFERENCE_MAX ?
             [("reference", () -> IB.gemm!(ta, tb, α, A, B, β, C, IB.Reference()))] : []]
        else
            [("library", () -> BLAS.gemm!(ta, tb, α, A, B, β, C))]
        end
        for (name, f) in cases
            t = seconds(f)
            println(join((backend, name, T, "$ta$tb", n, round(t * 1e9; sigdigits=4),
                          round(8n^3 / t / 1e9; sigdigits=3)), '\t'))
        end
    end
end

run(ComplexF64)
run(ComplexF32)
