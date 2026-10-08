# The unpacked and packed algorithms of the `BySize` algorithms of the default
# and of `tuned_profile`, timed on random shapes for the choice of their
# thresholds. Each dimension is drawn from a log-uniform distribution and
# rounded, so that the shapes fall between the points of a grid:
#
# - `gemm`: `m`, `n` and `k` from 1 to 768, with `A*B`, `A*op(B)`,
#   `op(A)*B` and `op(A)*op(B)`, where `op` transposes a real and conjugates
#   and transposes a complex matrix;
# - `syrk`: `syrk!` for real and `herk!` for complex types, the lower triangle,
#   `op(A) = A` and transposed, `n` and `k` from 1 to 768;
# - `trsm`: the left side, a lower triangle and an upper one with
#   `op(A) = A` and a lower one with `op(A)` transposed, orders of `A` from 1
#   to 256 (the larger ones pack whatever the thresholds) and 1 to 2048
#   columns of `B`.
#
# 200 shapes per type, algorithm and case, the same for both algorithms;
# `sample` and `validate` draw different shapes. Matrices are arrays of their
# own, `α = 1` and `β = 0`. Writes tab-separated lines: kernel, type,
# algorithm (default or tuned), case (the flags), the dimensions (`m n k`,
# `n k 0` or `order columns 0`), and the seconds of the unpacked and the
# packed algorithm to 4 digits (Chairmarks, 0.02 s; for `trsm!`, one
# evaluation per sample after a copy of `B`).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm sample > gemm_sample.tsv
# and the same for syrk and trsm, and for `validate`.

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
const TYPES = (Float64, ComplexF64, Float32, ComplexF32)
const SHAPES = 200

kernel, set = ARGS
set in ("sample", "validate") || error("the set is sample or validate, got $set")
rng = Xoshiro(set == "sample" ? 31 : 32)
logu(hi) = round(Int, exp(rand(rng) * log(hi)))

t_pure(f) = (f(); (@b f() seconds = 0.02).time)
t_copy(f, X, X0) =
    (f(copyto!(X, X0)); (@b copyto!(X, X0) f(_) evals = 1 seconds = 0.02).time)
row(xs...) = (println(join((xs[1:(end - 2)]..., round(xs[end - 1]; sigdigits = 4),
                            round(xs[end]; sigdigits = 4)), '\t')); flush(stdout))
op(T) = T <: Complex ? 'C' : 'T'
gemm_algs(T) = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                                 zeros(T, 0, 0))),
                ("tuned", IB.tuned_profile(T).bysize))
trsm_algs(T) = (("default", IB.default_algorithm(IB.trsm!, zeros(T, 0, 0),
                                                 zeros(T, 0, 0)).left),
                ("tuned", IB.tuned_profile(T).trsm.left))
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end

function sweep_gemm()
    for T in TYPES, (name, alg) in gemm_algs(T),
        (ta, tb) in (('N', 'N'), ('N', op(T)), (op(T), 'N'), (op(T), op(T))), _ in 1:SHAPES

        m, n, k = logu(768), logu(768), logu(768)
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C = zeros(T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
        tu = t_pure(() -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C, alg.unpacked))
        tp = t_pure(() -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C, ws, alg.packed))
        row("gemm", T, name, ta * tb, m, n, k, tu, tp)
    end
end

function sweep_syrk()
    for T in TYPES, (name, alg) in gemm_algs(T), trans in ('N', op(T)), _ in 1:SHAPES
        n, k = logu(768), logu(768)
        A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
        C = zeros(T, n, n)
        ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg.packed))
        f(a, w...) = T <: Complex ?
                     IB.herk!('L', trans, one(real(T)), A, zero(real(T)), C, w..., a) :
                     IB.syrk!('L', trans, one(T), A, zero(T), C, w..., a)
        tu = t_pure(() -> f(alg.unpacked))
        tp = t_pure(() -> f(alg.packed, ws))
        row(T <: Complex ? "herk" : "syrk", T, name, 'L' * trans, n, k, 0, tu, tp)
    end
end

function sweep_trsm()
    for T in TYPES, (name, alg) in trsm_algs(T),
        (uplo, trans) in (('L', 'N'), ('U', 'N'), ('L', op(T))), _ in 1:SHAPES

        k, n = logu(256), logu(2048)
        A = tri(T, k, uplo)
        B0 = randn(rng, T, k, n)
        B = copy(B0)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', k, n, alg.packed))
        tu = t_copy(B -> IB.trsm!('L', uplo, trans, 'N', one(T), A, B, alg.unpacked), B, B0)
        tp = t_copy(B -> IB.trsm!('L', uplo, trans, 'N', one(T), A, B, ws, alg.packed), B,
                    B0)
        row("trsm", T, name, 'L' * uplo * trans, k, n, 0, tu, tp)
    end
end

println("kernel\tT\talg\tcase\td1\td2\td3\tunpacked\tpacked")
Dict("gemm" => sweep_gemm, "syrk" => sweep_syrk, "trsm" => sweep_trsm)[kernel]()
