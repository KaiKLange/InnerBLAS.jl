# The two algorithms between which the `BySize` algorithms of the default and
# of the profile of AVX-512 (`gemm_profile(T, :avx512)`) choose, timed on
# random shapes for the choice of their thresholds: the unpacked fallback,
# `BySize` without a workspace, which runs the unpacked tiles on the blocks of
# `kc` steps of the inner dimension of its packed algorithm, and the packed
# algorithm with a workspace. Each dimension is drawn from a log-uniform
# distribution and rounded, so that the shapes fall between the points of a
# grid:
#
# - `gemm`: `m`, `n` and `k` from 1 to 768, with `A*B`, `A*op(B)`,
#   `op(A)*B` and `op(A)*op(B)`, where `op` transposes a real and conjugates
#   and transposes a complex matrix;
# - `syrk`: `syrk!` for real and `herk!` for complex types, the lower triangle,
#   `op(A) = A` and transposed, `n` and `k` from 1 to 768.
#
# 200 shapes per type, algorithm and case, the same for both algorithms;
# `sample` and `validate` draw different shapes, the shapes of
# `doc/measurements/bysize_thresholds_skylake-avx512_20261008`. Matrices are
# arrays of their own, `α = 1` and `β = 0`. Writes tab-separated lines:
# kernel, type, algorithm (default or tuned), case (the flags), the
# dimensions (`m n k` or `n k 0`), and the seconds of the unpacked fallback
# and of the packed algorithm to 4 digits (Chairmarks, 0.02 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm sample > gemm_sample.tsv
# and the same for syrk, and for `validate`.

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
const TYPES = (Float64, ComplexF64, Float32, ComplexF32)
const SHAPES = 200

kernel, set = ARGS
set in ("sample", "validate") || error("the set is sample or validate, got $set")
rng = Xoshiro(set == "sample" ? 31 : 32)
logu(hi) = round(Int, exp(rand(rng) * log(hi)))

t_pure(f) = (f(); (@b f() seconds = 0.02).time)
row(xs...) = (println(join((xs[1:(end - 2)]..., round(xs[end - 1]; sigdigits = 4),
                            round(xs[end]; sigdigits = 4)), '\t')); flush(stdout))
op(T) = T <: Complex ? 'C' : 'T'
gemm_algs(T) = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                                 zeros(T, 0, 0))),
                ("tuned", IB.gemm_profile(T, :avx512).bysize))

function sweep_gemm()
    for T in TYPES, (name, alg) in gemm_algs(T),
        (ta, tb) in (('N', 'N'), ('N', op(T)), (op(T), 'N'), (op(T), op(T))), _ in 1:SHAPES

        m, n, k = logu(768), logu(768), logu(768)
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C = zeros(T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
        tu = t_pure(() -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C, alg))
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
        tu = t_pure(() -> f(alg))
        tp = t_pure(() -> f(alg.packed, ws))
        row(T <: Complex ? "herk" : "syrk", T, name, 'L' * trans, n, k, 0, tu, tp)
    end
end

println("kernel\tT\talg\tcase\td1\td2\td3\tunpacked\tpacked")
Dict("gemm" => sweep_gemm, "syrk" => sweep_syrk)[kernel]()
