# Times the unpacked and the packed algorithm of `trsm!`, which give the same
# bits, for `B` a view of the first rows of a larger matrix, so that the
# byte stride of its columns has a chosen number of factors of 2: for the
# default algorithm or the profile of `tuned_profile` of the given types,
# `op(A) = A` and transposed on the right, `op(A) = A` and, for complex
# types, conjugated and transposed on the left, orders of A of 16 to 256,
# 100 to 3000 rows (right) or columns (left) of `B`, and strides that are
# odd multiples of 2^p bytes for p from 6 to 14. Writes tab-separated lines:
# type, algorithm, flags, order of A, other dimension of B, leading dimension
# of B in elements, p, unpacked and packed seconds (the minimum over 2
# Chairmarks runs of 0.1 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> Float64,ComplexF64,Float32,ComplexF32 default
#   taskset -c 2 julia --project=bench <this file> Float64,ComplexF64,Float32,ComplexF32 tuned

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
rng = Xoshiro(11)
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
tm(f, B, B0) = minimum(_ -> (@b copyto!(B, B0) f(_) evals=1 seconds=0.1).time, 1:2)
# The smallest leading dimension of at least `rows` elements of T whose byte
# stride is an odd multiple of 2^p.
function stride_with(::Type{T}, rows, p) where {T}
    e = 2^p ÷ sizeof(T)
    q = cld(rows, e)
    return (iseven(q) ? q + 1 : q) * e
end

types = map(s -> getfield(Base, Symbol(s)), split(ARGS[1], ','))
name = ARGS[2]
println("T\talg\tcase\tk\tother\tld\tp\tunpacked\tpacked")
for T in types
    s = name == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
        IB.tuned_profile(T).trsm
    tc = T <: Complex ? 'C' : 'T'
    cases = [('R', 'U', 'N'), ('R', 'L', tc), ('L', 'L', 'N')]
    T <: Complex && push!(cases, ('L', 'L', tc))
    for (side, uplo, tr) in cases
        alg = side == 'L' ? s.left : s.right
        for k in (16, 32, 64, 96, 128, 192, 256), o in (100, 500, 1000, 3000),
            p in (6, 8, 10, 11, 12, 13, 14)
            m, n = side == 'L' ? (k, o) : (o, k)
            ld = stride_with(T, m, p)
            A = tri(T, k, uplo)
            B = view(randn(rng, T, ld, n), 1:m, :)
            B0 = copy(B)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg.packed))
            tu = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, alg.unpacked), B, B0)
            tp = tm(B -> IB.trsm!(side, uplo, tr, 'N', one(T), A, B, ws, alg.packed), B, B0)
            println(T, '\t', name, '\t', side, uplo, tr, '\t', k, '\t', o, '\t', ld, '\t', p,
                    '\t', tu, '\t', tp)
            flush(stdout)
        end
    end
end
