# Times the shapes of the form `op(A)*op(B)` (both operands transposed, or
# conjugated and transposed for a complex type) of a set of
# `doc/measurements/bysize_thresholds_skylake-avx512_20261009` as its
# `sweep.jl` does: the default `BySize` and that of the profile of AVX-512,
# without a workspace (the unpacked fallback) and the packed algorithm with
# one, `α = 1` and `β = 0` of the element type, and also the unpacked
# fallback with real scalars, `α = real(T)(1)` and `β = real(T)(0)`, which
# for a complex type take the transposed store. Writes the lines of the set
# with the times of this commit, and the time with real scalars last.
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm_sample.tsv > both_sample.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS

const SET = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009", ARGS[1])
t_pure(f) = (f(); (@b f() seconds = 0.02).time)
alg_of(T, name) = name == "default" ?
                  IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0)) :
                  IB.gemm_profile(T, :avx512).bysize

function main()
    rng = Xoshiro(33)
    println("kernel\tT\talg\tcase\td1\td2\td3\tunpacked\tpacked\tunpacked_real")
    for line in Iterators.drop(eachline(SET), 1)
        f = split(line, '\t')
        f[4] in ("TT", "CC") || continue
        T = getfield(Base, Symbol(f[2]))
        alg = alg_of(T, f[3])
        m, n, k = parse.(Int, f[5:7])
        A, B, C = randn(rng, T, k, m), randn(rng, T, n, k), zeros(T, m, n)
        t = T <: Complex ? 'C' : 'T'
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
        tu = t_pure(() -> IB.gemm!(t, t, one(T), A, B, zero(T), C, alg))
        tp = t_pure(() -> IB.gemm!(t, t, one(T), A, B, zero(T), C, ws, alg.packed))
        tr = t_pure(() -> IB.gemm!(t, t, one(real(T)), A, B, zero(real(T)), C, alg))
        println(join((f[1:7]..., round(tu; sigdigits=4), round(tp; sigdigits=4),
                      round(tr; sigdigits=4)), '\t'))
        flush(stdout)
    end
end

main()
