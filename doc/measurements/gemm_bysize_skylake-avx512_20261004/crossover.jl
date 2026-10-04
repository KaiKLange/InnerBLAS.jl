# Where the packed driver becomes faster than the unpacked one, with the
# default tiles of `gemm!`: for each BLAS type, pair of flags and shape, the
# time of the default algorithm without a workspace, which runs the unpacked
# driver on blocks of `kc` steps, and with thresholds 0 and a workspace, which
# runs the packed driver. Both give the same bits. Shapes: square; with one of
# m, n, k small and the others 512; and with two of them small (`CORNERS`, as
# rows along the tiles, columns across and k, so that both transposed takes
# the columns as m). Writes tab-separated lines: type,
# flags, m, n, k, unpacked ns, packed ns, unpacked / packed (the minimum over 3
# Chairmarks runs of 0.1 s), and whether the default packs the shape with a
# workspace.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file> > crossover.tsv

using Chairmarks, InnerBLAS, Random
const IB = InnerBLAS

const SQUARE = [8, 16, 24, 32, 48, 64, 96, 128, 192, 256, 512, 1024]
const SMALL = [4, 8, 16, 32, 64, 128]
const FLAGS = [('N', 'N'), ('T', 'N'), ('T', 'T')]
const CORNERS = [(64, 16, 16), (64, 64, 16), (64, 16, 64), (96, 16, 16), (128, 24, 24),
                 (64, 32, 32), (200, 16, 16)]

seconds(f) = (f(); minimum((@b f() seconds = 0.1).time for _ in 1:3))

function run(::Type{T}) where {T}
    d = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
    always = IB.BySize(d.unpacked, d.packed, 0, 0, 0)
    shapes = [[(s, s, s) for s in SQUARE]; [(s, 512, 512) for s in SMALL];
              [(512, s, 512) for s in SMALL]; [(512, 512, s) for s in SMALL]]
    rng = Xoshiro(1)
    for (ta, tb) in FLAGS, shape in [shapes; [(:corner, c) for c in CORNERS]]
        if shape[1] === :corner
            rows, cols, k = shape[2]
            m, n = ta == 'T' && tb == 'T' ? (cols, rows) : (rows, cols)
        else
            m, n, k = shape
        end
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C = randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, always))
        tu = seconds(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C, d))
        tp = seconds(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C, ws, always))
        fa = ta == 'N' ? IB.NoTrans() : IB.Trans()
        fb = tb == 'N' ? IB.NoTrans() : IB.Trans()
        println(join((T, "$ta$tb", m, n, k, round(tu * 1e9; sigdigits=4),
                      round(tp * 1e9; sigdigits=4), round(tu / tp; digits=2),
                      IB.packs(d, fa, fb, m, n, k)), '\t'))
    end
end

for T in (Float64, Float32, ComplexF64, ComplexF32)
    run(T)
end
