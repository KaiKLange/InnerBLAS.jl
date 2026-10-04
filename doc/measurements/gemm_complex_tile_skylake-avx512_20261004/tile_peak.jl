# Speed of the complex register tile of the matrix product (`gemm_tile!`) on
# packed panels: `A` of `R W × kc` complex elements stored by columns, `B` of
# `kc × NR` stored by rows (`RowPanel`), the tile of `C` stored by columns,
# `α = 1`, `β = 1`, both complex, every call on the same panels, so that they
# stay in the cache that holds them. For each tile of `TILES`, inner dimension
# of `KCS` and unroll of `KUS` (`RegisterTile{W,R,NR,KU}`, `W` counting
# complex elements), writes a tab-separated line: type, bytes of a vector of
# parts (`W` real or imaginary parts), R, NR, rows, kc, KU, nanoseconds per
# call (the minimum over 3 Chairmarks runs of 0.1 s), GFLOP/s at 8 flops per
# complex multiply-add, and the fraction of the FMA peak that `fma_rate` of
# bench/calibration.jl measures in the same process: the fastest of 8, 12 and
# 16 chains of 32- and 64-byte vectors.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file> > tile_peak.tsv
#   taskset -c 6 julia -C haswell --compiled-modules=no --project=bench <this file>

include(joinpath(@__DIR__, "..", "..", "..", "bench", "calibration.jl"))
using Chairmarks
const IB = InnerBLAS

const TILES = [(32, 1, 4), (32, 1, 6), (32, 2, 3), (32, 1, 8), (64, 1, 3), (64, 1, 4),
               (64, 1, 6), (64, 2, 3), (64, 1, 8), (64, 2, 4), (64, 1, 12), (64, 2, 6),
               (64, 3, 4)]
const KCS = [64, 128, 256]
const KUS = [1, 2]

function tile_seconds(tile::IB.RegisterTile, A::Matrix{T}, Bt::Matrix{T},
                      C::Matrix{T}) where {T}
    kc = size(A, 2)
    a = IB.ColumnPanel{T}(pointer(A), stride(A, 2))
    b = IB.RowPanel{T}(pointer(Bt), stride(Bt, 2))
    c = IB.ColumnPanel{T}(pointer(C), stride(C, 2))
    s = IB.ScalarParts(real(T), one(T))
    form = IB.TileProduct{false,false,false}()
    f() = IB.gemm_tile!(tile, form, kc, s, a, b, s, c)
    return GC.@preserve A Bt C minimum((@b f() seconds = 0.1).time for _ in 1:3)
end

for T in (ComplexF64, ComplexF32)
    F = real(T)
    peak = maximum(fma_rate(F, bytes ÷ sizeof(F), K) for bytes in (32, 64), K in (8, 12, 16))
    rng = Xoshiro(1)
    for (bytes, R, NR) in TILES, kc in KCS, KU in KUS
        W = bytes ÷ sizeof(F)
        mr = R * W
        A = randn(rng, T, mr, kc)
        Bt = randn(rng, T, NR, kc)   # B by rows: column p of Bt is row p of B
        C = zeros(T, mr, NR)
        t = tile_seconds(IB.RegisterTile{W,R,NR,KU}(), A, Bt, C)
        flops = 8 * mr * NR * kc
        println(join((T, bytes, R, NR, mr, kc, KU, round(t * 1e9; sigdigits=4),
                      round(flops / t / 1e9; sigdigits=4), round(flops / t / peak; digits=3)),
                     '\t'))
    end
end
