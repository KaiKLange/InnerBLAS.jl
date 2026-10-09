# The time of `BySize` with the thresholds of `GEMM_THRESHOLDS` for the form
# `both` at b2c9ab4 (`search.jl`), after this record divided by before, over
# the shapes of `sample` and `validate`: the geometric mean and the range. The
# unpacked time is that of the scalars of the element type.
#
# Usage: julia effect.jl
include(joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009",
                 "thresholds.jl"))
include("both.jl")
for set in ("sample", "validate")
    b, a = load("before_$set.tsv"), load("both_$set.tsv")
    for key in sort!(collect(keys(b)))
        t = BOTH[(key[2], key[3])]
        r = [(packs(t, d) ? ta : tua) / (packs(t, d) ? tb : tub)
             for ((d, tub, tb), (_, tua, ta)) in zip(b[key], a[key])]
        println(set, '\t', join(key, ' '), '\t', round(exp(sum(log, r) / length(r)); digits=3),
                '\t', round(minimum(r); digits=2), '\t', round(maximum(r); digits=2))
    end
end
