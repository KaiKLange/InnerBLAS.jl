# The search for the thresholds of `BySize` (`thresholds.jl`) on the records
# of `sweep.jl`, the set `sample` and the set `validate`.
#
# For a pool of shapes, the search takes every `PackThreshold(rows, cols, k,
# work)` with rows, columns and inner dimension from `STEPS` and work from
# `WORK`, and returns the simplest (the fewest nonzero fields, then the
# smallest largest ratio) among those within 0.001 of the best mean. It runs
# on `sample` and on `validate`, and scores the threshold of each on the set
# that it did not see, against the threshold of the package. A group changes
# its threshold when both gain at least 0.001 in the mean on the set that
# they did not see; it then takes the threshold of the search on both sets
# together. Prints, for each group: the mean and largest ratio of the
# threshold of the package and of the threshold of each search on the set
# that it did not see, the threshold of both, its mean and largest ratio
# over them, and the decision.
#
# Usage, from this directory:
#   julia --project=../../.. search.jl gemm_sample.tsv gemm_validate.tsv
# An optional third argument is a baseline table saved before tuning.
# A fourth argument, "finite", adds larger work cutoffs and prefers a finite
# threshold when its complexity and worst ratio tie those of "never".

using InnerBLAS
include("thresholds.jl")

const STEPS = [0, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256, 384, 512,
               typemax(Int)]
const FINITE = length(ARGS) == 4 && ARGS[4] == "finite"
const WORK = [0; [x^3 for x in (8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256,
                               (FINITE ? (384, 512, 768, 1024) : ())...)]]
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
    return last(near[argmin([(count(!=(0), t), w, FINITE && typemax(Int) in t)
                             for (w, t) in near])])
end

sample, validate = load(ARGS[1]), load(ARGS[2])
baseline = length(ARGS) >= 3 ? load_thresholds(ARGS[3]) : nothing
println("group\tbefore on validate\tsample on validate\tbefore on sample\t",
        "validate on sample\tthreshold\tbefore on both\tafter on both\tdecision")
for key in sort!(collect(keys(sample)))
    a, b = search(sample[key]), search(validate[key])
    old = baseline === nothing ? before(key...) : baseline[key]
    va, vo = score([a], validate[key]), score(old, validate[key])
    sb, so = score([b], sample[key]), score(old, sample[key])
    both = [sample[key]; validate[key]]
    t = search(both)
    change = va[1] <= vo[1] / 1.001 && sb[1] <= so[1] / 1.001
    println(join(key, ' '), '\t', fmt(vo), '\t', fmt(va), '\t', fmt(so), '\t', fmt(sb),
            '\t', show_threshold(t), '\t', fmt(score(old, both)), '\t',
            fmt(score([t], both)), '\t', change ? "change" : "keep")
end
