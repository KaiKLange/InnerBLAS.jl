using InnerBLAS, SIMD, Chairmarks, Printf, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
gb(b, bytes) = bytes / minimum(b).time / 1e9
# Baseline first (precompiled code), then redefine the mode selection to :int for 64-bit parts.
function bench(label)
    for T in (Float64, ComplexF64, Float32)
        for n in (1000, 16384, 65536, 1_000_000)
            x = rand(T, n)
            x[end ÷ 2] = T(3)  # a clear maximum in the middle
            b = @be IB.iamax($x) seconds=0.2
            @printf("%-8s %-10s n=%7d  %7.1f ns  %6.1f GB/s\n", label, T, n, minimum(b).time*1e9, gb(b, n*sizeof(T)))
        end
    end
end
bench("fp")
# Same results, different instructions: unsigned keys for 64-bit parts too.
@eval IB begin
    function viamax_search(::Val{W}, ::Val{U}, lay::Layout, x::VecLike{T}, n::Int,
                           chunk::Int) where {W,U,T}
        R = real(T)
        I = iamax_lane_type(R)
        mode = Val(:int)
        step = U * W
        best = -one(R)
        k = 0
        lo = 1
        @inbounds while n - lo + 1 >= W
            hi = lo - 1 + min(chunk, step * ((n - lo + 1) ÷ step))
            top = n - hi < step ? n : hi
            M, j, nan = iamax_search(mode, Val(W), Val(U), I, lay, x, lo, hi, top)
            nan && return iamax_scan(Val(W), lay, x, lo, top, zero(R), true)
            if M > best
                best = M
                k = j
            end
            lo = top + 1
        end
        @inbounds for i in lo:n
            key = iamax_key(x[i])
            isnan(key) && return i
            if key > best
                best = key
                k = i
            end
        end
        return k
    end
end
# correctness vs Reference on random data with NaN, ties, and Inf
for T in (Float64, ComplexF64), n in (600, 5000, 70000)
    x = rand(T, n); x[7] = x[5]
    @assert IB.iamax(x) == IB.iamax(x, IB.Reference())
    y = copy(x); y[n ÷ 3] = T(NaN); @assert IB.iamax(y) == IB.iamax(y, IB.Reference())
    z = copy(x); z[n ÷ 2] = T(Inf); z[n ÷ 2 + 9] = T(Inf); @assert IB.iamax(z) == IB.iamax(z, IB.Reference())
    w = copy(x) .* T(1e-310); @assert IB.iamax(w) == IB.iamax(w, IB.Reference())
end
println("int mode gives the reference indices")
bench("int")
