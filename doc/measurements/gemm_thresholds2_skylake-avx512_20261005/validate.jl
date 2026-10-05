# The thresholds of BySize for each form of the unpacked driver of gemm!, on
# shapes around them and on the large shapes of small k of the harness suite
# (the grid of gemm_thresholds_skylake-avx512_20261005 extended to k of 1 and 2,
# one and two columns, and 256 and 1024 rows): for each BLAS type, pair of flags and shape, the time of
# the default algorithm without a workspace, which runs the unpacked driver on
# blocks of `kc` steps, and of BySize with thresholds 0 and a workspace, which
# runs the packed driver; both with the default tiles and the same bits. The
# shapes are given as rows along the tiles, columns across and k: `C` is
# rows × cols, or cols × rows when both operands are transposed. Writes
# tab-separated lines: type, flags, m, n, k, unpacked ns, packed ns,
# unpacked / packed (the minimum over 3 Chairmarks runs of 0.03 s), whether
# one threshold for every form, that of `a_columns`, packs the shape, and
# whether the default thresholds do.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file> > validate.tsv

using Chairmarks, InnerBLAS, Random
const IB = InnerBLAS

seconds(f) = (f(); minimum((@b f() seconds = 0.03).time for _ in 1:3))

const GRIDS = (a_columns=(rows=(16, 32, 48, 64, 96, 256, 1024),
                          cols=(1, 2, 4, 8, 16, 32, 64, 256), k=(1, 2, 4, 8, 16, 64, 256)),
               a_rows=(rows=(4, 8, 16, 24, 64, 256), cols=(1, 2, 4, 8, 16, 64, 256),
                       k=(1, 2, 4, 8, 16, 64)),
               both=(rows=(8, 16, 32, 48, 64, 256), cols=(1, 2, 4, 8, 16, 32, 256),
                     k=(1, 2, 4, 8, 16, 64)))
form(ta, tb) = ta == 'N' ? :a_columns : tb == 'N' ? :a_rows : :both

function run(::Type{T}) where {T}
    d = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
    zero_t = IB.PackThreshold(0, 0, 0, 0)
    always = IB.BySize(d.unpacked, d.packed, zero_t, zero_t, zero_t)
    old = IB.BySize(d.unpacked, d.packed, d.a_columns, d.a_columns, d.a_columns)
    flags = T <: Complex ? (('N', 'N'), ('N', 'T'), ('T', 'N'), ('C', 'N'), ('T', 'T'),
                            ('C', 'C')) : (('N', 'N'), ('N', 'T'), ('T', 'N'), ('T', 'T'))
    rng = Xoshiro(1)
    for (ta, tb) in flags
        g = GRIDS[form(ta, tb)]
        for rows in g.rows, cols in g.cols, k in g.k
            m, n = form(ta, tb) === :both ? (cols, rows) : (rows, cols)
            A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
            B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
            C = randn(rng, T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, always))
            tu = seconds(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C, d))
            tp = seconds(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C, ws, always))
            fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
            println(join((T, "$ta$tb", m, n, k, round(tu * 1e9; sigdigits=4),
                          round(tp * 1e9; sigdigits=4), round(tu / tp; digits=3),
                          IB.packs(old, fa, fb, m, n, k), IB.packs(d, fa, fb, m, n, k)),
                         '\t'))
        end
    end
end

for T in (Float64, Float32, ComplexF64, ComplexF32)
    run(T)
end
