using InnerBLAS, Chairmarks, StableRNGs
const IB = InnerBLAS
# Both forms receive a remainder of exactly three whole vectors.
@noinline function product!(::Val{OnePass}, ::Val{W}, ::Val{U}, A, x, y) where {OnePass,W,U}
    m, n = size(A)
    T = eltype(A)
    GC.@preserve A x y begin
        a, vx, vy = IB.ColumnAddress(A), IB.Contiguous(x), IB.Contiguous(y)
        lay = IB.UnitStride()
        if OnePass === :driver
            IB.gemv_n!(Val(W), Val(U), lay, T(0.75), a, vx, zero(T), vy, m, n)
            return y
        end
        i = 1
        while i + U * W - 1 <= m
            IB.gemv_n_block!(Val(W), Val(U), lay, T(0.75), a, vx, zero(T), vy, i, n)
            i += U * W
        end
        if OnePass
            IB.gemv_n_block!(Val(W), Val(3), lay, T(0.75), a, vx, zero(T), vy, i, n)
        else
            i = IB.gemv_n_vectors!(Val(W), Val(U ÷ 2), lay, T(0.75), a, vx,
                                   zero(T), vy, i, m, n)
            IB.gemv_n_rows!(Val(W ÷ 2), lay, T(0.75), a, vx, zero(T), vy, i, m, n)
        end
    end
    return y
end
function measure(::Type{T}) where {T}
    rng = StableRNG(174)
    W, U = typeof(IB.default_gemv(T)).parameters
    @assert U == 4
    for m in (3W, 7W), n in (1, 5, 32, 256, 2048)
        A, x = randn(rng, T, m, n), randn(rng, T, n)
        oldy, newy = fill(T(NaN), m), fill(T(NaN), m)
        old() = product!(Val(false), Val(W), Val(U), A, x, oldy)
        driver() = product!(Val(:driver), Val(W), Val(U), A, x, newy)
        single() = product!(Val(true), Val(W), Val(U), A, x, newy)
        @assert all(isequal.(old(), single()))
        @assert all(isequal.(old(), driver()))
        for repeat in 1:5
            for name in (isodd(repeat) ? (:two, :one, :driver) : (:driver, :one, :two))
                f = name == :two ? old : name == :one ? single : driver
                ns = (@b f() seconds=0.03).time * 1e9
                println(T, '\t', m, '\t', n, '\t', W, '\t', U, '\t', repeat, '\t', name, '\t', ns)
            end
        end
    end
end
println("type\tm\tn\tW\tU\trepeat\tpasses\tns")
for T in (Float32, Float64)
    Base.invokelatest(measure, T)
end
