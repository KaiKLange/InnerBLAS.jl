# The unpacked and packed algorithms of the right side's `BySize` of `trsm!`
# of the default and of `tuned_profile`, timed on random shapes and layouts of
# `B` for the choice of their thresholds: a lower triangle and an upper one
# with `op(A) = A` and a lower one with `op(A)` transposed (conjugated and
# transposed for complex types), orders of `A` from 1 to 256 (the larger ones
# pack whatever the thresholds) and 1 to 4096 rows of `B`, each drawn from a
# log-uniform distribution and rounded. `B` is a view of the first rows of a
# matrix in a buffer whose first element is 64-byte aligned:
#
# - the leading dimension is the number of rows with probability 1/2, and
#   otherwise the smallest one at least as large whose byte stride is an odd
#   multiple of 2^p, for p drawn uniformly from log2 of the size of the
#   element to 14;
# - the matrix starts at the first element with probability 1/2, and
#   otherwise at an element drawn uniformly from those of the first 64 bytes.
#
# 200 shapes per type, algorithm and case, the same for both algorithms;
# `sample` and `validate` draw different shapes. `α = 1`. Writes
# tab-separated lines: type, algorithm (default or tuned), case (side,
# triangle and flag of `op(A)`), rows of `B`, order of `A`, leading dimension
# of `B` and offset of its first element in elements, and the seconds of the
# unpacked and the packed algorithm to 4 digits (Chairmarks, 0.02 s, one
# evaluation per sample after a copy of `B`).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> sample > sample.tsv
#   taskset -c 2 julia --project=bench <this file> validate > validate.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
const TYPES = (Float64, ComplexF64, Float32, ComplexF32)
const SHAPES = 200

set = only(ARGS)
set in ("sample", "validate") || error("the set is sample or validate, got $set")
rng = Xoshiro(set == "sample" ? 41 : 42)
logu(hi) = round(Int, exp(rand(rng) * log(hi)))

t_copy(f, X, X0) =
    (f(copyto!(X, X0)); (@b copyto!(X, X0) f(_) evals = 1 seconds = 0.02).time)
row(xs...) = (println(join((xs[1:(end - 2)]..., round(xs[end - 1]; sigdigits = 4),
                            round(xs[end]; sigdigits = 4)), '\t')); flush(stdout))
op(T) = T <: Complex ? 'C' : 'T'
algs(T) = (("default", IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)).right),
           ("tuned", IB.tuned_profile(T).trsm.right))
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end
# The smallest leading dimension of at least `rows` elements of T whose byte
# stride is an odd multiple of 2^p.
function stride_with(::Type{T}, rows, p) where {T}
    e = 2^p ÷ sizeof(T)
    q = cld(rows, e)
    return (iseven(q) ? q + 1 : q) * e
end

println("T\talg\tcase\tm\tk\tld\toffset\tunpacked\tpacked")
for T in TYPES
    buffer = Vector{T}(undef, 6000 * 256 + 64)
    UInt(pointer(buffer)) % 64 == 0 || error("the buffer is not 64-byte aligned")
    for (name, alg) in algs(T), (uplo, trans) in (('L', 'N'), ('U', 'N'), ('L', op(T))),
        _ in 1:SHAPES

        m, k = logu(4096), logu(256)
        ld = rand(rng, Bool) ? m :
             stride_with(T, m, rand(rng, trailing_zeros(sizeof(T)):14))
        offset = rand(rng, Bool) ? 0 : rand(rng, 0:(64 ÷ sizeof(T) - 1))
        A = tri(T, k, uplo)
        B0 = randn(rng, T, m, k)
        B = view(unsafe_wrap(Matrix{T}, pointer(buffer, offset + 1), (ld, k)), 1:m, :)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, k, alg.packed))
        GC.@preserve buffer begin
            tu = t_copy(B -> IB.trsm!('R', uplo, trans, 'N', one(T), A, B, alg.unpacked),
                        B, B0)
            tp = t_copy(B -> IB.trsm!('R', uplo, trans, 'N', one(T), A, B, ws,
                                      alg.packed), B, B0)
        end
        row(T, name, 'R' * uplo * trans, m, k, ld, offset, tu, tp)
    end
end
