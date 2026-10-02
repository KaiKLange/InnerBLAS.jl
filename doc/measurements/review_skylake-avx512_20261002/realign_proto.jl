# Realigned loads for misaligned reductions: the lanes of a misaligned vector
# from two aligned loads and one shuffle. Same lanes, so the same bits.
using InnerBLAS, SIMD, Chairmarks, Printf, LinearAlgebra
using SIMD: Vec, vload, shufflevector
const IB = InnerBLAS
BLAS.set_num_threads(1)

@generated function realign(a::Vec{W,T}, b::Vec{W,T}, ::Val{O}) where {W,T,O}
    idx = Tuple(O:(O + W - 1))
    return :($(Expr(:meta, :inline)); shufflevector(a, b, Val($idx)))
end

# asum of x[1:n] with x[1] at lane offset O (0 < O < W) of a 64-byte block.
function asum_realigned(::Val{W}, ::Val{U}, ::Val{O}, p::Ptr{T}, n::Int) where {W,U,O,T}
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    base = p - O * sizeof(T)          # aligned block holding x[1]
    i = 1
    # Realigned main loop: needs aligned block k+U, which ends at element
    # (k+U)W - O + W - 1 (0-based) <= n - 1.
    k = 0
    if n >= (U + 1) * W
        a0 = vload(V, p)              # first vector by an unaligned load is not needed: we load block 0 unaligned? use masked-free approach: block 0 contains O elements before x[1]; realign uses lanes O.. of block 0, which are x[1..W-O]: read block 0 through an unaligned load of p - O? Not allowed; instead load block 0 aligned from base (reads before x[1], inside the same cache line).
        a0 = vload(V, base)
        while (k + U) * W - O + W - 1 <= n - 1
            accs = asum_rblock(accs, base, k, a0, Val(O))
            a0 = vload(V, base + (k + U) * W * sizeof(T))
            k += U
        end
        i = k * W + 1
    end
    # The rest as the package does: unaligned loads.
    @inbounds while i + W - 1 <= n
        u = ((i - 1) ÷ W) % U + 1
        accs = Base.setindex(accs, accs[u] + abs(vload(V, p + (i - 1) * sizeof(T))), u)
        i += W
    end
    s = IB.hsum(IB.tree_sum(accs))
    t = zero(T)
    while i <= n
        t += abs(unsafe_load(p, i)); i += 1
    end
    return s + t
end
@inline function asum_rblock(accs::NTuple{U,V}, base::Ptr{T}, k::Int, a0::V, ::Val{O}) where {U,W,T,V<:Vec{W,T},O}
    # vectors k, ..., k+U-1 from aligned blocks k..k+U
    prev = a0
    out = accs
    for u in 1:U
        nxt = vload(V, base + (k + u) * W * sizeof(T))
        v = realign(prev, nxt, Val(O))
        out = Base.setindex(out, out[u] + abs(v), u)
        prev = nxt
    end
    return out
end

function dot_realigned(::Val{W}, ::Val{U}, ::Val{O}, px::Ptr{T}, py::Ptr{T}, n::Int) where {W,U,O,T}
    # x misaligned by O lanes, y aligned (as in the harness: both offset by one
    # element; then both are misaligned by the same O: realign both).
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(U))
    bx = px - O * sizeof(T); by = py - O * sizeof(T)
    i = 1; k = 0
    if n >= (U + 1) * W
        ax = vload(V, bx); ay = vload(V, by)
        while (k + U) * W - O + W - 1 <= n - 1
            accs, ax, ay = dot_rblock(accs, bx, by, k, ax, ay, Val(O))
            k += U
        end
        i = k * W + 1
    end
    while i + W - 1 <= n
        u = ((i - 1) ÷ W) % U + 1
        accs = Base.setindex(accs, fma(vload(V, px + (i - 1) * sizeof(T)), vload(V, py + (i - 1) * sizeof(T)), accs[u]), u)
        i += W
    end
    s = IB.hsum(IB.tree_sum(accs))
    t = zero(T)
    while i <= n
        t = fma(unsafe_load(px, i), unsafe_load(py, i), t); i += 1
    end
    return s + t
end
@inline function dot_rblock(accs::NTuple{U,V}, bx::Ptr{T}, by::Ptr{T}, k::Int, ax::V, ay::V, ::Val{O}) where {U,W,T,V<:Vec{W,T},O}
    out = accs
    for u in 1:U
        nx = vload(V, bx + (k + u) * W * sizeof(T)); ny = vload(V, by + (k + u) * W * sizeof(T))
        out = Base.setindex(out, fma(realign(ax, nx, Val(O)), realign(ay, ny, Val(O)), out[u]), u)
        ax = nx; ay = ny
    end
    return (out, ax, ay)
end

T = Float64; W = 8
for n in (1000, 8192, 32768, 65536, 100000)
    for off in (1, 3)
        xp = rand(T, n + 8); yp = rand(T, n + 8)
        x = view(xp, (1 + off):(n + off)); y = view(yp, (1 + off):(n + off))
        xa = view(xp, 1:n); ya = view(yp, 1:n)
        px = pointer(x); py = pointer(y)
        O = Int((UInt(px) % 64) ÷ 8); @assert O == off
        r1 = IB.asum(x); r2 = asum_realigned(Val(W), Val(3), Val(O), px, n)
        r1 == r2 || println("asum bits differ n=$n off=$off")
        d1 = IB.dot(x, y); d2 = dot_realigned(Val(W), Val(4), Val(O), px, py, n)
        d1 == d2 || println("dot bits differ n=$n off=$off: $d1 vs $d2")
        b1 = @be IB.asum($x) seconds=0.2; b2 = @be asum_realigned($(Val(W)), $(Val(3)), $(Val(O)), $px, $n) seconds=0.2
        b0 = @be IB.asum($xa) seconds=0.2
        c1 = @be IB.dot($x, $y) seconds=0.2; c2 = @be dot_realigned($(Val(W)), $(Val(4)), $(Val(O)), $px, $py, $n) seconds=0.2
        c0 = @be IB.dot($xa, $ya) seconds=0.2
        gb(b, k) = k * n * 8 / minimum(b).time / 1e9
        @printf("n=%6d off=%d  asum: aligned %6.1f  misaligned %6.1f  realigned %6.1f GB/s | dot: aligned %6.1f misaligned %6.1f realigned %6.1f GB/s\n",
            n, off, gb(b0,1), gb(b1,1), gb(b2,1), gb(c0,2), gb(c1,2), gb(c2,2))
    end
end
