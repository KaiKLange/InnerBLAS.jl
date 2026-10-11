# The small triangles of herk! and syrk! whose ratio in syrk.csv departs from
# 1 although they run the same column path as before (n = 1, 2), and their
# neighbours, timed three ways in one process: the previous source and the
# current source, both included as modules and compiled at run time, and the
# package that `using InnerBLAS` loads, from its image.
#
# Usage: julia --project=bench -t 1 focus.jl <eff4a3d snapshot> <fbe67a8 snapshot> [label]
#
# The loaded package is timed as `label`, by default "after_image", the
# current package, with output to focus.csv; with another label the output is
# focus_<label>.csv. For the image of eff4a3d, put an environment of that
# source first on the load path and pass "before_image" (REPORT.md,
# Reproduce). Each case is timed in 6 rounds, the three versions in rotating
# order, each timing the least of the samples of Chairmarks (12 ms) of
# batches of calls (`tbatch` of common.jl). The kernel reaches the timed
# closure as an argument of `rank_k_call`, so that the closure calls it
# directly: looked up in its module at each call, as in the first version of
# this script (focus_v1.csv), it added about 60 ns of dynamic dispatch to
# every call.
include(joinpath(@__DIR__, "common.jl"))
module After
include(joinpath(Main.ARGS[2], "src", "InnerBLAS.jl"))
end
const JIT = After.InnerBLAS

gemm_unpacked(M, T) = M.default_algorithm(M.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                          zeros(T, 0, 0)).unpacked
herk_call(kernel, uplo, trans, A, alg) = C -> kernel(uplo, trans, 1.0, A, 0.0, C, alg)
syrk_call(kernel, uplo, trans, A, alg) =
    C -> kernel(uplo, trans, one(eltype(A)), A, zero(eltype(A)), C, alg)
rank_k_call(M, T, uplo, trans, A) =
    T <: Complex ? herk_call(M.herk!, uplo, trans, A, gemm_unpacked(M, T)) :
    syrk_call(M.syrk!, uplo, trans, A, gemm_unpacked(M, T))

const LABEL = length(ARGS) >= 3 ? ARGS[3] : "after_image"
println("timing ", pathof(NEW), " as ", LABEL)
out = open(joinpath(@__DIR__, LABEL == "after_image" ? "focus.csv" : "focus_$(LABEL).csv"), "w")
println(out, "T,case,n,k,round,version,seconds")
rng = Xoshiro(5)
for (T, trans) in ((ComplexF64, 'C'), (ComplexF64, 'N'), (ComplexF32, 'C'), (Float64, 'T')),
    uplo in ('L', 'U'), k in (16, 96), n in 1:6

    A = trans == 'N' ? randn(rng, T, n, k) : randn(rng, T, k, n)
    versions = [(name, rank_k_call(M, T, uplo, trans, A))
                for (name, M) in (("before_jit", OLD), ("after_jit", JIT), (LABEL, NEW))]
    C0 = zeros(T, n, n)
    results = [f(copy(C0)) for (_, f) in versions]
    all(r -> same(r, results[1]), results) || println("bits differ: ", (T, trans, uplo, k, n))
    nb = batch_for(first(tbatch(versions[1][2], C0, 1; seconds=0.003)))
    for r in 1:6
        for (name, f) in circshift(versions, r)
            t, _ = tbatch(f, C0, nb)
            println(out, join((T, string(uplo, trans), n, k, r, name, t), ','))
        end
    end
    flush(out)
end
close(out)
println("focus done")
