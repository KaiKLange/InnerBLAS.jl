# Prints the ger! cases of the level 2 records of one comparison as a Markdown
# table: per caller count and shape, the median time per call of InnerBLAS
# (geometric mean of the two passes) and its ratio to OpenBLAS and to MKL.
# Below 1, InnerBLAS is faster.
#
# Usage: julia --project=bench harness_ger.jl <record.toml>...

using TOML

times = Dict{Tuple{String,Int,Int,Int},Vector{Float64}}()
for path in ARGS
    r = TOML.parsefile(path)
    for row in r["rows"]
        row["kernel"] == "ger!" || continue
        key = (r["backend"], r["callers"], row["m"], row["n"])
        push!(get!(times, key, Float64[]), row["seconds_median"])
    end
end
gm(v) = exp(sum(log, v) / length(v))
shapes = sort(unique((k[2], k[3], k[4]) for k in keys(times)))
format(t) = t < 1e-6 ? "$(round(t * 1e9; sigdigits=3)) ns" :
            t < 1e-3 ? "$(round(t * 1e6; sigdigits=3)) µs" : "$(round(t * 1e3; sigdigits=3)) ms"
println("| callers | m × n | InnerBLAS | / OpenBLAS | / MKL |")
println("|---|---|---|---|---|")
for (c, m, n) in shapes
    ib = gm(times[("innerblas", c, m, n)])
    ob = gm(times[("openblas", c, m, n)])
    mk = gm(times[("mkl", c, m, n)])
    println("| $c | $m × $n | $(format(ib)) | $(round(ib / ob; digits=2)) | ",
            "$(round(ib / mk; digits=2)) |")
end
