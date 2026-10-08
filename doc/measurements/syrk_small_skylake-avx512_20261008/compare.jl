# Compares the records of `sweep.jl` before and after the commit that adds
# this directory, each the least of two runs per shape. For each kernel, type,
# algorithm, triangle and flag and inner dimension, prints the time after
# divided by the time before for each order n from 1 to 20, and the largest
# ratio of the time of an order to the least time of the larger orders up to
# 20, before and after; then, over all of them, the least and largest ratio
# after / before for the orders that take the tiles of the small triangle
# and for the others.
#
# Usage, from this directory: julia --project=../../.. compare.jl

using InnerBLAS
const IB = InnerBLAS
load(f) = Dict((K, T, a, c, parse(Int, k), parse(Int, n)) => parse(Float64, t)
               for (K, T, a, c, n, k, t) in
                   (split(l, '\t') for l in Iterators.drop(eachline(joinpath(@__DIR__, f)), 1)))
before = mergewith(min, load("before_1.tsv"), load("before_2.tsv"))
after = mergewith(min, load("after_1.tsv"), load("after_2.tsv"))
# max(W, NR) of the unpacked tile: the orders below it take the path of the
# small triangle.
const TYPES = Dict("Float64" => Float64, "Float32" => Float32, "ComplexF64" => ComplexF64,
                   "ComplexF32" => ComplexF32)
function small(T, alg)
    E = TYPES[T]
    u = alg == "default" ?
        IB.default_algorithm(IB.gemm!, zeros(E, 0, 0), zeros(E, 0, 0), zeros(E, 0, 0)).unpacked :
        IB.gemm_profile(E, :avx512).unpacked
    W, R, NR = typeof(u).parameters
    return max(W, NR)
end
r2(x) = round(x; digits = 2)
inversion(t, key) = maximum(n -> t[(key..., n)] / minimum(t[(key..., j)] for j in (n + 1):20),
                            1:19)
smalls, large = Float64[], Float64[]
for key in sort!(unique(k[1:5] for k in keys(before)))
    q = [after[(key..., n)] / before[(key..., n)] for n in 1:20]
    println(rpad(join(key, ' '), 30), join(r2.(q), ' '), "   inversion ",
            r2(inversion(before, key)), " -> ", r2(inversion(after, key)))
    for n in 1:20
        push!(n < small(key[2], key[3]) ? smalls : large, q[n])
    end
end
println("small triangles: after / before from ", r2(minimum(smalls)), " to ",
        r2(maximum(smalls)), ", geometric mean ", r2(exp(sum(log, smalls) / length(smalls))))
println("others: from ", r2(minimum(large)), " to ", r2(maximum(large)))
