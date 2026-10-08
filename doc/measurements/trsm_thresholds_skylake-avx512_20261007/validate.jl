# Checks the thresholds of `TRSM_THRESHOLDS` on shapes between those of
# `sweep.jl`: for each BLAS type, the default algorithm and the profile of
# AVX-512 (`gemm_profile(T, :avx512)`, the tiles that `tuned_profile` takes on
# the Xeon W-2145), each side and flag of op(A), the times of the unpacked
# and the packed algorithm, whether the thresholds of this commit pack the
# shape, and whether those of commit 1c961a9 did: more than `256^3`
# multiply-adds, and with AVX-512 profiles also an order of 192 with 256
# columns on the left. Writes tab-separated lines: type, algorithm, flags,
# order of A, other dimension of B, unpacked and packed seconds (the minimum
# over 2 Chairmarks runs of 0.1 s), packs now, packed before.
#
# Usage, from the repository root:
#   taskset -c 2 julia --project=bench <this file> > validate.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(7)
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
tm(f, B0) = (B = copy(B0); minimum(_ -> (@b copyto!(B, B0) f(_) evals=1 seconds=0.1).time, 1:2))
# The rule of commit 1c961a9 for the orders of A of this file, up to kc. On
# the Xeon W-2145 the profile has the tiles of `:avx512`.
function packed_before(::Type{T}, name, left, transposed, m, n) where {T}
    k = left ? m : n
    m * n * k > 256^3 && return true
    left && transposed && T <: Real && k >= 16 && return true
    return name == "tuned" && left && k >= 192 && n >= 256
end

println("T\talg\tcase\tk\tother\tunpacked\tpacked\tpacks\tpacked_before")
for T in (Float32, Float64, ComplexF32, ComplexF64), name in ("default", "tuned")
    s = name == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
        IB.gemm_profile(T, :avx512).trsm
    tc = T <: Complex ? 'C' : 'T'
    cases = [('L', 'L', 'N'), ('L', 'U', 'N'), ('R', 'U', 'N'), ('R', 'L', tc)]
    T <: Complex && push!(cases, ('L', 'L', tc))
    for (side, uplo, tr) in cases
        alg = side == 'L' ? s.left : s.right
        for k in (48, 80, 160, 224), o in (100, 500, 2048, 3000)
            m, n = side == 'L' ? (k, o) : (o, k)
            A = tri(T, k, uplo); B0 = randn(rng, T, m, n)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg.packed))
            tu = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, alg.unpacked), B0)
            tp = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, ws, alg.packed), B0)
            # B is an array of its own of m rows.
            bytes = m * sizeof(T)
            now = IB.trsm_packs(alg, side == 'L', tr != 'N', m, n, bytes, bytes % 64 == 0)
            println(T, '\t', name, '\t', side, uplo, tr, '\t', k, '\t', o, '\t', tu, '\t', tp,
                    '\t', now, '\t', packed_before(T, name, side == 'L', tr != 'N', m, n))
            flush(stdout)
        end
    end
end
