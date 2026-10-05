# syrk! with a workspace against gemm! on the same operands, unpacked and packed, and against
# OpenBLAS syrk!, one thread, lower triangle, α = 1, β = 0.5: the best of
# several calls, in ms.
#
# Usage: julia --project=bench -t1 doc/measurements/syrk_packed_skylake-avx512_20261005/compare.jl
using InnerBLAS, LinearAlgebra, Printf
const IB = InnerBLAS
BLAS.set_num_threads(1)
function best(f, reps)
    t = Inf
    for _ in 1:reps
        t0 = time_ns(); f(); t = min(t, (time_ns() - t0) / 1e9)
    end
    return t
end
@printf("%-10s %-2s %5s %5s %10s %10s %10s %10s  %s\n", "T", "tr", "n", "k", "syrk ms", "gemm ms", "gemm pk ms", "BLAS ms", "syrk/gemm  syrk/BLAS")
for T in (Float64, ComplexF64), tr in ('N', 'T'), (n, k) in ((64, 64), (256, 256), (512, 512), (1024, 1024), (1024, 64), (64, 1024))
    A = tr == 'N' ? randn(T, n, k) : randn(T, k, n)
    C = randn(T, n, n)  # unseeded: the times do not depend on the values
    α, β = 1.0, 0.5
    tb = tr == 'N' ? 'T' : 'N'
    ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, k))
    reps = max(3, round(Int, 2e8 / (n * n * k)))
    wss = zeros(UInt8, IB.syrk_workspace_size(T, n, k)); ts = best(() -> IB.syrk!('L', tr, α, A, β, C, wss), reps)
    tg = best(() -> IB.gemm!(tr, tb, α, A, A, β, C), reps)
    tp = best(() -> IB.gemm!(tr, tb, α, A, A, β, C, ws), reps)
    tl = best(() -> BLAS.syrk!('L', tr, T(α), A, T(β), C), reps)
    @printf("%-10s %-2s %5d %5d %10.3f %10.3f %10.3f %10.3f  %6.2f %8.2f\n", T, tr, n, k, 1e3ts, 1e3tg, 1e3tp, 1e3tl, ts / tg, ts / tl)
end
