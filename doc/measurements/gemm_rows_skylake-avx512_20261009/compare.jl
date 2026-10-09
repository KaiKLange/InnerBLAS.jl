# Compares the records of `sweep.jl` before and after the commit that adds
# this directory, each the least of two runs per shape. For each type,
# algorithm, variant and pair of flags, prints the geometric mean, least and
# largest ratio of the time after to the time before over the rows 1 to 100,
# and the largest ratio of the time of a number of rows to the least time of
# the next 32, before and after.
#
# Usage: julia compare.jl

load(f) = Dict((T, a, v, c, parse(Int, m)) => parse(Float64, t)
               for (T, a, v, c, m, t) in
                   (split(l, '\t') for l in Iterators.drop(eachline(joinpath(@__DIR__, f)), 1)))
before = mergewith(min, load("before_1.tsv"), load("before_2.tsv"))
after = mergewith(min, load("after_1.tsv"), load("after_2.tsv"))
r2(x) = round(x; digits = 2)
r3(x) = round(x; digits = 3)
inversion(t, key) = maximum(m -> t[(key..., m)] /
                                 minimum(t[(key..., j)] for j in (m + 1):min(m + 32, 100)),
                            1:99)
println("group\tafter/before\tleast\tlargest\tinversion before\tinversion after")
for key in sort!(unique(k[1:4] for k in keys(before)))
    q = [after[(key..., m)] / before[(key..., m)] for m in 1:100]
    println(join(key, ' '), '\t', r3(exp(sum(log, q) / 100)), '\t', r2(minimum(q)), '\t',
            r2(maximum(q)), '\t', r2(inversion(before, key)), '\t', r2(inversion(after, key)))
end
