# Stores of Float64 results into Float16 storage round once, to nearest with
# ties to even, in the scalar stores (`store_value`) and in the vector stores
# (`lanes`), with the same bits on every machine. The oracle rounds exactly:
# below 2^-14 the Float16 values are the multiples of 2^-24, and scaling by a
# power of two is exact. The conversion of Base rounds some of these values
# twice on x86 without AVX512-FP16. The item is named `arithmetic: ...` so
# that the generic-x86 CI job runs it.

@testitem "arithmetic: Float16 stores of Float64 results round once" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    using SIMD: Vec
    const IB = InnerBLAS
    subnormal16(x::Float64) = Float16(round(x * 2.0^24, RoundNearest) * 2.0^-24)
    rng = StableRNG(7)
    xs = [(rand(rng) * 2.0^-14) * rand(rng, (-1, 1)) for _ in 1:200_000]
    # Values one Float32 rounding away from a midpoint of two subnormals.
    for h in 0x0000:0x03ff, d in (-2.0^-77, 0.0, 2.0^-77), e in (-2.0^-48, 2.0^-48)
        push!(xs, (Float64(h) + 0.5) * 2.0^-24 + e + d)
    end
    want = subnormal16.(xs)
    @test bits_equal(IB.store_value.(Float16, xs), want)
    @test bits_equal(IB.copy!(zeros(Float16, length(xs)), xs), want)
    n = 8 * (length(xs) ÷ 8)
    lanes = [IB.lanes(Vec{8,Float16}, Vec{8,Float64}(ntuple(l -> xs[i + l - 1], 8)))[l]
             for i in 1:8:n for l in 1:8]
    @test bits_equal(lanes, want[1:n])
    # The vector form on every class of value equals the scalar form.
    all16 = Float64[]
    for _ in 1:100_000
        push!(all16, rand(rng, Bool) ? reinterpret(Float64, rand(rng, UInt64)) :
                     ldexp(1 + rand(rng), rand(rng, -30:17)) * rand(rng, (-1, 1)))
    end
    append!(all16, (0.0, -0.0, Inf, -Inf, NaN, 65519.99, 65520.0, -65520.0, 2.0^-25))
    resize!(all16, 8 * (length(all16) ÷ 8))
    for i in 1:8:length(all16)
        v = IB.lanes(Vec{8,Float16}, Vec{8,Float64}(ntuple(l -> all16[i + l - 1], 8)))
        @test all(l -> bits_equal(v[l], IB.float16_round(all16[i + l - 1]); nan_bits=false), 1:8)
    end
    # Kernels: a mixed call, the widened reference and the widened vectors.
    v = 2.0^-25 + 2.0^-48 - 2.0^-77
    @test IB.axpy!(1.0, [v], Float16[0])[1] === subnormal16(v)
    A = ones(Float16, 9, 1)
    for alg in (IB.Widened{Float64}(IB.Reference()), IB.Widened{Float64}(IB.Vectorized{8,2}()))
        y = IB.gemv!('N', v, A, Float16[1], 0.0, fill(Float16(NaN), 9), alg)
        @test all(==(subnormal16(v)), y)
    end
    z = IB.axpy!(complex(1.0, 0.0), [complex(v, -v)], ComplexF16[0])
    @test z[1] === complex(subnormal16(v), subnormal16(-v))
end
