# BFloat16 stores round with integer arithmetic (`store_value`, `store_lanes`):
# to nearest even from Float32 and once from Float64, keeping subnormal values,
# with the same bits in the vector lanes and the scalar remainders of one call
# and on every machine. The oracle here picks the nearer of the two BFloat16
# neighbours exactly, independently of the package and of BFloat16s.jl, whose
# conversion is a hardware instruction that flushes subnormal values on CPUs
# with AVX512-BF16. The items are named `arithmetic: ...` so that the
# generic-x86 CI job runs them.

@testsetup module BFloat16Oracle
using BFloat16s
export bf16_oracle, bf16_bits, subnormal_inputs

# The value of the 16 bits `h` with an unbounded exponent: the pattern after
# the largest finite one stands for 2^128, the next value of the format.
function bf16_value(h::UInt16)
    h & 0x7fff == 0x7f80 && return copysign(2.0^128, h & 0x8000 == 0 ? 1.0 : -1.0)
    return Float64(reinterpret(Float32, UInt32(h) << 16))
end
# The BFloat16 nearest to the real `x` (a Float32 or a Float64), ties to even,
# from its two neighbours below and above in magnitude; an infinity or a NaN
# keeps its class.
function bf16_oracle(x::Union{Float32,Float64})
    isnan(x) && return reinterpret(Core.BFloat16, x < 0 || signbit(x) ? 0xffc0 : 0x7fc0)
    isinf(x) && return reinterpret(Core.BFloat16, signbit(x) ? 0xff80 : 0x7f80)
    t = Float32(x, RoundToZero)
    lo = UInt16(reinterpret(UInt32, t) >> 16)
    hi = lo + 0x0001
    a, b = abs(big(bf16_value(lo)) - big(x)), abs(big(bf16_value(hi)) - big(x))
    h = a < b ? lo : b < a ? hi : iseven(lo) ? lo : hi
    return reinterpret(Core.BFloat16, h)
end
bf16_bits(x) = reinterpret(UInt16, x)
# Float32 values around the subnormal range, the largest finite values,
# halfway cases and every class of value.
function subnormal_inputs()
    v = Float32[]
    for b in UInt32(0):UInt32(97):UInt32(0x00ffffff)
        push!(v, reinterpret(Float32, b), -reinterpret(Float32, b))
    end
    for h in UInt32(0):UInt32(0x7f7f), low in (0x00007fff, 0x00008000, 0x00008001, 0x0000ffff)
        b = (h << 16) | low
        push!(v, reinterpret(Float32, b))
    end
    append!(v, (floatmax(Float32), -floatmax(Float32), Inf32, -Inf32, NaN32, -NaN32,
                0.0f0, -0.0f0, nextfloat(0.0f0), floatmin(Float32)))
    return v
end
end

@testitem "arithmetic: BFloat16 conversion of the stores" tags = [:other] setup = [
    BFloat16Oracle,
] begin
    using SIMD, BFloat16s
    const IB = InnerBLAS
    xs = subnormal_inputs()
    # The scalar conversion and the vector lanes, 16 at a time with a
    # remainder, against the exact oracle; NaNs only by class.
    agree(a, b) = isnan(a) ? isnan(b) : bf16_bits(a) == bf16_bits(b)
    @test all(x -> agree(IB.store_value(Core.BFloat16, x), bf16_oracle(x)), xs)
    for i in 1:16:(length(xs) - 15)
        v = IB.bfloat16_round(Vec{16,Float32}(ntuple(k -> xs[i + k - 1], 16)))
        @test all(k -> bf16_bits(IB.store_value(Core.BFloat16, xs[i + k - 1])) == v[k], 1:16)
    end
    # Float64 values round once: the exact oracle, also where rounding
    # through Float32 would round twice.
    ds = [Float64(x) * (1 + s) for x in xs[1:7:end] if isfinite(x)
          for s in (0.0, 2.0^-30, -2.0^-30, 2.0^-9)]
    append!(ds, (1 + 2.0^-8 + 2.0^-30, 1 + 2.0^-8, 3.0e38, 3.4e38, 1.0e300, -1.0e300,
                 1.0e-45, 1.0e-300, Inf, -Inf, NaN))
    @test all(x -> agree(IB.store_value(Core.BFloat16, x), bf16_oracle(x)), ds)
    @test bf16_bits(IB.store_value(Core.BFloat16, 1 + 2.0^-8 + 2.0^-30)) == 0x3f81
    # Other storage types store the value unchanged.
    @test IB.store_value(Float32, 1.5) === 1.5
    @test IB.store_value(Float16, 0.1f0) === 0.1f0
end

@testitem "arithmetic: BFloat16 subnormal results in vector and scalar stores" tags = [:other] setup = [
    TestUtils, BFloat16Oracle,
] begin
    using LinearAlgebra, StableRNGs, BFloat16s
    const IB = InnerBLAS
    rng = StableRNG(2211)
    tiny = 2.0f0^-66
    to_bf16(x) = bf16_oracle.(x)
    for W in (16, 8), (m, n) in ((1, 3), (W - 1, 5), (2W + 3, 7), (3W + 5, 19))
        # Products of two operands of size 2^-66 lie near the smallest
        # normal Float32, half of them subnormal: the lanes and the scalar
        # remainder of each output must take the same rounding.
        A = to_bf16(randn(rng, Float32, m, n) .* tiny)
        x = to_bf16(randn(rng, Float32, n) .* tiny)
        y = to_bf16(randn(rng, Float32, m) .* tiny .* tiny)
        inner = IB.Vectorized{W,2}()
        alg = IB.Widened{Float32}(inner)
        for β in (0.0f0, 0.5f0)
            start = iszero(β) ? fill(reinterpret(Core.BFloat16, 0x7fc0), m) : copy(y)
            expected = to_bf16(IB.gemv!('N', 1.0f0, Float32.(A), Float32.(x), β,
                                        iszero(β) ? fill(NaN32, m) : Float32.(y), inner))
            @test any(e -> 0 < abs(Float32(e)) < floatmin(Float32), expected)
            @test bits_equal(IB.gemv!('N', 1.0f0, A, x, β, start, alg), expected)
        end
    end
    # The widened reference products, rank-k updates and solves store with
    # one rounding of the Float32 result, here subnormal.
    R = IB.Widened{Float32}(IB.Reference())
    for (m, n, k) in ((5, 3, 4), (17, 9, 33))
        A = to_bf16(randn(rng, Float32, m, k) .* tiny)
        B = to_bf16(randn(rng, Float32, k, n) .* tiny)
        expected = to_bf16(IB.gemm!('N', 'N', 1.0f0, Float32.(A), Float32.(B), 0.0f0,
                                    zeros(Float32, m, n), IB.Reference()))
        @test any(e -> 0 < abs(Float32(e)) < floatmin(Float32), expected)
        C = zeros(Core.BFloat16, m, n)
        @test bits_equal(IB.gemm!('N', 'N', 1.0f0, A, B, 0.0f0, C, R), expected)
        ws = zeros(UInt8, IB.gemm_workspace_size(Core.BFloat16, m, n, k,
                                                 IB.Widened{Float32}(IB.default_algorithm(
                                                     IB.gemm!, Float32))))
        tiled = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
        expected_tiled = to_bf16(IB.gemm!('N', 'N', 1.0f0, Float32.(A), Float32.(B), 0.0f0,
                                          zeros(Float32, m, n),
                                          IB.default_algorithm(IB.gemm!, Float32)))
        @test bits_equal(IB.gemm!('N', 'N', 1.0f0, A, B, 0.0f0, zeros(Core.BFloat16, m, n),
                                  ws, tiled), expected_tiled)
    end
    # A triangular solve rounds each solved unknown to the storage type: the
    # reference in its scalar loop, the tiles in `storage_round`, with the
    # same bits for every inner algorithm, here with subnormal unknowns.
    for (m, n) in ((7, 3), (37, 5), (70, 9)), side in ('L', 'R'), trans in ('N', 'T')
        k = side == 'L' ? m : n
        A = to_bf16(Float32.(randn(rng, k, k) + 4k * I))
        B = to_bf16(randn(rng, Float32, m, n) .* (2.0f0^-120))
        results = map((R, IB.Widened{Float32}(IB.default_algorithm(IB.trsm!, Float32)))) do alg
            Bc = copy(B)
            ws = zeros(UInt8, IB.trsm_workspace_size(Core.BFloat16, side, m, n, alg))
            IB.trsm!(side, 'L', trans, 'N', 1.0f0, A, Bc, ws, alg)
        end
        @test any(b -> 0 < abs(Float32(b)) < floatmin(Float32), results[1])
        @test bits_equal(results[1], results[2])
    end
    # The widened reference updates of Level 1 and 2 store each element
    # once, here subnormal: the Float32 reference rounded by the oracle.
    for n in (1, 7, 16, 33)
        x = to_bf16(randn(rng, Float32, n) .* 2.0f0^-128)
        y = to_bf16(randn(rng, Float32, n) .* 2.0f0^-128)
        X, Y = Float32.(x), Float32.(y)
        @test bits_equal(IB.axpy!(0.75f0, x, copy(y), R),
                         to_bf16(IB.axpy!(0.75f0, X, copy(Y), IB.Reference())))
        @test bits_equal(IB.scal!(0.375f0, copy(x), R),
                         to_bf16(IB.scal!(0.375f0, copy(X), IB.Reference())))
        xr, yr = IB.rot!(copy(x), copy(y), 0.6f0, 0.8f0, R)
        Xr, Yr = IB.rot!(copy(X), copy(Y), 0.6f0, 0.8f0, IB.Reference())
        @test bits_equal(xr, to_bf16(Xr)) && bits_equal(yr, to_bf16(Yr))
        A = to_bf16(randn(rng, Float32, n, 5) .* 2.0f0^-128)
        u = to_bf16(randn(rng, Float32, 5))
        v = to_bf16(randn(rng, Float32, n))
        @test bits_equal(IB.ger!(0.5f0, v, u, copy(A), R),
                         to_bf16(IB.ger!(0.5f0, Float32.(v), Float32.(u), Float32.(A),
                                         IB.Reference())))
    end
    # The widened vectorized triangular solve rounds each unknown as the
    # widened reference does, in its vector groups and scalar remainders.
    for n in (5, 19, 40), uplo in ('U', 'L'), trans in ('N', 'T')
        A = to_bf16(Float32.(randn(rng, n, n) + 4n * I))
        x = to_bf16(randn(rng, Float32, n) .* 2.0f0^-120)
        solved = IB.trsv!(uplo, trans, 'N', A, copy(x), R)
        @test any(b -> 0 < abs(Float32(b)) < floatmin(Float32), solved)
        alg = IB.Widened{Float32}(IB.default_algorithm(IB.trsv!, Float32, Float32))
        ws = zeros(UInt8, IB.trsv_workspace_size(Core.BFloat16, n, alg))
        @test bits_equal(IB.trsv!(uplo, trans, 'N', A, copy(x), ws, alg), solved)
    end
    # Entry conversions and copies: fill! converts its value once, copy!
    # converts each element, both with the same rounding.
    v = Float32[reinterpret(Float32, 0x00012345), 3.0f-39, -1.0f-40, 1.5f0]
    y = zeros(Core.BFloat16, 4)
    IB.copy!(y, v, IB.Reference())
    @test bits_equal(y, to_bf16(v))
    for a in v
        z = zeros(Core.BFloat16, 3)
        IB.fill!(z, a, IB.Reference())
        @test all(e -> bf16_bits(e) == bf16_bits(bf16_oracle(a)), z)
    end
end

@testitem "arithmetic: portable BFloat16 rotation cosine and fused update" tags = [:other] begin
    using BFloat16s
    const IB = InnerBLAS
    tiny = ldexp(1.0, -133)
    @test reinterpret(UInt16, IB.convert_cosine(:rot!, BFloat16, tiny)) == 0x0001
    y = zeros(BFloat16, 1)
    IB.axpy_dot!(tiny, [1.0], y, [1.0], IB.Reference())
    @test reinterpret(UInt16, only(y)) == 0x0001
end
