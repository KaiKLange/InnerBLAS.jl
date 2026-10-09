# The time of `BySize`, after this record divided by before, over the shapes
# of `sample` and `validate` of each kernel: the geometric mean and the range,
# with the thresholds at 4382a43 (`current.jl`) on both sides, with the
# thresholds of this record after (`changed`), and of the unpacked fallback
# alone.
#
# Usage: julia effect.jl
include(joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009",
                 "thresholds.jl"))
include("current.jl")
gm(r) = round(exp(sum(log, r) / length(r)); digits=3)
for kernel in ("a_rows", "syrk"), set in ("sample", "validate")
    b, a = load("before_$(kernel)_$set.tsv"), load("$(kernel)_$set.tsv")
    for key in sort!(collect(keys(b)))
        t = current(key...)[1]
        r = [(packs(t, d) ? ta : tua) / (packs(t, d) ? tb : tub)
             for ((d, tub, tb), (_, tua, ta)) in zip(b[key], a[key])]
        tn = changed(key...)[1]
        n = [(packs(tn, d) ? ta : tua) / (packs(t, d) ? tb : tub)
             for ((d, tub, tb), (_, tua, ta)) in zip(b[key], a[key])]
        u = [tua / tub for ((_, tub, _), (_, tua, _)) in zip(b[key], a[key])]
        println(set, '\t', join(key, ' '), "\tBySize ", gm(r), " (", round(minimum(r); digits=2),
                "–", round(maximum(r); digits=2), ")\tchanged ", gm(n), " (",
                round(minimum(n); digits=2), "–", round(maximum(n); digits=2), ")\tunpacked ", gm(u), " (",
                round(minimum(u); digits=2), "–", round(maximum(u); digits=2), ")")
    end
end
