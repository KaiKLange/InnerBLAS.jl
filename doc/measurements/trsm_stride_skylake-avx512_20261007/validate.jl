# Checks the thresholds of `TRSM_THRESHOLDS` on shapes between those of
# `sweep.jl`: for each BLAS type, the default algorithm and the profile of
# `tuned_profile`, the cases of `sweep.jl`, orders of A of 48, 80, 160 and
# 224, and 100, 640, 1000, 2048, 3000 and 4096 rows (right) or columns (left)
# of `B`, the times of the unpacked and the packed algorithm for `B` an array
# of its own and for `B` the first rows of an array whose columns are the
# next multiple of 4096 bytes apart. Writes tab-separated lines: type,
# algorithm, flags, order of A, other dimension of B, leading dimension of B
# in elements, unpacked and packed seconds (the minimum over 2 Chairmarks runs
# of 0.1 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > validate.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(13)
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
tm(f, B, B0) = minimum(_ -> (@b copyto!(B, B0) f(_) evals=1 seconds=0.1).time, 1:2)

println("T\talg\tcase\tk\tother\tld\tunpacked\tpacked")
for T in (Float64, ComplexF64, Float32, ComplexF32), name in ("default", "tuned")
    s = name == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
        IB.tuned_profile(T).trsm
    tc = T <: Complex ? 'C' : 'T'
    cases = [('R', 'U', 'N'), ('R', 'L', tc), ('L', 'L', 'N')]
    T <: Complex && push!(cases, ('L', 'L', tc))
    for (side, uplo, tr) in cases
        alg = side == 'L' ? s.left : s.right
        for k in (48, 80, 160, 224), o in (100, 640, 1000, 2048, 3000, 4096)
            m, n = side == 'L' ? (k, o) : (o, k)
            for ld in unique((m, cld(m * sizeof(T), 4096) * 4096 ÷ sizeof(T)))
                A = tri(T, k, uplo)
                B = view(randn(rng, T, ld, n), 1:m, :)
                B0 = copy(B)
                ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg.packed))
                tu = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, alg.unpacked), B,
                        B0)
                tp = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, ws, alg.packed), B,
                        B0)
                println(T, '\t', name, '\t', side, uplo, tr, '\t', k, '\t', o, '\t', ld, '\t',
                        tu, '\t', tp)
                flush(stdout)
            end
        end
    end
end
