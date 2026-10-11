# Paired timings of the previous source (eff4a3d) and the current package
# (fbe67a8) on the shapes of the three tile commits, on this machine.
#
# Usage: julia --project=bench -t 1 pairs.jl <eff4a3d snapshot> narrow|syrk|trsm
#
# - narrow: gemm! with 1 to 7 columns (afa1260), m = k of 96, 16 and 21 as in
#   gemm_narrow_skylake-avx512_20261008, and m = 256 with k = 64;
# - syrk: syrk! (real) and herk! (complex) of order 1 to 20 (2ddf90d), k of 96
#   and 16, both triangles, as in syrk_small_skylake-avx512_20261008;
# - trsm: the left trsm! with 1 to 13 columns (fbe67a8), orders of 96, 16 and
#   21, as in trsm_columns_skylake-avx512_20261009.
#
# Each with the unpacked algorithms of the default and of the :neon profile,
# every BLAS type and the flags of the records; α = 1, β = 0. The outputs of
# both sources are compared bit for bit first. Each case is then timed in 4
# rounds, the two sources in alternating order, each timing the least of the
# samples of Chairmarks (12 ms) of batches of calls restored before each batch
# (`tbatch`). Writes <suite>.csv, one line per timing, and <suite>_checks.csv.
include(joinpath(@__DIR__, "common.jl"))
const SUITE = ARGS[2]
const ROUNDS = 4
const OUT = open(joinpath(@__DIR__, "$(SUITE).csv"), "w")
println(OUT, "T,alg,case,m,n,k,W,NR,round,version,seconds,allocated")
const CHECKS = open(joinpath(@__DIR__, "$(SUITE)_checks.csv"), "w")
println(CHECKS, "T,alg,case,m,n,k,same")

function measure(T, alg, case, m, n, k, tile, fold, fnew, x0)
    a = fold(copy(x0))
    b = fnew(copy(x0))
    println(CHECKS, join((T, alg, case, m, n, k, same(a, b)), ','))
    flush(CHECKS)
    W, _, NR, _ = tile
    nb = batch_for(first(tbatch(fold, x0, 1; seconds=0.003)))
    for r in 1:ROUNDS
        order = isodd(r) ? (("before", fold), ("after", fnew)) : (("after", fnew), ("before", fold))
        for (version, f) in order
            t, allocated = tbatch(f, x0, nb)
            println(OUT, join((T, alg, case, m, n, k, W, NR, r, version, t, allocated), ','))
        end
    end
    flush(OUT)
end

empty_args(T) = (zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
gemm_unpacked(M, T) = M.default_algorithm(M.gemm!, empty_args(T)...).unpacked

function narrow()
    rng = Xoshiro(1)
    for T in TYPES
        op = opletter(T)
        algs = (("default", gemm_unpacked(OLD, T), gemm_unpacked(NEW, T)),
                ("neon", OLD.gemm_profile(T, :neon).unpacked, NEW.gemm_profile(T, :neon).unpacked))
        for (name, ao, an) in algs, (ta, tb) in (('N', 'N'), ('N', op), (op, 'N'), (op, op)),
            (m, k) in ((96, 96), (16, 16), (21, 21), (256, 64)), n in 1:7

            A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
            B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
            fold = C -> OLD.gemm!(ta, tb, one(T), A, B, zero(T), C, ao)
            fnew = C -> NEW.gemm!(ta, tb, one(T), A, B, zero(T), C, an)
            measure(T, name, string(ta, tb), m, n, k, tile_params(an), fold, fnew, zeros(T, m, n))
        end
        println("narrow ", T, " done")
        flush(stdout)
    end
end

function rank_k()
    rng = Xoshiro(2)
    for T in TYPES
        op = opletter(T)
        algs = (("default", gemm_unpacked(OLD, T), gemm_unpacked(NEW, T)),
                ("neon", OLD.gemm_profile(T, :neon).unpacked, NEW.gemm_profile(T, :neon).unpacked))
        for (name, ao, an) in algs, uplo in ('L', 'U'), trans in ('N', op), k in (96, 16), n in 1:20
            A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
            if T <: Complex
                fold = C -> OLD.herk!(uplo, trans, 1.0, A, 0.0, C, ao)
                fnew = C -> NEW.herk!(uplo, trans, 1.0, A, 0.0, C, an)
            else
                fold = C -> OLD.syrk!(uplo, trans, one(T), A, zero(T), C, ao)
                fnew = C -> NEW.syrk!(uplo, trans, one(T), A, zero(T), C, an)
            end
            measure(T, name, string(uplo, trans), n, n, k, tile_params(an), fold, fnew, zeros(T, n, n))
        end
        println("syrk ", T, " done")
        flush(stdout)
    end
end

function trsm()
    rng = Xoshiro(3)
    for T in TYPES
        op = opletter(T)
        left(M) = M.default_algorithm(M.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)).left.unpacked
        algs = (("default", left(OLD), left(NEW)),
                ("neon", OLD.gemm_profile(T, :neon).trsm.left.unpacked,
                 NEW.gemm_profile(T, :neon).trsm.left.unpacked))
        for (name, ao, an) in algs, (uplo, trans) in (('L', 'N'), ('U', 'N'), ('L', op)),
            k in (96, 16, 21), n in 1:13

            A = tri(rng, T, k, uplo)
            fold = B -> OLD.trsm!('L', uplo, trans, 'N', one(T), A, B, ao)
            fnew = B -> NEW.trsm!('L', uplo, trans, 'N', one(T), A, B, an)
            measure(T, name, string('L', uplo, trans), k, n, k, tile_params(an), fold, fnew,
                    randn(rng, T, k, n))
        end
        println("trsm ", T, " done")
        flush(stdout)
    end
end

Dict("narrow" => narrow, "syrk" => rank_k, "trsm" => trsm)[SUITE]()
close(OUT)
close(CHECKS)
