# The time of the entry point for products of orders 4 and 8: the update
# `C = C - A*B'` with a workspace, with `Fast()`, without an algorithm and
# with Fast and the default profile, which reads no tile choice. A time is
# the least of nine batches of calls. Argument: seed.
using InnerBLAS, Random
const IB = InnerBLAS
@noinline function batch(f::F, calls) where {F}
    start = time_ns()
    for _ in 1:calls
        f()
    end
    return (time_ns() - start) / calls
end
least(f) = (batch(f, 1000); minimum(batch(f, 300_000) for _ in 1:9))
function entry(::Type{T}, rng, m, n, k) where {T}
    A, B, C = rand(rng, T, m, k), rand(rng, T, n, k), rand(rng, T, m, n)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k))
    fast, default = IB.Fast(), IB.Fast(IB.gemm_profile(T, :default))
    a, b = -one(T), one(T)
    times = (fast=least(() -> IB.gemm!('N', 'C', a, A, B, b, C, ws, fast)),
             plain=least(() -> IB.gemm!('N', 'C', a, A, B, b, C, ws)),
             default=least(() -> IB.gemm!('N', 'C', a, A, B, b, C, ws, default)))
    for (method, ns) in pairs(times)
        println(join((T, m, n, k, method, round(ns; digits=2)), ','))
    end
end
function entries(seed)
    rng = Xoshiro(seed)
    println("type,m,n,k,method,ns")
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        # A call without a workspace times the two tiles where the tree does.
        A = rand(rng, T, 128, 128)
        IB.gemm!(1, A, A, 0, similar(A), IB.Fast())
        IB.gemm!(1, A, A, 0, similar(A))
        println(stderr, T, " tile state ", IB.plain_tile_choice(T).state)
        for (m, n, k) in ((4, 4, 1), (4, 4, 4), (8, 8, 8))
            entry(T, rng, m, n, k)
        end
    end
end
entries(parse(Int, ARGS[1]))
