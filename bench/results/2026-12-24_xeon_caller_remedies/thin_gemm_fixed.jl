# One caller on operands at fixed addresses, for comparisons between builds
# of two source trees: the operands of every case are laid out in one slab
# of `bench/placement.jl`, so that each process of each build times the
# same addresses. Run with address-space randomization off, on one CPU:
#
#     setarch x86_64 -R taskset -c 7 julia -t1 --project=TREE/bench \
#         thin_gemm_fixed.jl TREE OUT.csv LABEL PROCESS GROUPS [PAD]
#
# TREE is the source tree whose bench image the process loads, LABEL names
# the build in the output, PROCESS seeds the order of the cases, and PAD is
# an unused argument that equalizes the command lines of trees with paths
# of different lengths. GROUPS is `all`, or `gemm` for the `gemm!` cases
# alone; the operands of all cases are allocated in either case. The
# groups of cases: `guard` (`gemm!` on squares of 64, 100, 128 and 512 with
# three pairs of flags, the rank-k family at orders 128 and 512, `potrf!`
# of order 1024), `eight` (outputs of 8 columns by rows and inner steps)
# and `small` (squares of orders 2 to 16 and shapes next to the rule of the
# pass of 8 columns). The variants: `profile` (the `BySize` of
# `gemm_profile(T, :avx512)` with a workspace), `fast-profile` (`Fast`
# with that profile, with a workspace) and `fast` (`Fast()` with a
# workspace; groups `eight` and `small`). One line per case: the least and
# the median time of a call in nanoseconds (`measure` of
# `bench/placement.jl`, 4 ms per case, twice, in a seeded order and its
# reverse) and a digest of the output.
using InnerBLAS, StableRNGs, Random, LinearAlgebra
const IB = InnerBLAS
include(joinpath(ARGS[1], "bench", "placement.jl"))

digest(y) = string(foldl((h, x) -> (h ⊻ x) * 0x00000100000001b3, reinterpret(UInt8, vec(y));
                         init=0xcbf29ce484222325); base=16)

function fixed_main(args)
    tree, out, label, process = args[1], args[2], args[3], args[4]
    # GROUPS `all`, or `gemm`: without the rank-k family and potrf!, whose
    # first calls compile for minutes. The operands are allocated in either
    # case, so that the addresses are the same.
    light = startswith(get(args, 5, "all"), "gemm")
    seconds = 0.004
    rng = StableRNG(7)
    slab = Slab(768 << 20)
    ws = vec(matrix!(slab, UInt8, 96 << 20, 1))
    cases = Any[]   # (group, kernel, type, shape, variant, f, args, restore, output)
    add(group, kernel, T, shape, variant, f, a, output, restore=NoRestore()) =
        (light && kernel != "gemm!") || (kernel != "gemm!" && variant == "profile") ||
        push!(cases, (group, kernel, string(T), shape, variant, f, a, restore, output))
    matrix(T, m, n, scale) = (M = matrix!(slab, T, m, n); for i in eachindex(M); M[i] = T <: Complex ?
        T(randn(rng, real(T)), randn(rng, real(T))) / scale : T(randn(rng, T)) / scale; end; M)
    for T in (Float64, Float32, ComplexF32, ComplexF64)
        R = real(T)
        a, b = R(0.5), R(0.25)
        p = IB.gemm_profile(T, :avx512)
        algs = (("profile", p.bysize), ("fast-profile", IB.Fast(p)))
        herm = T <: Complex
        rk, r2k = herm ? (IB.herk!, IB.her2k!) : (IB.syrk!, IB.syr2k!)
        tr = herm ? 'C' : 'T'
        squares = T <: Real ? (64, 100, 128, 512) : (64, 128, 512)
        for s in squares
            A, B, C = matrix(T, s, s, s), matrix(T, s, s, s), matrix(T, s, s, s)
            for (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T')), (v, alg) in algs
                add("guard", "gemm!", T, "$(s)x$(s)x$(s) $ta$tb", v, IB.gemm!,
                    (ta, tb, a, A, B, b, C, ws, alg), C)
            end
            s in (128, 512) || continue
            for (v, alg) in algs
                add("guard", string(rk), T, "$(s)x$(s) LN", v, rk, ('L', 'N', a, A, b, C, ws, alg), C)
                add("guard", string(rk), T, "$(s)x$(s) U$tr", v, rk, ('U', tr, a, A, b, C, ws, alg), C)
                add("guard", string(r2k), T, "$(s)x$(s) LN", v, r2k,
                    ('L', 'N', a, A, B, b, C, ws, alg), C)
                add("guard", "gemmt!", T, "$(s)x$(s) LNN", v, IB.gemmt!,
                    ('L', 'N', 'N', a, A, B, b, C, ws, alg), C)
            end
        end
        n = 1024
        X = matrix(T, n, n, n)
        S0 = matrix!(slab, T, n, n)
        mul!(S0, X, X')
        for i in 1:n
            S0[i, i] += 2
        end
        S = copyto!(matrix!(slab, T, n, n), S0)
        add("guard", "potrf!", T, "1024 L", "fast-profile", IB.potrf!, ('L', S, ws, IB.Fast(p)), S,
            Restore(S, S0))
        T <: Real || continue
        algs3 = (algs..., ("fast", IB.Fast()))
        rows = T === Float64 ? (4, 8, 12, 16, 24, 32) : (8, 16, 24, 32, 48, 64)
        for m in rows, k in (8, 64, 256, 1000, 4096)
            A, B, C = matrix(T, m, k, k), matrix(T, k, 8, 1), matrix(T, m, 8, 1)
            for (v, alg) in algs3
                add("eight", "gemm!", T, "$(m)x8x$(k) NN", v, IB.gemm!, ('N', 'N', a, A, B, b, C, ws, alg), C)
            end
        end
        shapes = [(s, s, s) for s in 2:16]
        append!(shapes, [(8, 7, 64), (8, 9, 64), (8, 6, 64), (8, 12, 64), (8, 14, 64), (8, 16, 64),
                         (9, 8, 64), (17, 8, 64), (8, 8, 2), (1, 8, 1)])
        for (m, n2, k) in shapes
            A, B, C = matrix(T, m, k, k), matrix(T, k, n2, 1), matrix(T, m, n2, 1)
            for (v, alg) in algs3
                add("small", "gemm!", T, "$(m)x$(n2)x$(k) NN", v, IB.gemm!,
                    ('N', 'N', a, A, B, b, C, ws, alg), C)
            end
        end
    end
    # Compilation and the digest of one call on a copy of the output.
    digests = String[]
    for (_, _, _, _, _, f, a, restore, output) in cases
        keep = copy(output)
        restore()
        f(a...)
        push!(digests, digest(output))
        copyto!(output, keep)
    end
    println("# compiled ", length(cases), " cases"); flush(stdout)
    order = shuffle(StableRNG(parse(Int, process)), collect(eachindex(cases)))
    results = [(Inf, Inf) for _ in cases]
    GC.@preserve slab for pass in (order, reverse(order)), i in pass
        _, _, _, _, _, f, a, restore, output = cases[i]
        keep = copy(output)
        lo, mid = measure(f, a, restore, seconds)
        copyto!(output, keep)
        results[i] = (min(results[i][1], lo), min(results[i][2], mid))
    end
    open(out, "w") do io
        println(io, "# tree=", tree, " image=", Base.pkgorigins[Base.PkgId(IB)].cachepath)
        println(io, "# slab=", UInt(slab.next), " ws=", UInt(pointer(ws)))
        println(io, "label,process,group,kernel,type,case,variant,ns_min,ns_median,digest")
        for ((group, kernel, T, shape, variant), (lo, mid), d) in zip(cases, results, digests)
            println(io, join((label, process, group, kernel, T, shape, variant, round(lo; digits=2),
                              round(mid; digits=2), d), ','))
        end
    end
    return nothing
end
fixed_main(ARGS)
