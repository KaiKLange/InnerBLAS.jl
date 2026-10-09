# Times the unpacked and the packed algorithm of the default `gemm!` and of
# the profile of AVX-512 (`gemm_profile(T, :avx512)`) for every number of rows
# of `C` from 1 to 100, with 96 columns and an inner dimension of 96, each
# BLAS type and the four pairs of flags, where `op` transposes a real and
# conjugates and transposes a complex matrix; `α = 1`, `β = 0` and arrays of
# their own. Writes tab-separated lines: type, algorithm, variant (unpacked
# or packed), flags, m and seconds to 4 digits (Chairmarks, 0.02 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > after_1.tsv

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
rng = Xoshiro(1)
const N = 96
println("T\talg\tvariant\tcase\tm\tseconds")
for T in (Float64, Float32, ComplexF64, ComplexF32)
    op = T <: Complex ? 'C' : 'T'
    algs = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                             zeros(T, 0, 0))),
            ("tuned", IB.gemm_profile(T, :avx512).bysize))
    for (name, alg) in algs, (ta, tb) in (('N', 'N'), ('N', op), (op, 'N'), (op, op)),
        m in 1:100

        A = ta == 'N' ? randn(rng, T, m, N) : randn(rng, T, N, m)
        B = tb == 'N' ? randn(rng, T, N, N) : randn(rng, T, N, N)
        C = zeros(T, m, N)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, N, N, alg.packed))
        for (variant, f) in (("unpacked", () -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C,
                                                          alg.unpacked)),
                             ("packed", () -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C, ws,
                                                        alg.packed)))
            f()
            t = (@b f() seconds = 0.02).time
            println(T, '\t', name, '\t', variant, '\t', ta, tb, '\t', m, '\t',
                    round(t; sigdigits = 4))
            flush(stdout)
        end
    end
end
