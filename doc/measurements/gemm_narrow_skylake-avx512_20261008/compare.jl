# Compares the records of `sweep.jl` before and after the commit that adds
# this directory, each the least of two runs per shape. Prints, for each type,
# algorithm, pair of flags and size, the time after divided by the time before
# for 1 to 7 columns, and the time of 1 to 5 columns divided by that of 6,
# before and after. With both operands transposed the driver computes
# `transpose(C)`, whose columns are the rows of `C`, so the number of columns
# of `C` does not choose its tiles; the last lines summarize the other
# flags: the least and largest ratio after / before for each number of
# columns.
#
# Usage: julia compare.jl

load(f) = Dict((T, a, c, parse(Int, m), parse(Int, n)) => parse(Float64, t)
               for (T, a, c, m, n, k, t) in
                   (split(l, '\t') for l in Iterators.drop(eachline(joinpath(@__DIR__, f)), 1)))
before = mergewith(min, load("before_1.tsv"), load("before_2.tsv"))
after = mergewith(min, load("after_1.tsv"), load("after_2.tsv"))
r2(x) = round(x; digits = 2)
ratios = Dict(n => Float64[] for n in 1:7)
for key in sort!(unique(k[1:4] for k in keys(before)))
    T, a, c, m = key
    q = [after[(key..., n)] / before[(key..., n)] for n in 1:7]
    six(t) = [r2(t[(key..., n)] / t[(key..., 6)]) for n in 1:5]
    println(rpad("$T $a $c m = k = $m", 34), "after / before: ", join(r2.(q), ' '),
            "   t(n) / t(6) before: ", join(six(before), ' '), "  after: ",
            join(six(after), ' '))
    c in ("TT", "CC") || foreach(n -> push!(ratios[n], q[n]), 1:7)
end
for n in 1:7
    println(n, " columns: after / before from ", r2(minimum(ratios[n])), " to ",
            r2(maximum(ratios[n])))
end
