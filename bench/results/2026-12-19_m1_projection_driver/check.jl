# Compare the default packed schedule with the same inner blocks run directly.
using InnerBLAS, Random
const IB = InnerBLAS

function sweep(T)
    rng = Xoshiro(1942)
    g = IB.default_gemm(T)
    count = 0
    for fa in "NTC", fb in "NTC", m in (31, 32, 33), n in 1:19, k in (1, 32, g.packed.kc + 1)
        A = randn(rng, T, fa == 'N' ? (m, k) : (k, m))
        B = randn(rng, T, fb == 'N' ? (k, n) : (n, k))
        C = randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, g.packed))
        ref = IB.gemm!(fa, fb, -one(T), A, B, one(T), copy(C), g)
        IB.gemm!(fa, fb, -one(T), A, B, one(T), C, ws, g.packed)
        @assert isequal(C, ref) (T, fa, fb, m, n, k)
        count += 1
    end
    println(T, " ", count)
end

foreach(sweep, (Float32, Float64, ComplexF32, ComplexF64))
