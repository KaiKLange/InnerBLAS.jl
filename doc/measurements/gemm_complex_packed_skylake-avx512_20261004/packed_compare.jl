# Time per call of the complex `gemm!` on square matrices for one backend,
# one BLAS thread: `C = α*op(A)*op(B) + β*C` with `α = 1`, `β = 0.5`, the same
# arrays in every call. For InnerBLAS, the default `Unpacked` and `Packed` with
# the complex budget tile and with the tile of 2 vectors of 64-byte parts by 6
# columns (`CASES`); for a library, its `gemm!`. Writes tab-separated lines:
# backend, algorithm, type, flags, n, nanoseconds per call (the minimum over 2
# Chairmarks runs of 0.3 s), GFLOP/s at 8 flops per complex multiply-add.
#
# Usage, from the repository root, one process per backend:
#   OPENBLAS_NUM_THREADS=1 MKL_THREADING_LAYER=SEQUENTIAL taskset -c 6 \
#       julia --project=bench <this file> <innerblas|openblas|mkl>

backend = ARGS[1]
backend == "mkl" && using MKL
using Chairmarks, InnerBLAS, LinearAlgebra, Random
BLAS.set_num_threads(1)
const IB = InnerBLAS

const SIZES = [128, 256, 512, 1024]
const FLAGS = [('N', 'N'), ('N', 'C'), ('C', 'N'), ('T', 'T'), ('C', 'C')]
const CASES = [("unpacked default", T -> IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])),
               ("packed budget", T -> IB.Packed{IB.narrow_width(T),1,6,1}(96, 256, 2048)),
               ("packed 2x6", T -> IB.Packed{64 ÷ sizeof(real(T)),2,6,1}(96, 256, 2048))]

seconds(f) = (f(); minimum((@b f() seconds = 0.3).time for _ in 1:2))

function run(::Type{T}) where {T}
    rng = Xoshiro(1)
    for (ta, tb) in FLAGS, n in SIZES
        A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
        α, β = one(T), T(0.5)
        cases = if backend == "innerblas"
            map(CASES) do (name, make)
                alg = make(T)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, alg))
                (name, () -> IB.gemm!(ta, tb, α, A, B, β, C, ws, alg))
            end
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
