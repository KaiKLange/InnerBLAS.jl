# Scores the thresholds of `BySize` at 2ddf90d (`BEFORE` of `thresholds.jl`)
# and the choices of the package (`packs` and `rank_k_packs` of the default
# algorithm and of `gemm_profile(T, :avx512)`) on the records of `sweep.jl`:
# for each group, the geometric mean and the largest ratio over the shapes of
# both files of the time of the chosen algorithm divided by the lesser time
# of the two.
#
# Usage, from this directory:
#   julia --project=../../.. score.jl gemm_sample.tsv gemm_validate.tsv
# and the same for syrk.

using InnerBLAS
const IB = InnerBLAS
include("thresholds.jl")

const TYPES = Dict("Float32" => Float32, "Float64" => Float64,
                   "ComplexF32" => ComplexF32, "ComplexF64" => ComplexF64)
algorithm(T, alg) =
    alg == "default" ?
    IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0)) :
    IB.gemm_profile(T, :avx512).bysize
# Whether the package packs the shape `dims` of the group, in the
# dimensions of `group`.
function packs_now(kernel, T, alg, name, (d1, d2, d3))
    a = algorithm(TYPES[T], alg)
    kernel == "gemm" || return IB.rank_k_packs(a, name == "plain" ? IB.NoTrans() :
                                                    IB.Trans(), d1, d3)
    name == "a_columns" && return IB.packs(a, IB.NoTrans(), IB.NoTrans(), d1, d2, d3)
    name == "a_rows" && return IB.packs(a, IB.Trans(), IB.NoTrans(), d1, d2, d3)
    return IB.packs(a, IB.Trans(), IB.Trans(), d2, d1, d3)
end

sets = load.(ARGS)
println("group\tbefore\tafter")
for key in sort!(collect(keys(sets[1])))
    shapes = reduce(vcat, [get(s, key, Shapes()) for s in sets])
    s, worst = 0.0, 1.0
    for (dims, tu, tp) in shapes
        x = packs_now(key..., dims) ? tp / min(tu, tp) : tu / min(tu, tp)
        s += log(x)
        worst = max(worst, x)
    end
    println(join(key, ' '), '\t', fmt(score(before(key...), shapes)), '\t',
            fmt((exp(s / length(shapes)), worst)))
end
