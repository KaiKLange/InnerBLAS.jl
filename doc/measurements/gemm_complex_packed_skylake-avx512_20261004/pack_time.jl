# The share of packing in a 1024 × 1024 complex `gemm!` with
# `Packed{W,2,6,1}(96, 256, 2048)`, `W` elements of 64 bytes of parts: the
# time of the whole call, and the time of the packing it does, measured by
# calling the packing routines on the same blocks, all of op(B) once and all
# of op(A) once, since nc >= n. For the operands as stored and both
# conjugated and transposed. Then the register tile of 2 vectors by 6 columns
# alone, as in gemm_complex_tile_skylake-avx512_20261004, on a packed `A`
# with separate parts (`SplitPanel`) and on interleaved elements
# (`ColumnPanel`), with `B` by rows. Prints one line per case.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file>

include(joinpath(@__DIR__, "..", "..", "..", "bench", "calibration.jl"))
using Chairmarks
const IB = InnerBLAS

best(f) = (f(); minimum((@b f() seconds = 0.3).time for _ in 1:2))

for T in (ComplexF64, ComplexF32)
    F = real(T)
    W = 64 ÷ sizeof(F)
    n, mc, kc = 1024, 96, 256
    rng = Xoshiro(1)
    A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
    alg = IB.Packed{W,2,6,1}(mc, kc, 2048)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, n, n, n, alg))
    GC.@preserve ws begin
        a, b = IB.packed_buffers(T, alg, ws, n, n, n)
        for (ta, tb) in (('N', 'N'), ('C', 'C'))
            fa = ta == 'N' ? IB.NoTrans() : IB.ConjTrans()
            fb = tb == 'N' ? IB.NoTrans() : IB.ConjTrans()
            total = best(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C, ws, alg))
            pb = best(() -> for pc in 1:kc:n
                          IB.pack_b!(Val(6), fb, B, b, pc, 1, kc, n)
                      end)
            pa = best(() -> for pc in 1:kc:n, ic in 1:mc:n
                          IB.pack_a!(Val(2W), fa, A, a, ic, pc, min(mc, n - ic + 1), kc)
                      end)
            println("$T $ta$tb: total $(round(total * 1e3; digits=2)) ms, packing of B ",
                    "$(round(pb * 1e3; digits=3)) ms, of A $(round(pa * 1e3; digits=3)) ms, ",
                    "share $(round((pa + pb) / total; digits=3))")
        end
    end
    peak = maximum(fma_rate(F, bytes ÷ sizeof(F), K) for bytes in (32, 64), K in (8, 12, 16))
    for kc in (128, 256)
        A = randn(rng, T, 2W, kc)
        Bt = randn(rng, T, 6, kc)
        C = zeros(T, 2W, 6)
        As = zeros(F, 4W * kc)
        for p in 1:kc, i in 1:(2W)
            As[(p - 1) * 4W + i] = real(A[i, p])
            As[(p - 1) * 4W + 2W + i] = imag(A[i, p])
        end
        s = IB.ScalarParts(F, one(T))
        form = IB.TileProduct{false,false,false}()
        tile = IB.RegisterTile{W,2,6,1}()
        b = IB.RowPanel{T}(pointer(Bt), 6)
        c = IB.ColumnPanel{T}(pointer(C), 2W)
        ti = GC.@preserve A Bt C best(() -> IB.gemm_tile!(tile, form, kc, s,
                                                         IB.ColumnPanel{T}(pointer(A), 2W),
                                                         b, s, c))
        ts = GC.@preserve As Bt C best(() -> IB.gemm_tile!(tile, form, kc, s,
                                                          IB.SplitPanel{F}(pointer(As), 2W),
                                                          b, s, c))
        flops = 8 * 2W * 6 * kc
        println("$T tile $(2W) × 6, kc = $kc: fraction of peak, interleaved ",
                "$(round(flops / ti / peak; digits=3)), split $(round(flops / ts / peak; digits=3))")
    end
end
