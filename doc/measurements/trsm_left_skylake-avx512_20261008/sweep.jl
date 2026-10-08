# The left thresholds of `TRSM_THRESHOLDS`: for each BLAS type, the default
# algorithm and the profile of `tuned_profile`, `op(A) = A` forward and
# backward and, for complex types, `op(A)` conjugated and transposed, the
# times of the unpacked and the packed algorithm of the left `BySize`, which
# give the same bits, for one of three sets of shapes. The set `grid` has the
# orders of A and columns of `B` of the record
# `trsm_thresholds_skylake-avx512_20261007`: 16, 32, 64, 96, 128, 192 and 256
# and 16, 64, 200, 256, 1000, 1024 and 4096. The set `multiples` has orders of
# 40, 56, 72, 88, 112, 144, 176 and 240 and 80, 96, 112, 144, 160, 320, 800
# and 6000 columns, multiples of 8 and of 16, the columns of the left tile of
# the AVX-512 profile for real types; the set `others` has orders of 36, 60,
# 76, 90, 124, 140, 180 and 230 and 72, 90, 100, 150, 200, 333, 1000 and 5000
# columns, which are not. Writes tab-separated lines: type, algorithm, flags,
# order of A, columns of B, unpacked and packed seconds (the minimum over 2
# Chairmarks runs of 0.1 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> grid > sweep_grid.tsv
#   taskset -c 2 julia --project=bench <this file> multiples > sweep_multiples.tsv
#   taskset -c 2 julia --project=bench <this file> others > sweep_others.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(17)
orders, columns = ARGS[1] == "grid" ?
    ((16, 32, 64, 96, 128, 192, 256), (16, 64, 200, 256, 1000, 1024, 4096)) :
    ARGS[1] == "multiples" ?
    ((40, 56, 72, 88, 112, 144, 176, 240), (80, 96, 112, 144, 160, 320, 800, 6000)) :
    ARGS[1] == "others" ?
    ((36, 60, 76, 90, 124, 140, 180, 230), (72, 90, 100, 150, 200, 333, 1000, 5000)) :
    error("the set of shapes is grid, multiples or others, got $(ARGS[1])")
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
tm(f, B0) = (B = copy(B0); minimum(_ -> (@b copyto!(B, B0) f(_) evals=1 seconds=0.1).time, 1:2))

println("T\talg\tcase\tk\tother\tunpacked\tpacked")
for T in (Float64, ComplexF64, Float32, ComplexF32), name in ("default", "tuned")
    alg = (name == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
           IB.tuned_profile(T).trsm).left
    cases = [('L', 'N'), ('U', 'N')]
    T <: Complex && push!(cases, ('L', 'C'))
    for (uplo, tr) in cases, k in orders, n in columns
        A = tri(T, k, uplo)
        B0 = randn(rng, T, k, n)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', k, n, alg.packed))
        tu = tm(B -> IB.trsm!('L', uplo, tr, 'N', one(T), A, B, alg.unpacked), B0)
        tp = tm(B -> IB.trsm!('L', uplo, tr, 'N', one(T), A, B, ws, alg.packed), B0)
        println(T, '\t', name, '\t', 'L', uplo, tr, '\t', k, '\t', n, '\t', tu, '\t', tp)
        flush(stdout)
    end
end
