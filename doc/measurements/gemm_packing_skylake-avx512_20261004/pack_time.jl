# The share of packing in a 1024 × 1024 Float64 `gemm!` with
# `Packed{8,4,6,2}(128, 256, 2048)`: the time of the whole call, and the time
# of the packing it does, measured by calling the packing routines on the same
# blocks, all of op(B) once and all of op(A) once, since nc >= n. For the
# operands as stored and both transposed. Prints one line per pair of flags.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file>

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS

best(f) = minimum((@b f() seconds = 0.3).time for _ in 1:2)

n = 1024
rng = Xoshiro(1)
A, B, C = randn(rng, n, n), randn(rng, n, n), randn(rng, n, n)
alg = IB.Packed{8,4,6,2}(128, 256, 2048)
ws = zeros(UInt8, IB.gemm_workspace_size(Float64, n, n, n, alg))
GC.@preserve ws begin
    a, b = IB.packed_buffers(Float64, alg, ws, n, n, n)
    for (ta, tb) in (('N', 'N'), ('T', 'T'))
        fa = ta == 'N' ? IB.NoTrans() : IB.Trans()
        fb = tb == 'N' ? IB.NoTrans() : IB.Trans()
        total = best(() -> IB.gemm!(ta, tb, 1.0, A, B, 0.5, C, ws, alg))
        pack_b = best(() -> for pc in 1:256:n
                          IB.pack_b!(Val(6), fb, B, b, pc, 1, 256, n)
                      end)
        pack_a = best(() -> for pc in 1:256:n, ic in 1:128:n
                          IB.pack_a!(Val(32), fa, A, a, ic, pc, 128, 256)
                      end)
        println("$ta$tb: total $(round(total * 1e3; digits=2)) ms, packing of B ",
                "$(round(pack_b * 1e3; digits=3)) ms, of A $(round(pack_a * 1e3; digits=3)) ms, ",
                "share $(round((pack_a + pack_b) / total; digits=3))")
    end
end
