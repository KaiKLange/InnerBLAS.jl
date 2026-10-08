# Scores the choices of the right side's `BySize` of `trsm!` on the records of
# `sweep.jl`: those of 08d29ea (`BEFORE` of `search.jl`) and those of the
# package (`trsm_packs` of the default algorithm and of the profile of
# AVX-512, `gemm_profile(T, :avx512)`, whose tiles `tuned_profile` took on the
# machine of the record, whatever the host that runs this script). For
# each group of type, algorithm and flag of `op(A)`, prints the geometric mean
# and the largest ratio of the time of the choice to the lesser time of the
# two algorithms, over all shapes and over those with columns that do not all
# start at a multiple of 64 bytes.
#
# Usage, from this directory: julia --project=../../.. score.jl sample.tsv validate.tsv

using InnerBLAS
const IB = InnerBLAS
include("search.jl")

const TYPES = Dict("Float32" => Float32, "Float64" => Float64,
                   "ComplexF32" => ComplexF32, "ComplexF64" => ComplexF64)
algorithm(T, alg) =
    alg == "default" ? IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)).right :
    IB.gemm_profile(T, :avx512).trsm.right

shapes = reduce((a, b) -> mergewith(vcat, a, b), load.(ARGS))
println("group\tbefore\tafter\tbefore, unaligned\tafter, unaligned")
for key in sort!(collect(keys(shapes)))
    T, alg, flag = key
    a = algorithm(TYPES[T], alg)
    now((m, k, bytes, aligned)) = IB.trsm_packs(a, false, flag == "transposed", m, k, bytes,
                                                aligned)
    b = BEFORE[(T, alg)]
    all = shapes[key]
    unaligned = filter(s -> !s[4], all)
    println(join(key, ' '), '\t', fmt(score_before(b, all)), '\t', fmt(score(now, all)),
            '\t', fmt(score_before(b, unaligned)), '\t', fmt(score(now, unaligned)))
end
