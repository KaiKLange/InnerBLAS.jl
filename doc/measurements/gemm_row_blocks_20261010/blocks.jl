# The unpacked `gemm!` with `op(A)` transposed ('T', or 'C' for a complex
# type) against `A*B`, for each block of steps of the rows of `A`, `KB` of
# `Unpacked{W,R,NR,KU,KB}`, with the default tile and the first tile of the
# profile of AVX-512; then the unpacked algorithm of `measure_gemm_profile`.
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

println("tile\ttype\tKB\tm×n×k\tA*B\top(A)*B")
for T in (Float64, Float32, ComplexF32, ComplexF64),
    (name, tile) in (("default", T <: Complex ? (32, 1, 6, 1) : (64, 1, 6, 1)),
                     ("avx512", T <: Complex ? (64, 2, 6, 1) : (64, 4, 6, 2)))
    bytes, R, NR, KU = tile
    W = bytes ÷ sizeof(real(T))
    t = T <: Complex ? 'C' : 'T'
    for (m, n, k) in ((96, 96, 96), (64, 64, 256))
        A, At, B, C = randn(T, m, k), randn(T, k, m), randn(T, k, n), zeros(T, m, n)
        nn = tm(() -> IB.gemm!('N', 'N', one(real(T)), A, B, zero(real(T)), C,
                               IB.Unpacked{W,R,NR,KU}()))
        for KB in (1 << e for e in 0:trailing_zeros(W))
            alg = IB.Unpacked{W,R,NR,KU,KB}()
            tn = tm(() -> IB.gemm!(t, 'N', one(real(T)), At, B, zero(real(T)), C, alg))
            println(name, "\t", T, "\t", KB, "\t", m, "×", n, "×", k, "\t", ns(nn), "\t", ns(tn))
        end
    end
end

for T in (Float64, Float32, ComplexF32, ComplexF64)
    println("measured\t", T, "\t", typeof(first(IB.measure_gemm_profile(T)).unpacked))
end
