# Times of the level 2 and level 3 kernels at every size of one dimension in
# two ranges, with the other dimensions fixed, to find sizes that take longer
# than a larger size: costs of the rows and columns that remain after the
# tiles, the vectors and the blocks, and choices of `BySize` that change at a
# size where the other algorithm was already faster. The small range is 1 to
# 160, with the other dimensions 96; the large range is 480 to 560, with the
# other dimensions 256.
#
# `gemm!`, `syrk!` (`herk!` for complex types) and `trsm!` run the `BySize`
# algorithm of the default and of `tuned_profile` (for `trsm!`, that of the
# side), and its unpacked and packed algorithms alone, all with a workspace.
# The unpacked algorithm alone does not split the inner dimension into blocks
# of `kc` steps as `BySize` does. `trsv!`, `trmv!`, `gemv!` and `ger!` run
# their default. Matrices are arrays of their own. Writes tab-separated lines:
# kernel, type, algorithm (default or tuned), case (the flags), the dimension
# that varies, its size, the size of the others, variant (unpacked, packed,
# bysize, or default), and seconds to 4 digits (Chairmarks, 0.02 s; for
# kernels that overwrite an operand they read, one evaluation per sample after
# a copy of that operand).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm > sweep_gemm.tsv
# and the same for syrk, trsm, trsv, gemv and ger.

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS
const TYPES = (Float64, ComplexF64, Float32, ComplexF32)
const RANGES = ((1:160, 96), (480:560, 256))
rng = Xoshiro(23)

t_pure(f) = (f(); (@b f() seconds = 0.02).time)
t_copy(f, X, X0) = (f(copyto!(X, X0)); (@b copyto!(X, X0) f(_) evals = 1 seconds = 0.02).time)
row(xs...) = (println(join((xs[1:(end - 1)]..., round(xs[end]; sigdigits = 4)), '\t'));
              flush(stdout))
cflag(T) = T <: Complex ? 'C' : 'T'
variants(alg::IB.BySize) = (("unpacked", alg.unpacked), ("packed", alg.packed), ("bysize", alg))
gemm_algs(T) = (("default", IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                                 zeros(T, 0, 0))),
                ("tuned", IB.tuned_profile(T).bysize))
trsm_algs(T) = (("default", IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))),
                ("tuned", IB.tuned_profile(T).trsm))
function tri(T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end

function sweep_gemm()
    for T in TYPES, (name, bysize) in gemm_algs(T),
        (ta, tb) in (('N', 'N'), (cflag(T), 'N'), ('N', cflag(T))),
        (sizes, other) in RANGES, dim in ("m", "n", "k"), s in sizes

        m, n, k = dim == "m" ? (s, other, other) : dim == "n" ? (other, s, other) : (other, other, s)
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C = zeros(T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, bysize.packed))
        for (variant, alg) in variants(bysize)
            t = t_pure(() -> IB.gemm!(ta, tb, one(T), A, B, zero(T), C, ws, alg))
            row("gemm", T, name, ta * tb, dim, s, other, variant, t)
        end
    end
end

function sweep_syrk()
    for T in TYPES, (name, bysize) in gemm_algs(T), uplo in ('L', 'U'), trans in ('N', cflag(T)),
        (sizes, other) in RANGES, dim in ("n", "k"), s in sizes

        n, k = dim == "n" ? (s, other) : (other, s)
        A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
        C = zeros(T, n, n)
        ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, bysize.packed))
        for (variant, alg) in variants(bysize)
            f = T <: Complex ?
                () -> IB.herk!(uplo, trans, one(real(T)), A, zero(real(T)), C, ws, alg) :
                () -> IB.syrk!(uplo, trans, one(T), A, zero(T), C, ws, alg)
            row(T <: Complex ? "herk" : "syrk", T, name, uplo * trans, dim, s, other, variant,
                t_pure(f))
        end
    end
end

function sweep_trsm()
    for T in TYPES, (name, sided) in trsm_algs(T), side in ('L', 'R'),
        (uplo, trans) in (('L', 'N'), ('U', 'N'), ('L', cflag(T))),
        (sizes, other) in RANGES, dim in ("order", "other"), s in sizes

        bysize = side == 'L' ? sided.left : sided.right
        k, o = dim == "order" ? (s, other) : (other, s)
        m, n = side == 'L' ? (k, o) : (o, k)
        A = tri(T, k, uplo)
        B0 = randn(rng, T, m, n)
        B = copy(B0)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, bysize.packed))
        for (variant, alg) in variants(bysize)
            t = t_copy(B -> IB.trsm!(side, uplo, trans, 'N', one(T), A, B, ws, alg), B, B0)
            row("trsm", T, name, side * uplo * trans, dim, s, other, variant, t)
        end
    end
end

function sweep_trsv()
    for T in TYPES, kernel in ("trsv", "trmv"), uplo in ('L', 'U'),
        trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T')), (sizes, _) in RANGES, s in sizes

        A = tri(T, s, uplo)
        x0 = randn(rng, T, s)
        x = copy(x0)
        f = kernel == "trsv" ? x -> IB.trsv!(uplo, trans, 'N', A, x) :
            x -> IB.trmv!(uplo, trans, 'N', A, x)
        row(kernel, T, "default", uplo * trans, "order", s, 0, "default", t_copy(f, x, x0))
    end
end

function sweep_gemv()
    for T in TYPES, trans in ('N', cflag(T)), (sizes, other) in RANGES, dim in ("m", "n"), s in sizes
        m, n = dim == "m" ? (s, other) : (other, s)
        A = randn(rng, T, m, n)
        x = randn(rng, T, trans == 'N' ? n : m)
        y = zeros(T, trans == 'N' ? m : n)
        t = t_pure(() -> IB.gemv!(trans, one(T), A, x, zero(T), y))
        row("gemv", T, "default", string(trans), dim, s, other, "default", t)
    end
end

function sweep_ger()
    for T in TYPES, (sizes, other) in RANGES, dim in ("m", "n"), s in sizes
        m, n = dim == "m" ? (s, other) : (other, s)
        A = randn(rng, T, m, n)
        x = randn(rng, T, m)
        y = randn(rng, T, n)
        # A grows by x y' at each evaluation; the values stay far from overflow.
        t = t_pure(() -> IB.ger!(one(T), x, y, A))
        row("ger", T, "default", "N", dim, s, other, "default", t)
    end
end

println("kernel\tT\talg\tcase\tdim\tsize\tother\tvariant\tseconds")
Dict("gemm" => sweep_gemm, "syrk" => sweep_syrk, "trsm" => sweep_trsm, "trsv" => sweep_trsv,
     "gemv" => sweep_gemv, "ger" => sweep_ger)[ARGS[1]]()
