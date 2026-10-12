using InnerBLAS, SIMD, Chairmarks, StableRNGs
const IB = InnerBLAS
# Two read patterns with identical addressing and reduction arithmetic.
struct ReadPattern{T,F,Exact} <: AbstractVector{T}
    p::Ptr{T}
    n::Int
end
Base.size(x::ReadPattern) = (x.n,)
Base.pointer(x::ReadPattern{T,F}, i::Integer) where {T,F} =
    x.p + (i - 1) * (F ? 2 : -2) * sizeof(T)
Base.getindex(x::ReadPattern, i::Int) = unsafe_load(pointer(x, i))
@inline function IB.gather_vec(::Type{Vec{W,T}}, x::ReadPattern{T,F,Exact}, i::Integer) where {W,T,F,Exact}
    if Exact
        return Vec{W,T}(ntuple(k -> unsafe_load(pointer(x, i + k - 1), :unordered), Val(W)))
    end
    low = F ? pointer(x, i) : pointer(x, i + W - 1)
    a = vload(Vec{W,T}, low)
    b = vload(Vec{W,T}, low + (W - 1) * sizeof(T))
    idx = ntuple(Val(W)) do k
        d = F ? 2(k - 1) : 2(W - k)
        d <= W - 1 ? d : d + 1
    end
    return shufflevector(a, b, Val(idx))
end
function measure(::Type{T}, ::Val{F}) where {T,F}
    rng = StableRNG(173)
    W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))).parameters
    for n in (32, 256, 4096, 65536)
        px, py = randn(rng, T, 2n), randn(rng, T, 2n)
        first = F ? 1 : 2n - 1
        GC.@preserve px py begin
            oldx, oldy = ReadPattern{T,F,false}(pointer(px, first), n), ReadPattern{T,F,false}(pointer(py, first), n)
            newx, newy = ReadPattern{T,F,true}(pointer(px, first), n), ReadPattern{T,F,true}(pointer(py, first), n)
            old() = IB.vdot(Val(W), Val(U), IB.NonUnitStride(), IB.Trans(), oldx, oldy, n)
            exact() = IB.vdot(Val(W), Val(U), IB.NonUnitStride(), IB.Trans(), newx, newy, n)
            @assert isequal(old(), exact())
            for repeat in 1:5
                for name in (isodd(repeat) ? (:overlap, :exact) : (:exact, :overlap))
                    f = name == :overlap ? old : exact
                    ns = (@b f() seconds=0.03).time * 1e9
                    println(T, '\t', F ? 2 : -2, '\t', n, '\t', W, '\t', U, '\t', repeat, '\t', name, '\t', ns)
                end
            end
        end
    end
end
println("type\tstride\tn\tW\tU\trepeat\tloads\tns")
for T in (Float32, Float64), forward in (true, false)
    Base.invokelatest(measure, T, Val(forward))
end
