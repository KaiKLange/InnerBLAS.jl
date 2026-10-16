# The values of asum, iamax and nrm2 on seeded inputs, as bit strings, for the
# comparison of two trees: run `julia --project=. reduction_values.jl OUT` in
# each tree and compare the two files.
using InnerBLAS, Random
const IB = InnerBLAS
rng = MersenneTwister(7)
out = open(ARGS[1], "w")
for T in (Float32, Float64, ComplexF32, ComplexF64), n in [1:40; 63; 100; 257; 600; 1500; 5000]
    x = T <: Complex ? T.(randn(rng, n), randn(rng, n)) : T.(randn(rng, n))
    x[rand(rng, 1:n)] *= 1e3
    for xs in (x, view(x, 1:2:n), view(x, n:-1:1))
        for alg in (nothing, IB.Vectorized{4,1}(), IB.Vectorized{8,3}())
            a = alg === nothing ? IB.asum(xs) : IB.asum(xs, alg)
            k = alg === nothing ? IB.iamax(xs) : IB.iamax(xs, alg)
            r = alg === nothing ? IB.nrm2(xs) : IB.nrm2(xs, alg)
            println(out, T, " ", n, " ", length(xs), " ", bitstring(a), " ", k, " ", bitstring(r))
        end
    end
end
close(out)
