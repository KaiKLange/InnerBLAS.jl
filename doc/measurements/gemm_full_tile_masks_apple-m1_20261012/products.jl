# julia --project=bench doc/measurements/gemm_full_tile_masks_apple-m1_20261012/products.jl
# Run on each compared source tree, with the same host and power settings.
using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
function products(::Type{T}) where {T}
    rng = Xoshiro(925)
    alg = IB.default_gemm(T).unpacked
    for m in (511, 512), n in (7, 12, 13, 31), trans in ('N', 'T')
        k = 200
        A = randn(rng, T, trans == 'N' ? (m, k) : (k, m))
        B, C = randn(rng, T, k, n), zeros(T, m, n)
        f = () -> IB.gemm!(trans, 'N', one(real(T)), A, B, zero(real(T)), C, alg)
        f()
        for repeat in 1:5
            ns = (@b f() seconds=0.05).time * 1e9
            println(T, '\t', m, '\t', n, '\t', k, '\t', trans, '\t', repeat, '\t', ns, '\t', typeof(alg))
        end
    end
end
println("type\tm\tn\tk\ttransA\trepeat\tns\talgorithm")
for T in (Float32, Float64, ComplexF32, ComplexF64)
    Base.invokelatest(products, T)
end
