# Times the unpacked algorithms of the default `gemm!` and of the profile of
# AVX-512 (`gemm_profile(T, :avx512)`, the tuned algorithm of the machine) in
# `syrk!` for real and `herk!` for complex types, with both triangles,
# `op(A) = A` and transposed (conjugated for `herk!`), triangles of order 1 to
# 20 and inner dimensions of 96 and 16; `α = 1`, `β = 0` and arrays of their
# own. Writes tab-separated lines: kernel, type, algorithm, triangle and flag,
# n, k and seconds to 4 digits (Chairmarks, 0.02 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > after_1.tsv

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
rng = Xoshiro(1)
println("kernel\tT\talg\tcase\tn\tk\tseconds")
for T in (Float64, Float32, ComplexF64, ComplexF32)
    op = T <: Complex ? 'C' : 'T'
    algs = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                             zeros(T, 0, 0)).unpacked),
            ("tuned", IB.gemm_profile(T, :avx512).unpacked))
    for (name, alg) in algs, uplo in ('L', 'U'), trans in ('N', op), k in (96, 16), n in 1:20
        A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
        C = zeros(T, n, n)
        f = T <: Complex ? () -> IB.herk!(uplo, trans, 1.0, A, 0.0, C, alg) :
            () -> IB.syrk!(uplo, trans, one(T), A, zero(T), C, alg)
        f()
        t = (@b f() seconds = 0.02).time
        println(T <: Complex ? "herk" : "syrk", '\t', T, '\t', name, '\t', uplo, trans, '\t',
                n, '\t', k, '\t', round(t; sigdigits = 4))
        flush(stdout)
    end
end
