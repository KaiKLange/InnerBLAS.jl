# The search for the thresholds of `BySize` (`thresholds.jl`) on the records
# of `sweep.jl`, the set `sample` and the set `validate`, and of
# `doc/measurements/sizes_skylake-avx512_20261008`.
#
# For a pool of shapes, the search takes every `PackThreshold(rows, cols, k,
# work)` with rows, columns and inner dimension from `STEPS` and work from
# `WORK`, and returns the simplest (the fewest nonzero fields, then the
# smallest largest ratio) among those within 0.001 of the best mean. It runs
# on two folds, `sample` with the sizes and `validate` with the sizes, and
# scores the threshold of each fold on the set that the fold leaves out,
# against the threshold at 08d29ea. A group changes its threshold when it
# gains at least 0.001 in the mean on the set left out by each fold; it then
# takes the threshold of the search on all three records together. Prints,
# for each group: the mean and largest ratio of the threshold at 08d29ea and
# of the threshold of the fold on `validate` and on `sample`, the threshold
# of all three, its mean and largest ratio over them, and the decision.
#
# Usage: julia search.jl gemm_sample.tsv gemm_validate.tsv ../sizes_*/sweep_gemm.tsv

include("thresholds.jl")

const STEPS = [0, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256, 384, 512,
               typemax(Int)]
const WORK = [0; [x^3 for x in (8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256)]]
const CANDIDATES = [(r, c, k, w) for r in STEPS, c in STEPS, k in STEPS, w in WORK
                    if !(typemax(Int) in (c, k) && r != typemax(Int))]

function search(shapes)
    dims = first.(shapes)
    lu = [log(tu / min(tu, tp)) for (_, tu, tp) in shapes]
    lp = [log(tp / min(tu, tp)) for (_, tu, tp) in shapes]
    means = map(CANDIDATES) do t
        s = 0.0
        @inbounds for i in eachindex(dims)
            s += packs(t, dims[i]) ? lp[i] : lu[i]
        end
        s / length(dims)
    end
    best = minimum(means)
    near = [(score([t], shapes)[2], t) for (m, t) in zip(means, CANDIDATES)
            if m <= best + log(1.001)]
    return last(near[argmin([(count(!=(0), t), w) for (w, t) in near])])
end

sample, validate = load(ARGS[1]), load(ARGS[2])
sizes = length(ARGS) > 2 ? load(ARGS[3]) : Dict{NTuple{4,String},Shapes}()
println("group\tbefore on validate\tfold on validate\tbefore on sample\tfold on sample\t",
        "threshold\tbefore on all\tafter on all\tdecision")
for key in sort!(collect(keys(sample)))
    z = get(sizes, key, Shapes())
    a, b = search([sample[key]; z]), search([validate[key]; z])
    old = before(key...)
    va, vo = score([a], validate[key]), score(old, validate[key])
    sb, so = score([b], sample[key]), score(old, sample[key])
    all = [sample[key]; validate[key]; z]
    t = search(all)
    change = va[1] <= vo[1] / 1.001 && sb[1] <= so[1] / 1.001
    println(join(key, ' '), '\t', fmt(vo), '\t', fmt(va), '\t', fmt(so), '\t', fmt(sb),
            '\t', show_threshold(t), '\t', fmt(score(old, all)), '\t',
            fmt(score([t], all)), '\t', change ? "change" : "keep")
end
