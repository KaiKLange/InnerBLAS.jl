# The cases of the review of 203d1c7 on an Apple M1, timed on this machine:
# 1. the unpacked default `gemm!`, `A*B` against `op(A)*B` with `op(A)`
#    transposed ('T', or 'C' for a complex type);
# 2. `A*B` with the rows after the tiles of R vectors, unpacked profiles;
# 3. both operands transposed, default Float64, few rows of `C` and a short
#    inner dimension: the unpacked and packed algorithms and `BySize`.
# Times in ns, the least of 5 runs of Chairmarks. The first line of stderr
# names the targets of the loaded package image.
#
# Usage, from the root of a clone, with a package image of one partition
# (`-C haswell` for code of 16 registers of 32 bytes):
#   taskset -c 2 julia --project=bench <this file> > <output>

using InnerBLAS, Chairmarks
const IB = InnerBLAS
let p = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    println(stderr, [x.name for x in Base.parse_image_targets(Base.parse_cache_header(p)[6])])
end
tm(f) = minimum(_ -> (@b f() seconds = 0.05).time, 1:5)
ns(t) = round(Int, t * 1e9)
const ws = zeros(UInt8, 1 << 24)

# 1. default unpacked, A*B against op(A)*B
for T in (Float64, Float32, ComplexF64, ComplexF32), (m, n, k) in ((96, 96, 96), (64, 64, 256))
    alg = IB.default_gemm(T).unpacked
    t = T <: Complex ? 'C' : 'T'
    A, At, B, C = randn(T, m, k), randn(T, k, m), randn(T, k, n), zeros(T, m, n)
    nn = tm(() -> IB.gemm!('N', 'N', one(real(T)), A, B, zero(real(T)), C, alg))
    tn = tm(() -> IB.gemm!(t, 'N', one(real(T)), At, B, zero(real(T)), C, alg))
    println("default\t", T, "\t", m, "x", n, "x", k, "\tNN ", ns(nn), "\t", t, "N ", ns(tn))
end

# 2. rows after the tiles of R vectors, A*B, unpacked profiles
for (T, rf) in ((ComplexF32, :neon), (ComplexF64, :avx512), (Float64, :avx512),
                (Float32, :avx512)), m in (9, 17, 24, 31, 40)
    alg = IB.gemm_profile(T, rf).unpacked
    A, B, C = randn(T, m, 96), randn(T, 96, 24), zeros(T, m, 24)
    nn = tm(() -> IB.gemm!('N', 'N', one(real(T)), A, B, zero(real(T)), C, alg))
    println("edge\t", T, "\t", rf, " ", typeof(alg).parameters, "\t", m, "x24x96\t", ns(nn))
end

# 3. both transposed, Float64 default, short inner dimension
for (m, n, k) in ((15, 262, 3), (16, 262, 3), (15, 262, 8), (8, 262, 3), (15, 64, 3),
                  (31, 262, 3), (15, 512, 3))
    d = IB.default_gemm(Float64)
    A, B, C = randn(k, m), randn(n, k), zeros(m, n)
    u = tm(() -> IB.gemm!('T', 'T', 1.0, A, B, 0.0, C, d.unpacked))
    p = tm(() -> IB.gemm!('T', 'T', 1.0, A, B, 0.0, C, ws, d.packed))
    s = tm(() -> IB.gemm!('T', 'T', 1.0, A, B, 0.0, C, ws, d))
    println("both\tFloat64\t", m, "x", n, "x", k, "\tunpacked ", ns(u), "\tpacked ", ns(p),
            "\tbysize ", ns(s))
end
