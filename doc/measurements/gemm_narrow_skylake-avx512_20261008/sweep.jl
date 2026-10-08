# Times the unpacked algorithms of the default `gemm!` and of `tuned_profile`
# for 1 to 7 columns of `C`, with `m = k` of 96, 16 and 21 (rows after the
# whole vectors), each BLAS type and the four pairs of flags, where `op`
# transposes a real and conjugates and transposes a complex matrix; `α = 1`,
# `β = 0` and arrays of their own. Writes tab-separated lines: type,
# algorithm, flags, m, n, k and seconds to 4 digits (Chairmarks, 0.02 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > after_1.tsv

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
rng = Xoshiro(1)
println("T\talg\tcase\tm\tn\tk\tseconds")
for T in (Float64, Float32, ComplexF64, ComplexF32)
    op = T <: Complex ? 'C' : 'T'
    algs = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                             zeros(T, 0, 0)).unpacked),
            ("tuned", IB.tuned_profile(T).unpacked))
    for (name, alg) in algs, (ta, tb) in (('N', 'N'), ('N', op), (op, 'N'), (op, op)),
        (m, k) in ((96, 96), (16, 16), (21, 21)), n in 1:7

        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C = zeros(T, m, n)
        IB.gemm!(ta, tb, one(T), A, B, zero(T), C, alg)
        t = (@b IB.gemm!(ta, tb, one(T), A, B, zero(T), C, alg) seconds = 0.02).time
        println(T, '\t', name, '\t', ta, tb, '\t', m, '\t', n, '\t', k, '\t',
                round(t; sigdigits = 4))
        flush(stdout)
    end
end
