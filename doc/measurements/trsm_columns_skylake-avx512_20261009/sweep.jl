# Times the unpacked algorithms of the left side of the default `trsm!` and of
# the profile of AVX-512 (`gemm_profile(T, :avx512)`) for 1 to 20 columns of
# `B`, orders of `A` of 96, 16 and 21, each BLAS type, a lower and an upper
# triangle with `op(A) = A` and a lower one with `op(A)` transposed
# (conjugated and transposed for complex types); `α = 1` and arrays of their
# own. Writes tab-separated lines: type, algorithm, case (side, triangle and
# flag), order, columns and seconds to 4 digits (Chairmarks, 0.02 s, one
# evaluation per sample after a copy of `B`).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > after_1.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(1)
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
println("T\talg\tcase\tk\tn\tseconds")
for T in (Float64, Float32, ComplexF64, ComplexF32)
    op = T <: Complex ? 'C' : 'T'
    algs = (("default", IB.default_algorithm(IB.trsm!, zeros(T, 0, 0),
                                             zeros(T, 0, 0)).left.unpacked),
            ("tuned", IB.gemm_profile(T, :avx512).trsm.left.unpacked))
    for (name, alg) in algs, (uplo, trans) in (('L', 'N'), ('U', 'N'), ('L', op)),
        k in (96, 16, 21), n in 1:20

        A = tri(T, k, uplo)
        B0 = randn(rng, T, k, n)
        B = copy(B0)
        f(X) = IB.trsm!('L', uplo, trans, 'N', one(T), A, X, alg)
        f(B)
        t = (@b copyto!(B, B0) f(_) evals = 1 seconds = 0.02).time
        println(T, '\t', name, '\t', 'L', uplo, trans, '\t', k, '\t', n, '\t',
                round(t; sigdigits = 4))
        flush(stdout)
    end
end
