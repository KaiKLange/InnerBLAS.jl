# Bitwise checks of the reviewed paths on this machine.
#
# Usage: julia --project=bench -t 1 bits.jl <eff4a3d snapshot> gemm|syrk|trsm
#
# Every algorithm of gemm!, syrk!, herk! and trsm! gives the bits of the
# reference kernel for an inner dimension up to kc = 256 (gemm!, syrk!, herk!)
# and for every order (trsm!). Each algorithm of the current source is
# compared with its reference kernel on every number of rows up to two tiles
# of the tallest tile and every number of columns up to 8 (gemm!), every order
# up to two tiles (syrk!, herk!), and orders and columns up to 33 (trsm!), for
# every pair of flags; the tiles include the multi-vector tiles of the
# profiles, for which the tests take narrow column counts other than 1 only
# at random. The default of the previous source is compared with the same
# reference ("before"), and on inner dimensions of 300 and 513 with the
# default of the current source ("blocks"). Operands that a call must not read
# are NaN: C for β = 0, the other triangle of A, and the diagonal of a unit
# triangle. Writes bits_<kernel>.csv, the checks and failures per group, and
# bits_<kernel>_failures.csv, each failing case.
include(joinpath(@__DIR__, "common.jl"))
const KERNEL = ARGS[2]
const GROUPS = Dict{Tuple{String,String},Vector{Int}}()
const FAILS = open(joinpath(@__DIR__, "bits_$(KERNEL)_failures.csv"), "w")
println(FAILS, "kernel,T,alg,case,m,n,k")

function check!(T, alg, ok::Bool, case, m, n, k)
    g = get!(GROUPS, (string(T), alg), [0, 0])
    g[1] += 1
    if !ok
        g[2] += 1
        println(FAILS, join((KERNEL, T, alg, case, m, n, k), ','))
        flush(FAILS)
    end
    return nothing
end
scalar(T, x, y) = T <: Complex ? T(x, y) : T(x)
unpacked(a) = a isa NEW.BySize ? a.unpacked : a
# Rows (R W) and columns (NR) of the tile of an algorithm.
rows_cols(a) = (p = tile_params(unpacked(a)); (p[2] * p[1], p[3]))

function check_gemm(T)
    W = 64 ÷ sizeof(T)
    d = NEW.default_algorithm(NEW.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    dold = OLD.default_algorithm(OLD.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    algs = [("default", d), ("neon", NEW.gemm_profile(T, :neon).unpacked),
            ("avx512", NEW.gemm_profile(T, :avx512).unpacked),
            ("W$(W)R3NR4KU2", NEW.Unpacked{W,3,4,2}()), ("W4R2NR5KU3", NEW.Unpacked{4,2,5,3}())]
    MR = maximum(first(rows_cols(a)) for (_, a) in algs)
    letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
    rng = Xoshiro(10)
    α = scalar(T, 0.75, 0.25)
    for m in 0:(2MR + 1), n in 0:8, k in (1, 3, 8), ta in letters, tb in letters
        β = k == 3 ? scalar(T, -0.5, 0.125) : zero(T)
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C0 = iszero(β) ? fill(T(NaN), m, n) : randn(rng, T, m, n)
        ref = NEW.gemm!(ta, tb, α, A, B, β, copy(C0), NEW.Reference())
        case = string(ta, tb)
        for (name, alg) in algs
            check!(T, name, same(NEW.gemm!(ta, tb, α, A, B, β, copy(C0), alg), ref), case,
                   m, n, k)
        end
        ws = zeros(UInt8, NEW.gemm_workspace_size(T, m, n, k, d))
        check!(T, "default+ws", same(NEW.gemm!(ta, tb, α, A, B, β, copy(C0), ws, d), ref),
               case, m, n, k)
        check!(T, "before", same(OLD.gemm!(ta, tb, α, A, B, β, copy(C0), dold), ref), case,
               m, n, k)
    end
    for m in (1, 5, 17, 40), n in (1, 2, 5, 6, 7, 13), k in (300, 513), ta in letters,
        tb in letters

        β = scalar(T, -0.5, 0.125)
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C0 = randn(rng, T, m, n)
        expected = OLD.gemm!(ta, tb, α, A, B, β, copy(C0), dold)
        case = string(ta, tb)
        check!(T, "blocks", same(NEW.gemm!(ta, tb, α, A, B, β, copy(C0), d), expected), case,
               m, n, k)
        ws = zeros(UInt8, NEW.gemm_workspace_size(T, m, n, k, d))
        check!(T, "blocks+ws", same(NEW.gemm!(ta, tb, α, A, B, β, copy(C0), ws, d), expected),
               case, m, n, k)
    end
end

function check_rank_k(T, herm::Bool)
    d = NEW.default_algorithm(NEW.syrk!, zeros(T, 0, 0), zeros(T, 0, 0))
    dold = OLD.default_algorithm(OLD.syrk!, zeros(T, 0, 0), zeros(T, 0, 0))
    algs = [("default", d), ("neon", NEW.gemm_profile(T, :neon).unpacked),
            ("avx512", NEW.gemm_profile(T, :avx512).unpacked),
            ("W4R2NR5KU2", NEW.Unpacked{4,2,5,2}())]
    WN = maximum(max(p[1], p[3]) for p in (tile_params(unpacked(a)) for (_, a) in algs))
    letters = herm ? ('N', 'C') : ('N', 'T')
    kern, kold = herm ? (NEW.herk!, OLD.herk!) : (NEW.syrk!, OLD.syrk!)
    name = herm ? "herk" : "syrk"
    rng = Xoshiro(20)
    α = herm ? 0.75 : scalar(T, 0.75, 0.25)
    for n in 0:(2WN + 1), k in (1, 3, 8), uplo in ('L', 'U'), trans in letters
        β = k == 3 ? (herm ? -0.5 : scalar(T, -0.5, 0.125)) : (herm ? 0.0 : zero(T))
        A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
        C0 = iszero(β) ? fill(T(NaN), n, n) : randn(rng, T, n, n)
        ref = kern(uplo, trans, α, A, β, copy(C0), NEW.Reference())
        case = string(uplo, trans)
        for (an, alg) in algs
            check!(T, string(name, ':', an), same(kern(uplo, trans, α, A, β, copy(C0), alg), ref),
                   case, n, n, k)
        end
        ws = zeros(UInt8, NEW.syrk_workspace_size(T, n, k, d))
        check!(T, string(name, ":default+ws"),
               same(kern(uplo, trans, α, A, β, copy(C0), ws, d), ref), case, n, n, k)
        check!(T, string(name, ":before"), same(kold(uplo, trans, α, A, β, copy(C0), dold), ref),
               case, n, n, k)
    end
    for n in (1, 2, 3, 5, 7, 9, 15, 17, 40), k in (300, 513), uplo in ('L', 'U'),
        trans in letters

        β = herm ? -0.5 : scalar(T, -0.5, 0.125)
        A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
        C0 = randn(rng, T, n, n)
        expected = kold(uplo, trans, α, A, β, copy(C0), dold)
        case = string(uplo, trans)
        check!(T, string(name, ":blocks"), same(kern(uplo, trans, α, A, β, copy(C0), d), expected),
               case, n, n, k)
        ws = zeros(UInt8, NEW.syrk_workspace_size(T, n, k, d))
        check!(T, string(name, ":blocks+ws"),
               same(kern(uplo, trans, α, A, β, copy(C0), ws, d), expected), case, n, n, k)
    end
end

function check_trsm(T)
    d = NEW.default_algorithm(NEW.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    dold = OLD.default_algorithm(OLD.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    algs = [("default", d), ("neon", NEW.gemm_profile(T, :neon).trsm),
            ("avx512", NEW.gemm_profile(T, :avx512).trsm),
            ("W4R2NR3", NEW.Unpacked{4,2,3,1}()), ("W2R1NR5KU2", NEW.Unpacked{2,1,5,2}())]
    letters = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
    rng = Xoshiro(30)
    α = scalar(T, 0.75, 0.25)
    for side in ('L', 'R'), uplo in ('L', 'U'), trans in letters, diag in ('N', 'U')
        # Side 'L': the order of A is m and the columns of B are the groups.
        sizes = side == 'L' ? ((m, n) for m in vcat(0:20, 33, 64) for n in vcat(0:20, 33)) :
                ((m, n) for m in (0, 1, 5, 13, 33) for n in vcat(0:20, 33))
        for (m, n) in sizes
            order = side == 'L' ? m : n
            A = tri(rng, T, order, uplo; poison=true, unit=diag == 'U')
            B0 = randn(rng, T, m, n)
            ref = NEW.trsm!(side, uplo, trans, diag, α, A, copy(B0), NEW.Reference())
            case = string(side, uplo, trans, diag)
            for (name, alg) in algs
                check!(T, name, same(NEW.trsm!(side, uplo, trans, diag, α, A, copy(B0), alg), ref),
                       case, m, n, order)
            end
            ws = zeros(UInt8, NEW.trsm_workspace_size(T, side, m, n, d))
            check!(T, "default+ws",
                   same(NEW.trsm!(side, uplo, trans, diag, α, A, copy(B0), ws, d), ref), case, m, n,
                   order)
            check!(T, "before",
                   same(OLD.trsm!(side, uplo, trans, diag, α, A, copy(B0), dold), ref), case, m, n,
                   order)
        end
    end
end

for T in TYPES
    t0 = time()
    if KERNEL == "gemm"
        check_gemm(T)
    elseif KERNEL == "syrk"
        check_rank_k(T, false)
        T <: Complex && check_rank_k(T, true)
    elseif KERNEL == "trsm"
        check_trsm(T)
    else
        error("unknown kernel $KERNEL")
    end
    @printf("%s %s done in %.0f s\n", KERNEL, T, time() - t0)
    flush(stdout)
end

open(joinpath(@__DIR__, "bits_$(KERNEL).csv"), "w") do io
    println(io, "kernel,T,alg,checks,failures")
    for ((T, alg), (c, f)) in sort!(collect(GROUPS); by=first)
        println(io, join((KERNEL, T, alg, c, f), ','))
    end
end
total = sum(first, values(GROUPS))
failed = sum(last, values(GROUPS))
println("$(KERNEL): $(total) checks, $(failed) failures")
