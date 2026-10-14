# Real dot with an explicit wide width: first-call compilation of the
# realigned path, then the median of a 20-ms Chairmarks sample at every lane
# offset of 64 KiB-and-larger operands. One line per case.
using InnerBLAS, Chairmarks, StableRNGs
const IB = InnerBLAS
rng = StableRNG(953)
for (T, W) in ((Float64, 32), (Float32, 64))
    alg = IB.Vectorized{W,2}()
    n = 4 * IB.REALIGN_BYTES ÷ sizeof(T)
    px, py = randn(rng, T, n + 2W), randn(rng, T, n + 2W)
    base = GC.@preserve px mod(-Int(UInt(pointer(px)) ÷ sizeof(T)), W)
    basey = GC.@preserve py mod(-Int(UInt(pointer(py)) ÷ sizeof(T)), W)
    x(o) = view(px, (base + o + 1):(base + o + n)); y(o) = view(py, (basey + o + 1):(basey + o + n))
    t = @timed IB.dotu(x(1), y(1), alg)
    println("$T W=$W first-call\t", t.time * 1e9, "\t", t.compile_time * 1e9, "\t", t.bytes)
    for o in 0:(W - 1)
        b = @be IB.dotu($(x(o)), $(y(o)), $alg) seconds = 0.02
        println("$T W=$W offset=$o\t", 1e9 * Chairmarks.median(b).time)
    end
end
