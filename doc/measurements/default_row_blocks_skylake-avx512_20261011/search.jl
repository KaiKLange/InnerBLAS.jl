# The search of `doc/measurements/bysize_thresholds_skylake-avx512_20261009`
# (`search.jl`, `thresholds.jl`) on the records of `retime.jl`, scored
# against the thresholds of the default Float64 at 1fba138, `a_rows =
# PackThreshold(12, 8, 0, 16^3)` and `rank_k_transposed = PackThreshold(32,
# 0, 4, 32^3)`, for both algorithms of the records (`default`, blocks of 32
# bytes, and `whole`, whole vectors). A group changes its threshold when the
# searches on `sample` and on `validate` both gain at least 0.001 in the mean
# on the set that they did not see; it then takes the threshold of the search
# on both sets together. Then, over both sets, the time of `BySize` with
# blocks of 32 bytes divided by that with whole vectors, geometric mean and
# range, with the thresholds at 1fba138 and with those of the search on both
# sets.
#
# Usage, from this directory:
#   julia search.jl a_rows_sample.tsv a_rows_validate.tsv
#   julia search.jl syrk_sample.tsv syrk_validate.tsv

const RECORD = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009")
include(joinpath(RECORD, "thresholds.jl"))
before(kernel, T, alg, name) = [name == "a_rows" ? (12, 8, 0, 16^3) : (32, 0, 4, 32^3)]
src = read(joinpath(RECORD, "search.jl"), String)
include_string(Main, src[findfirst("const STEPS", src).start:end])

gm(r) = round(exp(sum(log, r) / length(r)); digits=3)
sets = load.(ARGS)
println("group\tthresholds\tdefault / whole: mean (range)")
for key in sort!(collect(keys(sets[1])))
    key[3] == "default" || continue
    wkey = (key[1], key[2], "whole", key[4])
    b = reduce(vcat, [s[key] for s in sets])
    w = reduce(vcat, [s[wkey] for s in sets])
    for (name, tb, tw) in (("1fba138", before(key...)[1], before(key...)[1]),
                           ("searched", search(b), search(w)))
        r = [(packs(tb, d) ? pb : ub) / (packs(tw, d) ? pw : uw)
             for ((d, ub, pb), (_, uw, pw)) in zip(b, w)]
        println(join(key, ' '), '\t', name, ' ', show_threshold(tb), " / ",
                show_threshold(tw), '\t', gm(r), " (", round(minimum(r); digits=2), "–",
                round(maximum(r); digits=2), ")")
    end
end
