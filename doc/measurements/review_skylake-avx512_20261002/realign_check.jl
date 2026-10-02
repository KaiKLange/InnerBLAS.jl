using InnerBLAS, Chairmarks, Printf
const IB = InnerBLAS
bits(a::AbstractFloat) = reinterpret(Base.uinttype(typeof(a)), a); bits(a::Integer) = a; bits(a::Complex) = (bits(real(a)), bits(imag(a)))
bad = 0
t0 = time()
for T in (Float64, Float32, ComplexF64, ComplexF32)
    W = IB.default_width(T)
    base = IB.REALIGN_BYTES ÷ sizeof(T)
    for n in (base - 1, base, base + 3, base + 2W + 5, 3base + 7), o in 1:(W - 1)
        px = rand(T, n + W); py = rand(T, n + W)
        x = view(px, (1 + o):(n + o)); y = view(py, (1 + o):(n + o))
        xa = collect(x); ya = collect(y)
        for (f, a, b) in ((IB.dotc, IB.dotc(xa, ya), IB.dotc(x, y)), (IB.dotu, IB.dotu(xa, ya), IB.dotu(x, y)),
                          (IB.asum, IB.asum(xa), IB.asum(x)), (IB.nrm2, IB.nrm2(xa), IB.nrm2(x)), (IB.iamax, IB.iamax(xa), IB.iamax(x)))
            bits(a) == bits(b) || (global bad += 1; println("$f $T n=$n o=$o differ: $a $b"))
        end
        # different offsets: unaligned path, still the same bits
        y2 = view(py, (2 + o % (W-1)):(n + 1 + o % (W-1)))
        ya2 = collect(y2)
        bits(IB.dotc(x, y2)) == bits(IB.dotc(xa, ya2)) || (global bad += 1; println("dot offsets differ $T $n $o"))
    end
    println(T, " ok, elapsed ", round(time() - t0; digits=1), " s")
end
println("bad = ", bad)
# timing
for T in (Float64, ComplexF64)
    n = 16384 * 8 ÷ sizeof(T) * 2
    px = rand(T, n + 8); py = rand(T, n + 8)
    x = view(px, 2:(n + 1)); y = view(py, 2:(n + 1)); xa = collect(x); ya = collect(y)
    gb(b, k) = k * n * sizeof(T) / minimum(b).time / 1e9
    @printf("%s n=%d dot aligned %.0f misaligned %.0f | asum %.0f %.0f | nrm2 %.0f %.0f | iamax %.0f %.0f GB/s\n", T, n,
        gb((@be IB.dot($xa, $ya) seconds=0.2), 2), gb((@be IB.dot($x, $y) seconds=0.2), 2),
        gb((@be IB.asum($xa) seconds=0.2), 1), gb((@be IB.asum($x) seconds=0.2), 1),
        gb((@be IB.nrm2($xa) seconds=0.2), 1), gb((@be IB.nrm2($x) seconds=0.2), 1),
        gb((@be IB.iamax($xa) seconds=0.2), 1), gb((@be IB.iamax($x) seconds=0.2), 1))
end
let n = 40000, px = rand(n + 8), py = rand(n + 8)
    x = view(px, 2:(n + 1)); y = view(py, 2:(n + 1))
    IB.dot(x, y); IB.asum(x)
    println("allocations dot/asum misaligned: ", @allocated(IB.dot(x, y)), " ", @allocated(IB.asum(x)))
end
