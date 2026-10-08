# Compares the records of `sweep.jl` before and after the commit that adds
# this directory, each the least of two runs per size. For each type, β and
# range of rows, prints the geometric mean, least and largest ratio of the
# time after to the time before; the geometric mean over the numbers of rows
# that are whole vectors of 64 bytes, which take the same code; and the
# largest ratio of the time of a size to the least time of the next 32 sizes
# of the range, before and after, which exceeds 1 when a problem with more
# rows ran faster. The last column is the largest ratio between the two runs
# before, for the noise of single sizes.
#
# Usage: julia compare.jl

load(f) = Dict((T, b, parse(Int, m), parse(Int, n)) => parse(Float64, t)
               for (T, b, m, n, t) in
                   (split(l, '\t') for l in Iterators.drop(eachline(f), 1)))
dir(f) = joinpath(@__DIR__, f)
before = mergewith(min, load(dir("before_1.tsv")), load(dir("before_2.tsv")))
after = mergewith(min, load(dir("after_1.tsv")), load(dir("after_2.tsv")))
noise = mergewith((a, b) -> max(a, b) / min(a, b), load(dir("before_1.tsv")),
                  load(dir("before_2.tsv")))
const ELEMENTS = Dict("Float64" => 8, "Float32" => 16, "ComplexF64" => 4, "ComplexF32" => 8)
geomean(v) = exp(sum(log, v) / length(v))
function inversion(t, ks)
    return maximum(i -> t[ks[i]] / minimum(t[ks[j]] for j in (i + 1):min(i + 32, length(ks))),
                   1:(length(ks) - 1))
end
r2(x) = round(x; digits = 2)
r3(x) = round(x; digits = 3)
println("T\tβ\tn\trows\tafter/before\tleast\tlargest (rows)\twhole vectors\t",
        "inversion before\tinversion after\tnoise before")
for T in ("Float64", "Float32", "ComplexF64", "ComplexF32"), b in ("0", "0.5"),
    (n, r) in ((96, 1:160), (16, 1:160), (256, 480:560))

    ks = [(T, b, m, n) for m in r]
    q = [after[k] / before[k] for k in ks]
    whole = [after[k] / before[k] for k in ks if k[3] % ELEMENTS[T] == 0]
    i = argmax(q)
    println(T, '\t', b, '\t', n, '\t', r, '\t', r3(geomean(q)), '\t', r2(minimum(q)), '\t',
            r2(q[i]), " (", ks[i][3], ")\t", r3(geomean(whole)), '\t',
            r2(inversion(before, ks)), '\t', r2(inversion(after, ks)), '\t',
            r2(maximum(noise[k] for k in ks)))
end
