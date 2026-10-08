# Compares the records of `sweep.jl` before and after the commit that adds
# this directory, each the least of two runs per shape. Prints, for each type,
# algorithm, case and order, the time after divided by the time before for 1
# to 20 columns; then, over all of them, the least, largest and geometric
# mean ratio for the column counts whose groups changed (a count that groups
# of NR, NR ÷ 2, ..., 1 columns did not take in groups of NR and at most one
# smaller group) and for the others.
#
# Usage, from this directory: julia --project=../../.. compare.jl

using InnerBLAS
const IB = InnerBLAS
load(f) = Dict((T, a, c, parse(Int, k), parse(Int, n)) => parse(Float64, t)
               for (T, a, c, k, n, t) in
                   (split(l, '\t') for l in Iterators.drop(eachline(joinpath(@__DIR__, f)), 1)))
before = mergewith(min, load("before_1.tsv"), load("before_2.tsv"))
after = mergewith(min, load("after_1.tsv"), load("after_2.tsv"))
const TYPES = Dict("Float64" => Float64, "Float32" => Float32, "ComplexF64" => ComplexF64,
                   "ComplexF32" => ComplexF32)
function tile_columns(T, alg)
    E = TYPES[T]
    u = alg == "default" ? IB.default_algorithm(IB.trsm!, zeros(E, 0, 0),
                                                zeros(E, 0, 0)).left.unpacked :
        IB.gemm_profile(E, :avx512).trsm.left.unpacked
    return typeof(u).parameters[3]
end
# Whether groups of NR, NR ÷ 2, ..., 1 columns took the columns left after
# the groups of NR in more than one group.
function split_before(NR, n)
    left, groups, w = n % NR, 0, NR ÷ 2
    while left > 0 && w >= 1
        groups += left ÷ w
        left %= w
        w ÷= 2
    end
    return groups > 1
end
r2(x) = round(x; digits = 2)
changed, same = Float64[], Float64[]
for key in sort!(unique(k[1:4] for k in keys(before)))
    q = [after[(key..., n)] / before[(key..., n)] for n in 1:20]
    println(rpad(join(key, ' '), 28), join(r2.(q), ' '))
    NR = tile_columns(key[1], key[2])
    foreach(n -> push!(split_before(NR, n) ? changed : same, q[n]), 1:20)
end
g(v) = r2(exp(sum(log, v) / length(v)))
println("split before: ", r2(minimum(changed)), " to ", r2(maximum(changed)), ", mean ",
        g(changed))
println("others: ", r2(minimum(same)), " to ", r2(maximum(same)), ", mean ", g(same))
