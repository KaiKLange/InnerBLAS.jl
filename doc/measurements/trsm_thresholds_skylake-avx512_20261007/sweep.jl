# The thresholds of the BySize algorithms of trsm! (TRSM_THRESHOLDS): for the
# given BLAS types and algorithms ("default", the default algorithm, and
# "tuned", the profile of tuned_profile), each side and flag of op(A) and a
# grid of shapes, the time of the unpacked and of the packed algorithm of the
# side's BySize, which give the same bits. Writes tab-separated lines: type,
# algorithm, flags, order of A, other dimension of B, unpacked and packed
# seconds (the minimum over 2 Chairmarks runs of 0.1 s).
#
# Usage, from the root of a clone at commit 1c961a9:
#   taskset -c 2 julia --project=bench <this file> Float64,ComplexF64,Float32,ComplexF32 default
#   taskset -c 2 julia --project=bench <this file> Float64,ComplexF64,Float32,ComplexF32 tuned

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(5)
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
tm(f, B0) = (B = copy(B0); minimum(_ -> (@b copyto!(B, B0) f(_) evals=1 seconds=0.1).time, 1:2))
types = [eval(Symbol(s)) for s in split(ARGS[1], ',')]
algs = split(ARGS[2], ',')
orders = (16, 32, 64, 96, 128, 192, 256)
others = (16, 64, 200, 256, 1000, 1024, 4096)
println("T\talg\tcase\tk\tother\tunpacked\tpacked")
for T in types, name in algs
    s = name == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
        IB.tuned_profile(T).trsm
    tc = T <: Complex ? 'C' : 'T'
    cases = [('L', 'L', 'N'), ('L', 'U', 'N'), ('R', 'U', 'N'), ('R', 'L', tc)]
    T <: Complex && push!(cases, ('L', 'L', tc))
    for (side, uplo, tr) in cases
        alg = side == 'L' ? s.left : s.right
        for k in orders, o in others
            m, n = side == 'L' ? (k, o) : (o, k)
            A = tri(T, k, uplo); B0 = randn(rng, T, m, n)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg.packed))
            tu = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, alg.unpacked), B0)
            tp = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, ws, alg.packed), B0)
            println(T, '\t', name, '\t', side, uplo, tr, '\t', k, '\t', o, '\t', tu, '\t', tp)
            flush(stdout)
        end
    end
end
