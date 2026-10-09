# Times the shapes of the groups that read the rows of `A` one element at a
# time, of a set of `doc/measurements/bysize_thresholds_skylake-avx512_20261009`,
# as its `sweep.jl` does: `gemm!` with `op(A)` transposed and `op(B) = B`
# (`a_rows`), and `syrk!` (real) or `herk!` (complex) with `op(A)` transposed;
# for the default `BySize` and that of the profile of AVX-512, without a
# workspace (the unpacked fallback) and the packed algorithm with one,
# `α = 1` and `β = 0` of the element type (`gemm!`) or real (`syrk!`,
# `herk!`). Writes the lines of the set with the times of this commit.
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm_sample.tsv > a_rows_sample.tsv
#   taskset -c 2 julia --project=bench <this file> syrk_sample.tsv > syrk_sample.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS

const SET = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009", ARGS[1])
t_pure(f) = (f(); (@b f() seconds=0.02).time)
alg_of(T, name) = name == "default" ?
                  IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0)) :
                  IB.gemm_profile(T, :avx512).bysize

function main()
    rng = Xoshiro(34)
    println("kernel\tT\talg\tcase\td1\td2\td3\tunpacked\tpacked")
    for line in Iterators.drop(eachline(SET), 1)
        f = split(line, '\t')
        T = getfield(Base, Symbol(f[2]))
        alg = alg_of(T, f[3])
        if f[1] == "gemm"
            f[4] in ("TN", "CN") || continue
            m, n, k = parse.(Int, f[5:7])
            A, B, C = randn(rng, T, k, m), randn(rng, T, k, n), zeros(T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
            ta = f[4][1]
            tu = t_pure(() -> IB.gemm!(ta, 'N', one(T), A, B, zero(T), C, alg))
            tp = t_pure(() -> IB.gemm!(ta, 'N', one(T), A, B, zero(T), C, ws, alg.packed))
        else
            f[4][2] == 'N' && continue
            n, k = parse.(Int, f[5:6])
            A, C = randn(rng, T, k, n), zeros(T, n, n)
            rk! = T <: Complex ? IB.herk! : IB.syrk!
            tr = T <: Complex ? 'C' : 'T'
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg.packed))
            tu = t_pure(() -> rk!('L', tr, one(real(T)), A, zero(real(T)), C, alg))
            tp = t_pure(() -> rk!('L', tr, one(real(T)), A, zero(real(T)), C, ws, alg.packed))
        end
        println(join((f[1:7]..., round(tu; sigdigits=4), round(tp; sigdigits=4)), '\t'))
        flush(stdout)
    end
end

main()
