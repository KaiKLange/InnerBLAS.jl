# Tests of the Vectorized kernels of level 1 (doc/design.md, sections 1
# and 3.4): every size up to three times U W, with larger random sizes, for
# several widths and unroll counts, every layout, and the defaults' code.

@testsetup module VectorizedCases
using InnerBLAS
# Width and unroll pairs: small ones whose remainders and tails are short, and
# the default of each kernel for the element type, so that the shipped code
# runs at every size up to three times its U W.
const SMALL = [(2, 1), (4, 3), (8, 2)]

"""
    params(kernels, T) -> Vector{Tuple{Int,Int}}

`SMALL` and the `(W, U)` of the default algorithm of each of `kernels` for
vectors of element type `T`.
"""
function params(kernels, T)
    pairs = copy(SMALL)
    for (f, nargs) in kernels
        args = ntuple(_ -> zeros(T, 1), nargs)
        W, U = typeof(InnerBLAS.default_algorithm(f, args...)).parameters
        (W, U) in pairs || push!(pairs, (W, U))
    end
    return pairs
end
export params
end

@testitem "Vectorized: axpy! equals the reference bit for bit" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(90)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.axpy!, 2),), T)
        alg = IB.Vectorized{W,U}()
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)], α in scalars
            x = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            expected = IB.axpy!(α, x, copy(y0), IB.Reference())
            @test bits_equal(IB.axpy!(α, x, copy(y0), alg), expected)
            n == 0 && continue
            # Every layout, paired so that the two arrays differ in layout:
            # strided, offset, reversed and generic vectors.
            for ((_, xv), (_, yv)) in zip(vector_variants(x), reverse(vector_variants(y0)))
                IB.axpy!(α, xv, yv, alg)
                @test bits_equal(collect(yv), expected)
            end
        end
    end
end

@testitem "Vectorized: copy!, swap!, fill!, scal!, axpby! equal the reference \
           bit for bit" tags = [:other] setup = [TestUtils, VectorizedCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(92)
    kernels = ((IB.copy!, 2), (IB.swap!, 2), (IB.fill!, 1), (IB.scal!, 1), (IB.axpby!, 2))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (W, U) in params(kernels, T)
        alg = IB.Vectorized{W,U}()
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)]
            x = test_randn(rng, T, n)
            y = test_randn(rng, T, n)
            # A NaN is moved exactly by copy!, swap! and fill!; the arithmetic
            # kernels give a NaN of unspecified sign and payload.
            n >= 2 && (x[2] = nan_value(T); y[1] = -zero(T))
            scaled = [IB.scal!(α, copy(x), IB.Reference()) for α in scalars]
            for ((_, xv), (_, yv)) in zip(vector_variants(x), reverse(vector_variants(y)))
                @test bits_equal(collect(IB.copy!(yv, xv, alg)), x)
                copyto!(yv, y)
                IB.swap!(xv, yv, alg)
                @test bits_equal(collect(xv), y) && bits_equal(collect(yv), x)
                IB.fill!(xv, T <: Complex ? T(1.5, -2) : T(1.5), alg)
                @test all(==(T <: Complex ? T(1.5, -2) : T(1.5)), xv)
                for (α, expected) in zip(scalars, scaled)
                    copyto!(yv, x)
                    IB.scal!(α, yv, alg)
                    @test bits_equal(collect(yv), expected; nan_bits=false)
                end
                # axpby! with every combination of real and complex scalars,
                # and with β == 0, whose output is NaN-filled: it must not be
                # read.
                copyto!(xv, x)
                for α in scalars, β in (scalars..., zero(T))
                    y_in = iszero(β) ? nan_filled(T, n) : y
                    copyto!(yv, y_in)
                    IB.axpby!(α, xv, β, yv, alg)
                    @test bits_equal(collect(yv),
                                     IB.axpby!(α, x, β, copy(y_in), IB.Reference());
                                     nan_bits=false)
                end
            end
        end
    end
end

@testitem "Streaming: copy! and fill! equal the reference bit for bit" tags = [:other] setup = [
    TestUtils,
    VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(93)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for (W, U) in params(((IB.copy!, 2), (IB.fill!, 1)), T)
            # min_bytes = 0 streams every unit-stride output that can be
            # aligned, so that the head, the main loop and the tail of the
            # streamed loop run at every size and alignment.
            alg = IB.Streaming{W,U}(0)
            a = T <: Complex ? T(1.5, -2) : T(1.5)
            for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)]
                x = test_randn(rng, T, n)
                n >= 2 && (x[2] = nan_value(T); x[1] = -zero(T))
                for ((_, xv), (_, yv)) in zip(vector_variants(x),
                                              reverse(vector_variants(x)))
                    fill!(yv, zero(T))
                    @test bits_equal(collect(IB.copy!(yv, xv, alg)), x)
                    @test all(==(a), IB.fill!(yv, a, alg))
                end
                # Outputs that start at each element offset from a multiple
                # of the vector size; the elements around them are untouched.
                for k in 0:W
                    buf = nan_filled(T, n + W + 2)
                    yv = view(buf, (k + 2):(k + n + 1))
                    IB.copy!(yv, x, alg)
                    @test bits_equal(collect(yv), x)
                    @test isnan(buf[k + 1]) && isnan(buf[k + n + 2])
                    IB.fill!(yv, a, alg)
                    @test all(==(a), yv)
                    @test isnan(buf[k + 1]) && isnan(buf[k + n + 2])
                end
            end
        end
    end
    # Complex elements at an odd multiple of 8 bytes never reach a multiple of
    # the vector size and are stored as by Vectorized.
    buf = zeros(Float64, 2 * 40 + 1)
    z = reinterpret(ComplexF64, view(buf, 2:length(buf)))
    @test IB.layout(z) === IB.UnitStride()
    @test IB.stream_head(IB.Streaming{8,2}(0), z, 40, 1) == 40
    x = test_randn(rng, ComplexF64, 40)
    @test bits_equal(collect(IB.copy!(z, x, IB.Streaming{8,2}(0))), x)
    # The threshold counts the bytes of all arrays of the call.
    v = zeros(1024)
    @test IB.stream_head(IB.Streaming{8,2}(2 * 8 * 1024), v, 1024, 2) == 0
    @test IB.stream_head(IB.Streaming{8,2}(2 * 8 * 1024 + 1), v, 1024, 2) == 1024
    @test IB.stream_head(IB.Streaming{8,2}(8 * 1024 + 1), v, 1024, 1) == 1024
    # Errors: parameters, element types, and the kernels without streaming,
    # which reject it before their quick paths.
    @test_throws ArgumentError IB.Streaming{8,2}(-1)
    @test_throws ArgumentError IB.Streaming{3,2}(0)
    alg = IB.Streaming{2,1}(0)
    @test_throws ArgumentError IB.copy!(zeros(2), zeros(Float32, 2), alg)
    @test_throws ArgumentError IB.fill!(big.(zeros(2)), 1, alg)
    e = Float64[]
    @test_throws ArgumentError IB.swap!(e, e, alg)
    @test_throws ArgumentError IB.scal!(2.0, e, alg)
    @test_throws ArgumentError IB.axpy!(2.0, e, e, alg)
    @test_throws ArgumentError IB.axpby!(2.0, e, 0.0, e, alg)
    @test_throws ArgumentError IB.dotc(e, e, alg)
    @test_throws ArgumentError IB.dotu(e, e, alg)
    @test_throws ArgumentError IB.asum(e, alg)
    @test_throws ArgumentError IB.iamax(e, alg)
    @test_throws ArgumentError IB.nrm2(e, alg)
    @test_throws ArgumentError IB.rot!(e, e, 1.0, 0.0, alg)
    @test_throws ArgumentError IB.ger!(1.0, e, e, zeros(0, 0), alg)
end

@testitem "Vectorized: dot accuracy and layouts" tags = [:other] setup = [TestUtils, VectorizedCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(91)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.dotc, 2),), T)
        alg = IB.Vectorized{W,U}()
        sizes = [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 2000)]
        for n in unique(sizes)
            x = test_randn(rng, T, n)
            y = test_randn(rng, T, n)
            S = abs_dot(x, y)
            for f in (IB.dotc, IB.dotu)
                computed = f(x, y, alg)
                exact = f(to_reference(x), to_reference(y))
                D = IB.rounding_depth(f, alg, T, n)
                μ = IB.underflow_weight(f, alg, T, n)
                bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
                @test record!(worst, (nameof(f), T, W, U),
                              error_ratio(computed, exact, bound)) <= 1
                # Every layout gives the same bits, as does a repeated call.
                for ((_, xv), (_, yv)) in zip(vector_variants(x),
                                              reverse(vector_variants(y)))
                    @test bits_equal(f(xv, yv, alg), computed)
                end
                @test bits_equal(f(x, y, alg), computed)
            end
        end
    end
    report(worst, "Vectorized dot")
end

@testitem "Vectorized: the dot body computes in the type it is given" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(92)
    # The vectorized body takes its compute type from the kernel entry, the
    # element type of every public call; the loads and the tails convert a
    # narrower storage type, so the body on Float16 or integer storage with a
    # wider compute type gives the bits of the body on converted copies.
    U, N = IB.UnitStride(), IB.NonUnitStride()
    for n in (1, 3, 8, 17, 33, 100), (T, F) in ((Float16, Float32), (Float16, Float64),
                                                 (Int8, Float64), (ComplexF16, Float32))
        R = real(T)
        x = R <: AbstractFloat ? test_randn(rng, T, n) : rand(rng, T, n)
        y = R <: AbstractFloat ? test_randn(rng, T, n) : rand(rng, T, n)
        C = T <: Complex ? Complex{F} : F
        flag = T <: Complex ? IB.ConjTrans() : IB.Trans()
        xw, yw = C.(x), C.(y)
        for (W, A) in ((4, 2), (8, 1), (16, 4))
            r = GC.@preserve x y IB.vdot(Val(W), Val(A), U, flag, C, IB.Contiguous(x),
                                         IB.Contiguous(y), n)
            @test r isa C && bits_equal(r, IB.vdot(Val(W), Val(A), U, flag, C, xw, yw, n))
            m = cld(n, 2)
            xs, ys = view(x, 1:2:n), view(y, n:-2:1)
            r = GC.@preserve x y IB.vdot(Val(W), Val(A), N, flag, C, IB.Strided(xs),
                                         IB.Strided(ys), m)
            @test bits_equal(r, IB.vdot(Val(W), Val(A), N, flag, C, C.(xs), C.(ys), m))
            if T <: Real && m >= 2W
                r = GC.@preserve x y IB.stride_two_dot(Val(W), Val(A), flag, C, IB.Strided(xs),
                                                       IB.Strided(ys), m)
                @test bits_equal(r, IB.vdot(Val(W), Val(A), N, flag, C, C.(xs), C.(ys), m))
            end
        end
    end
    # The element type is the compute type of every public call.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x, y = test_randn(rng, T, 40), test_randn(rng, T, 40)
        alg = IB.Vectorized{8,2}()
        @test bits_equal(IB.dotc(x, y, alg),
                         IB.vdot(Val(8), Val(2), U, T <: Complex ? IB.ConjTrans() : IB.Trans(),
                                 T, x, y, 40))
    end
end

@testitem "Vectorized: reductions follow their documented order" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    # Scalar models of the orders stated at the top of dot_vectorized.jl,
    # asum_vectorized.jl and nrm2_vectorized.jl, written with explicit fma on
    # components: full vector v (elements (v-1)W+1:vW) goes to accumulator
    # (v-1) mod U + 1, in increasing v, which covers the main loop and the
    # remainder vectors; the accumulators are summed by a tree that splits
    # into the first ceil(n/2) and the last floor(n/2), the lanes by halves
    # added lane by lane; the tail is summed serially from zero. Every
    # kernel must give the model's bits for every size up to 3 U W.
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(96)
    tree(v) = length(v) == 1 ? v[1] :
              tree(v[1:cld(length(v), 2)]) .+ tree(v[(cld(length(v), 2) + 1):end])
    halves(v) = length(v) == 1 ? v[1] :
                halves(v[1:(length(v) ÷ 2)] .+ v[(length(v) ÷ 2 + 1):end])
    # Lanes of element j: its value, or its real and imaginary parts.
    comps(a::Real) = (a,)
    comps(a::Complex) = reim(a)
    # The documented complex multiply-add s + a b, the real products first.
    function cfma(s, a, b)
        sr, si = reim(s)
        ar, ai = reim(a)
        br, bi = reim(b)
        return complex(fma(-ai, bi, fma(ar, br, sr)), fma(ai, br, fma(ar, bi, si)))
    end
    function dot_model(x, y, W, U, conj_x)
        n = length(x)
        T = eltype(x)
        R = real(T)
        op(a) = conj_x ? conj(a) : a
        nv = n ÷ W
        if T <: Real
            accs = [zeros(R, W) for _ in 1:U]
            for v in 1:nv, k in 1:W
                j = (v - 1) * W + k
                u = (v - 1) % U + 1
                accs[u][k] = fma(x[j], y[j], accs[u][k])
            end
            s = halves(tree(accs))
            t = zero(R)
            for j in (nv * W + 1):n
                t = fma(x[j], y[j], t)
            end
            return s + t
        end
        accs = [zeros(T, W) for _ in 1:U]
        for v in 1:nv, k in 1:W
            j = (v - 1) * W + k
            u = (v - 1) % U + 1
            accs[u][k] = cfma(accs[u][k], op(x[j]), y[j])
        end
        sre = halves(tree([real.(a) for a in accs]))
        sim = halves(tree([imag.(a) for a in accs]))
        t = zero(T)
        for j in (nv * W + 1):n
            t = cfma(t, op(x[j]), y[j])
        end
        return complex(sre, sim) + t
    end
    # The lanes of a vector of W elements hold their components; f maps a
    # component to its term, added with g(acc, term).
    function lane_model(x, W, U, f, g)
        n = length(x)
        R = real(eltype(x))
        L = W * length(comps(zero(eltype(x))))
        nv = n ÷ W
        accs = [zeros(R, L) for _ in 1:U]
        for v in 1:nv
            u = (v - 1) % U + 1
            lanes = collect(Iterators.flatten(comps.(x[((v - 1) * W + 1):(v * W)])))
            accs[u] = g.(accs[u], f.(lanes))
        end
        return accs, nv
    end
    function asum_model(x, W, U)
        accs, nv = lane_model(x, W, U, abs, +)
        t = zero(real(eltype(x)))
        for j in (nv * W + 1):length(x), c in comps(x[j])
            t += abs(c)
        end
        return halves(tree(accs)) + t
    end
    # nrm2 with medium components only: squares to the medium accumulators,
    # the elements after the full vectors to accumulator 1 as one vector
    # padded with zeros.
    function nrm2_model(x, W, U)
        eltype(x) <: Real && length(x) == 1 && return abs(x[1])
        accs, nv = lane_model(x, W, U, abs, (a, v) -> fma(v, v, a))
        rest = collect(Iterators.flatten(comps.(x[(nv * W + 1):end])))
        for (l, c) in enumerate(rest)
            accs[1][l] = fma(abs(c), abs(c), accs[1][l])
        end
        return sqrt(halves(tree(accs)))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        pairs = params(((IB.dotc, 2), (IB.asum, 1), (IB.nrm2, 1)), T)
        for (W, U) in [pairs; (2, 5); (4, 6)]
            alg = IB.Vectorized{W,U}()
            for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 1000)]
                n == 0 && continue
                x = test_randn(rng, T, n)
                y = test_randn(rng, T, n)
                @test bits_equal(IB.dotc(x, y, alg), dot_model(x, y, W, U, true))
                @test bits_equal(IB.dotu(x, y, alg), dot_model(x, y, W, U, false))
                @test bits_equal(IB.asum(x, alg), asum_model(x, W, U))
                @test bits_equal(IB.nrm2(x, alg), nrm2_model(x, W, U))
            end
        end
    end
end

@testitem "Vectorized: asum accuracy and iamax equal to the reference" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(93)
    worst = WorstRatios()
    kernels = ((IB.asum, 1), (IB.iamax, 1))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (W, U) in params(kernels, T)
        alg = IB.Vectorized{W,U}()
        # iamax takes iterations of U W elements and a last vector that ends at
        # n and can overlap elements already compared.
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 100 * U * W)]
            x = test_randn(rng, T, n)
            s = IB.asum(x, alg)
            exact = IB.asum(to_reference(x))
            D = IB.rounding_depth(IB.asum, alg, T, n)
            bound = product_bound(exact, D, 1, 0, T)
            @test record!(worst, (T, W, U), error_ratio(s, exact, bound)) <= 1
            n == 0 && continue
            # Ties in different lanes and accumulators, in the same lane of
            # consecutive iterations, and inside the overlap of the last vector.
            for p in unique(clamp.([n, 2, W + 1, U * W + 1, U * W + 2, 2 * U * W + 2,
                                    n - W + 1, n - W + 2], 1, n))
                x[p] = T(-9)
            end
            r = IB.iamax(x, IB.Reference())
            for (_, xv) in vector_variants(x)
                @test bits_equal(IB.asum(xv, alg), IB.asum(x, alg))
                @test IB.iamax(xv, alg) == r
            end
            x[rand(rng, 1:n)] = nan_value(T)
            @test IB.iamax(x, alg) == IB.iamax(x, IB.Reference())
        end
    end
    report(worst, "Vectorized asum")
end

@testitem "Vectorized: rot! equals the reference bit for bit" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(94)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.rot!, 2),), T)
        alg = IB.Vectorized{W,U}()
        sines = T <: Complex ? (real(T)(0.8), T(0.48 - 0.64im)) : (T(0.8),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)], s in sines
            x0 = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            ex, ey = IB.rot!(copy(x0), copy(y0), real(T)(0.6), s, IB.Reference())
            x, y = IB.rot!(copy(x0), copy(y0), real(T)(0.6), s, alg)
            @test bits_equal(x, ex) && bits_equal(y, ey)
            n == 0 && continue
            for ((_, xv), (_, yv)) in zip(vector_variants(x0), reverse(vector_variants(y0)))
                IB.rot!(xv, yv, real(T)(0.6), s, alg)
                @test bits_equal(collect(xv), ex) && bits_equal(collect(yv), ey)
            end
        end
    end
end

@testitem "Vectorized: nrm2 accuracy, magnitudes and layouts" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(95)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.nrm2, 1),), T)
        alg = IB.Vectorized{W,U}()
        R = real(T)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 3000)]
            x = test_randn(rng, T, n)
            # Some vectors hold components of every magnitude class, which take
            # the lane-wise path: large, small, subnormal and medium.
            if n >= 8 && isodd(n)
                for (p, v) in zip(rand(rng, 1:n, 4),
                                  (floatmax(R) / 2^8, floatmin(R), nextfloat(zero(R)),
                                   R(3)))
                    x[p] = T(v)
                end
            end
            r = IB.nrm2(x, alg)
            exact = IB.nrm2(to_reference(x))
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            μ = IB.underflow_weight(IB.nrm2, alg, T, n)
            @test record!(worst, (T, W, U),
                          error_ratio(r, exact, product_bound(exact, D, 1, μ, T))) <= 1
            for (_, xv) in vector_variants(x)
                @test bits_equal(IB.nrm2(xv, alg), r)
            end
        end
        # Uniform vectors of each magnitude class, long enough to use the
        # vectors, and a norm near the overflow threshold.
        n = 5 * U * W + 3
        for v in (floatmax(R) / 2^8, floatmin(R), nextfloat(zero(R)), sqrt(floatmin(R)),
                  one(R))
            x = fill(T(v), n)
            exact = IB.nrm2(to_reference(x))
            D = IB.rounding_depth(IB.nrm2, alg, T, n)
            @test error_ratio(IB.nrm2(x, alg), exact, product_bound(exact, D, 1, 1, T)) <= 1
        end
        @test isinf(IB.nrm2(fill(T(floatmax(R)), n), alg))
    end
    report(worst, "Vectorized nrm2")
end

@testitem "Vectorized: realigned loads of misaligned operands give the same bits, and allocation" tags = [:other, :allocation] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(70)
    # The real dot loads misaligned unit-stride operands of REALIGN_BYTES
    # and more from aligned vectors and shuffles: the lanes, and so the
    # bits, are those of the unaligned loads. Every lane offset, lengths on
    # both sides of the threshold, and lengths that end the realigned loop
    # in every block of the plain loop after it; complex operands, and asum,
    # keep the plain loads and give the same bits. A parent array need not
    # start at a multiple of the vector size, so some views are aligned and
    # take the plain loads, which the bits do not show.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.dotc, T)
        da = IB.default_algorithm(IB.asum, T)
        W, U = typeof(d).parameters
        base = IB.REALIGN_BYTES ÷ sizeof(T)
        lengths = [base - 1; base; [base + k for k in 1:(2U * W + 1)]; 3base + 7]
        for o in 1:(W - 1), n in lengths
            px = test_randn(rng, T, n + W)
            py = test_randn(rng, T, n + W)
            x = view(px, (1 + o):(n + o))
            y = view(py, (1 + o):(n + o))
            xc, yc = collect(x), collect(y)
            @test bits_equal(IB.dotc(x, y, d), IB.dotc(xc, yc, d))
            @test bits_equal(IB.dotu(x, y, d), IB.dotu(xc, yc, d))
            @test bits_equal(IB.asum(x, da), IB.asum(xc, da))
            # Operands at different offsets take the unaligned loads.
            yd = view(py, (2 + (o + 1) % W):(n + 1 + (o + 1) % W))
            @test bits_equal(IB.dotc(x, yd, d), IB.dotc(xc, collect(yd), d))
        end
    end
    for T in (Float64, Float32, ComplexF32)
        S = typeof(view(zeros(T, 4), 2:3))
        @test isempty(allocations(IB.dotc, S, S))
    end
    # Vectors wider than 64 bytes realign by the offset from a multiple of
    # 64 bytes: an operand 64 bytes past a multiple of their size takes the
    # plain loads, and one 8 bytes past it the realigned ones.
    @test IB.realign_unit(Val(32), Float64) == 64
    @test IB.realign_unit(Val(4), Float64) == 32
    @test IB.realign_unit(Val(16), Float32) == 64
    n = IB.REALIGN_BYTES ÷ sizeof(Float64)
    p = zeros(Float64, n + 64)
    GC.@preserve p begin
        base = mod(-Int(UInt(pointer(p)) ÷ sizeof(Float64)), 32)
        for (lanes, realigned) in ((8, false), (1, true), (9, true))
            x = view(p, (base + lanes + 1):(base + lanes + n))
            @test IB.takes_realigned(IB.UnitStride(), Val(32), Float64, x, x, n) == realigned
        end
    end
end

@testitem "Vectorized: depth, defaults and errors" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.Vectorized{8,4}()
    # n = 1000: 32 fmas per lane, 2 levels of accumulator tree, 3 of lane tree
    # and the final addition.
    @test IB.rounding_depth(IB.dotc, alg, Float64, 1000) == 38
    @test IB.rounding_depth(IB.dotc, alg, Float64, 5) == 8
    @test IB.rounding_depth(IB.dotc, IB.Vectorized{8,1}(), ComplexF64, 1000) == 2 * 125 + 4
    @test IB.rounding_depth(IB.dotc, IB.Vectorized{8,1}(), ComplexF64, 3) == 15
    @test IB.rounding_depth(IB.axpy!, alg, ComplexF64, 9) == 2
    @test IB.default_algorithm(IB.dotc, zeros(4), zeros(4)) === IB.Vectorized{8,4}()
    @test IB.default_algorithm(IB.dotu, zeros(ComplexF32, 4), zeros(ComplexF32, 4)) ===
          IB.Vectorized{16,1}()
    @test IB.default_algorithm(IB.dotc, zeros(ComplexF64, 4), zeros(ComplexF64, 4)) ===
          IB.Vectorized{8,2}()
    @test IB.default_algorithm(IB.axpy!, zeros(4), zeros(4)) === IB.Vectorized{8,2}()
    for f in (IB.copy!, IB.swap!, IB.axpby!)
        @test IB.loop_algorithm(IB.default_algorithm(f, zeros(Float32, 4),
                                                     zeros(Float32, 4))) ===
              IB.Vectorized{16,2}()
        @test IB.default_algorithm(f, zeros(4), zeros(Float32, 4)) === IB.Reference()
    end
    # copy! and fill! stream when their arrays hold 16 MiB together.
    @test IB.default_algorithm(IB.copy!, zeros(4), zeros(4)) ===
          IB.Streaming{8,2}(IB.DEFAULT_STREAMING_BYTES)
    @test IB.default_algorithm(IB.fill!, zeros(ComplexF32, 4)) ===
          IB.Streaming{16,2}(16 * 2^20)
    # The complex axpby! uses 32-byte vectors: its four scalar broadcasts
    # exceed the register budget at 64 bytes.
    @test IB.default_algorithm(IB.axpby!, zeros(ComplexF64, 4), zeros(ComplexF64, 4)) ===
          IB.Vectorized{4,2}()
    @test IB.default_algorithm(IB.axpby!, zeros(ComplexF32, 4), zeros(ComplexF32, 4)) ===
          IB.Vectorized{8,2}()
    @test IB.default_algorithm(IB.copy!, zeros(ComplexF64, 4), zeros(ComplexF64, 4)) ===
          IB.Streaming{8,2}(IB.DEFAULT_STREAMING_BYTES)
    @test IB.default_algorithm(IB.asum, zeros(4)) === IB.Vectorized{8,3}()
    # A complex asum reads 32-byte vectors of elements, 64 bytes of components.
    @test IB.default_algorithm(IB.asum, zeros(ComplexF32, 4)) === IB.Vectorized{8,3}()
    @test IB.default_algorithm(IB.iamax, zeros(Float32, 4)) === IB.Vectorized{16,4}()
    # The Float64 search loop also holds the vector of sums for NaN detection.
    @test IB.default_algorithm(IB.iamax, zeros(4)) === IB.Vectorized{8,3}()
    @test IB.default_algorithm(IB.iamax, zeros(ComplexF64, 4)) === IB.Vectorized{8,2}()
    @test IB.default_algorithm(IB.iamax, zeros(Int, 4)) === IB.Reference()
    @test IB.default_algorithm(IB.gemv!, zeros(4, 4), zeros(4), zeros(4)) ===
          IB.Vectorized{8,4}()
    @test IB.default_algorithm(IB.gemv!, zeros(ComplexF32, 4, 4), zeros(ComplexF32, 4),
                               zeros(ComplexF32, 4)) === IB.Vectorized{16,2}()
    @test IB.default_algorithm(IB.gemv!, zeros(4, 4), zeros(Float32, 4), zeros(4)) ===
          IB.Reference()
    for f in (IB.fill!, IB.scal!)
        @test IB.loop_algorithm(IB.default_algorithm(f, zeros(ComplexF64, 4))) ===
              IB.Vectorized{8,2}()
        @test IB.default_algorithm(f, zeros(Int, 4)) === IB.Reference()
    end
    @test IB.default_algorithm(IB.dotc, zeros(Float32, 4), zeros(4)) === IB.Reference()
    @test IB.default_algorithm(IB.dotc, big.(zeros(2)), big.(zeros(2))) === IB.Reference()
    @test_throws ArgumentError IB.Vectorized{3,1}()
    @test_throws ArgumentError IB.Vectorized{4,0}()
    # W, U and U W are bounded: a U W that overflowed let the main loop run
    # past the end of the arrays, U >= 21 made the reductions allocate, and a
    # reduction with U W = 4096 overflowed the stack of the code generator
    # under --check-bounds=yes.
    @test IB.Vectorized{64,4}() isa IB.Vectorized
    @test IB.Vectorized{16,16}() isa IB.Vectorized
    for (W, U) in ((128, 1), (8, 17), (32, 16), (64, 8), (256, 16), (2, typemax(Int)),
                   (2^40, 1))
        @test_throws ArgumentError IB.Vectorized{W,U}()
    end
    x = [1.0, 2.0, 3.0]
    y = zeros(3)
    IB.copy!(view(y, 1:1), view(x, 1:1), IB.Vectorized{16,16}())
    @test y == [1.0, 0.0, 0.0]
    # Lengths above typemax(Int) ÷ 2 are rejected before any loop; only a
    # lazy vector can be that long.
    r = range(0.0; step=1.0, length=typemax(Int) ÷ 2 + 1)
    for f in (x -> IB.dotc(x, x), IB.asum, IB.nrm2, IB.iamax)
        @test_throws ArgumentError f(r)
    end
    @test_throws ArgumentError IB.dotc(big.(ones(2)), big.(ones(2)), IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.axpy!(1.0, ones(Float32, 2), ones(2),
                                        IB.Vectorized{2,1}())
end

@testitem "Vectorized: default kernels allocate nothing" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        @test isempty(allocations(IB.dotc, V, V))
        @test isempty(allocations(IB.dotu, S, V))
        @test isempty(allocations(IB.axpy!, T, V, V))
        @test isempty(allocations(IB.axpy!, real(T), S, S))
    end
end

@testitem "Vectorized: the largest parameters compile and allocate nothing" tags = [:other, :allocation] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(41)
    # Construct complex samples from stable real streams; Random's complex
    # normal sampler is not part of StableRNGs' reproducibility guarantee.
    draw(::Type{T}, n) where {T<:Real} = randn(rng, T, n)
    draw(::Type{Complex{R}}, n) where {R} =
        complex.(randn(rng, R, n), randn(rng, R, n)) ./ sqrt(R(2))
    # The largest accepted widths and accumulator tuples must compile without
    # heap allocation. Cancellation cases require absolute product bounds.
    for T in (Float64, ComplexF64), alg in (IB.Vectorized{4,IB.MAX_UNROLL}(),
                                            IB.Vectorized{IB.MAX_VECTOR_LANES,4}())
        n = 3 * IB.MAX_ITERATION_LANES + 5
        a, b = draw(T, n ÷ 2), draw(T, n ÷ 2)
        cases = ((draw(T, n), draw(T, n)),
                 (vcat(a, a, zero(T)), vcat(b, -b, zero(T))))
        for (x, y) in cases
            xr, yr = to_reference(x), to_reference(y)
            for f in (IB.dotc, IB.dotu, IB.asum, IB.iamax, IB.nrm2)
                dot = f === IB.dotc || f === IB.dotu
                args = dot ? (x, y) : (x,)
                reference_args = dot ? (xr, yr) : (xr,)
                call() = f(args..., alg)
                computed = call()
                exact = f(reference_args..., IB.Reference())
                if f === IB.iamax
                    @test computed == exact
                else
                    scale = dot ? abs_dot(x, y) : exact
                    factor = dot ? complex_factor(T, 1, 0) : 1
                    depth = IB.rounding_depth(f, alg, T, length(x))
                    weight = IB.underflow_weight(f, alg, T, length(x))
                    bound = product_bound(scale, depth, factor, weight, T)
                    @test error_ratio(computed, exact, bound) <= 1
                end
                @test (@allocated call()) == 0
            end
        end
    end
end

@testitem "Vectorized: elementwise kernels with an aligned head equal the \
           reference" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(97)
    # From ELEMENTWISE_HEAD_BYTES of output on, a unit-stride output whose
    # first element is inside a cache line takes a head that aligns the
    # stores of the vectors after it. Views at every element offset into a parent
    # aligned to 64 bytes, at lengths around the threshold, must give the
    # reference kernels' bits.
    function placed(T, n, off)
        p = test_randn(rng, T, n + off + 64)
        q = off + 1 - Int(mod(UInt(pointer(p)) ÷ sizeof(T), 64 ÷ sizeof(T)))
        q = q < 1 ? q + 64 ÷ sizeof(T) : q
        return view(p, q:(q + n - 1))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        n0 = IB.ELEMENTWISE_HEAD_BYTES ÷ sizeof(T)
        n1 = IB.ALIGN_HEAD_BYTES ÷ sizeof(T)
        W = 64 ÷ sizeof(T)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        β = T <: Complex ? real(T)(-0.6) : T(-0.6)
        for n in (n0 - 1, n0, n0 + 1, n0 + W + 3, 3n0 + 5, n1 + 1), off in 0:(W - 1)
            x = placed(T, n, mod(off * 5, W))
            y = placed(T, n, off)
            x0, y0 = collect(x), collect(y)
            ref(f) = f(copy(x0), copy(y0))
            @test bits_equal(collect(IB.copy!(y, x)), x0)
            copyto!(y, y0)
            IB.swap!(x, y)
            @test bits_equal(collect(x), y0) && bits_equal(collect(y), x0)
            copyto!(x, x0); copyto!(y, y0)
            @test all(==(α), IB.fill!(y, α))
            copyto!(y, y0)
            @test bits_equal(collect(IB.scal!(α, y)), IB.scal!(α, copy(y0), IB.Reference()))
            copyto!(y, y0)
            @test bits_equal(collect(IB.axpy!(α, x, y)),
                             IB.axpy!(α, x0, copy(y0), IB.Reference()))
            for b in (β, zero(T))
                copyto!(y, iszero(b) ? nan_filled(T, n) : y0)
                @test bits_equal(collect(IB.axpby!(α, x, b, y)),
                                 IB.axpby!(α, x0, b,
                                           iszero(b) ? nan_filled(T, n) : copy(y0),
                                           IB.Reference()))
            end
            for s in (T <: Complex ? (real(T)(0.8), T(0.48, -0.64)) : (T(0.8),))
                copyto!(x, x0); copyto!(y, y0)
                IB.rot!(x, y, real(T)(0.6), s)
                ex, ey = IB.rot!(copy(x0), copy(y0), real(T)(0.6), s, IB.Reference())
                @test bits_equal(collect(x), ex) && bits_equal(collect(y), ey)
            end
            copyto!(x, x0); copyto!(y, y0)
        end
    end
    @test IB.align_head(IB.Vectorized{8,2}(), IB.UnitStride(),
                        IB.Contiguous{Float64}(Ptr{Float64}(UInt(64 * 100 + 8))), 1000) == 7
    @test IB.align_head(IB.Vectorized{8,2}(), IB.UnitStride(),
                        IB.Contiguous{Float64}(Ptr{Float64}(UInt(64 * 100 + 8))), 255) == 0
    @test IB.align_head(IB.Vectorized{8,2}(), IB.UnitStride(),
                        IB.Contiguous{Float64}(Ptr{Float64}(UInt(64 * 100 + 4))), 1000) == 0
    # The elementwise kernels pass ELEMENTWISE_HEAD_BYTES as the smallest size.
    p = Ptr{Float64}(UInt(64 * 100 + 8))
    k = IB.ELEMENTWISE_HEAD_BYTES ÷ 8
    @test IB.align_head(IB.Vectorized{8,2}(), IB.UnitStride(), IB.Contiguous{Float64}(p), k,
                        typemax(Int), IB.ELEMENTWISE_HEAD_BYTES) == 7
    @test IB.align_head(IB.Vectorized{8,2}(), IB.UnitStride(), IB.Contiguous{Float64}(p), k - 1,
                        typemax(Int), IB.ELEMENTWISE_HEAD_BYTES) == 0
    v = view(zeros(k + 8), 2:(k + 1))
    alg = IB.Vectorized{8,2}()
    @test IB.takes_head(alg, IB.UnitStride(), v, k) ==
          (UInt(pointer(v)) % UInt(64) != 0)
    @test !IB.takes_head(alg, IB.UnitStride(), v, k - 1)
end

@testitem "Vectorized: the elementwise steps compute in the type they are given" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs, SIMD
    const IB = InnerBLAS
    rng = StableRNG(93)
    # The step of each elementwise kernel takes its compute element type from
    # the kernel body, the element type of every public call; the loads and
    # the scalar step convert a narrower storage type, and the store rounds
    # once, so a step on Float16 storage with a Float32 compute type gives
    # the Float32 result rounded to Float16.
    U, N = IB.UnitStride(), IB.NonUnitStride()
    for T in (Float16, ComplexF16), w in (1, 2, 4, 8)
        C = T <: Complex ? ComplexF32 : Float32
        n = 2w + 3
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        xw, yw = C.(x), C.(y)
        α, β = C(0.75), C(-1.25)
        c, s = 0.6f0, T <: Complex ? C(0.8, -0.3) : C(0.8)
        # Unit stride at index 2, and a stride of 2 from index 1, one element
        # at a time for the strided layout (`element_loop`).
        for (lay, i, w2) in ((U, 2, w), (N, 1, 1))
            idx = lay === U ? (i:(i + w2 - 1)) : (1:2:(2w2 - 1))
            ax(v) = lay === U ? IB.Contiguous(v) : IB.Strided(view(v, 1:2:n))
            y1 = copy(y)
            GC.@preserve x y1 IB.axpy_step!(lay, Val(w2), C, α, ax(x), ax(y1), i)
            @test bits_equal(y1[idx], T.(IB.fma_axpy.(α, xw[idx], yw[idx]))) &&
                  bits_equal(y1[setdiff(1:n, idx)], y[setdiff(1:n, idx)])
            y1 = copy(y)
            GC.@preserve x y1 IB.axpby_step!(lay, Val(w2), C, α, ax(x), β, ax(y1), i)
            @test bits_equal(y1[idx], T.(IB.fma_axpy.(α, xw[idx], IB.scale.(β, yw[idx]))))
            y1 = copy(y)
            GC.@preserve x y1 IB.scale_step!(lay, Val(w2), C, α, ax(x), ax(y1), i)
            @test bits_equal(y1[idx], T.(IB.scale.(α, xw[idx])))
            x1, y1 = copy(x), copy(y)
            GC.@preserve x1 y1 IB.rot_step!(lay, Val(w2), C, c, s, ax(x1), ax(y1), i)
            @test bits_equal(x1[idx], T.(IB.fma_axpy.(s, yw[idx], IB.scale.(c, xw[idx]))))
            @test bits_equal(y1[idx], T.(IB.fma_axpy.(-conj(s), xw[idx], IB.scale.(c, yw[idx]))))
            y1 = copy(y)
            GC.@preserve x y1 IB.copy_step!(lay, Val(w2), C, ax(y1), ax(x), i)
            @test bits_equal(y1[idx], x[idx])
            x1, y1 = copy(x), copy(y)
            GC.@preserve x1 y1 IB.swap_step!(lay, Val(w2), C, ax(x1), ax(y1), i)
            @test bits_equal(x1[idx], y[idx]) && bits_equal(y1[idx], x[idx])
        end
    end
    # The raw loads with a compute type and the converting stores.
    for (T, C) in ((Float16, Float32), (ComplexF16, ComplexF32), (Int16, Float64)), w in (2, 4)
        x = T <: Complex ? ComplexF16.(randn(rng, ComplexF64, 2w + 1)) :
            T <: AbstractFloat ? test_randn(rng, T, 2w + 1) : rand(rng, T, 2w + 1)
        xs = view(x, 1:2:(2w + 1))
        v = IB.rget(U, Val(w), C, x, 2)
        @test v isa IB.raw_type(Val(w), C)
        @test Tuple(v) === Tuple(IB.rget(U, Val(w), C.(x), 2))
        @test Tuple(IB.rget(N, Val(w), C, xs, 1)) === Tuple(IB.rget(U, Val(w), C.(xs), 1))
        GC.@preserve x begin
            @test Tuple(IB.rget(N, Val(w), C, IB.Strided(xs), 1)) ===
                  Tuple(IB.rget(U, Val(w), C.(xs), 1))
        end
        # The store rounds to the element type of a floating-point array.
        if T <: AbstractFloat
            z = zeros(T, 2w + 1)
            v2 = v * IB.raw_type(Val(w), C)(C <: Complex ? 1.001f0 : 1.001)
            IB.rput!(U, z, 2, v2)
            zw = zeros(C, 2w + 1)
            IB.rput!(U, zw, 2, v2)
            @test bits_equal(z, T.(zw))
        end
    end
end

@testitem "Vectorized: the ger steps compute in the type they are given" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(94)
    # The steps of ger! take their compute element type from the kernel body,
    # the element type of every public call; on Float16 storage with a
    # Float32 compute type a step gives the Float32 update rounded once.
    U = IB.UnitStride()
    for T in (Float16, ComplexF16), w in (1, 2, 4)
        C = T <: Complex ? ComplexF32 : Float32
        m = 2w + 3
        x = test_randn(rng, T, m)
        y = test_randn(rng, T, 3)
        A = test_randn(rng, T, m, 3)
        α = C(0.75)
        xw, Aw = C.(x), C.(A)
        ts = ntuple(g -> IB.ger_scalar(C, Val(true), y[g]), 3)
        @test ts === ntuple(g -> conj(C(y[g])), 3)
        idx = 2:(w + 1)
        # One column, then a group of three columns at index 2.
        A1 = copy(A)
        GC.@preserve x A1 begin
            col = IB.Contiguous{T}(pointer(A1, 1))
            IB.ger_step!(U, U, Val(w), C, α, ts[1], IB.Contiguous(x), col, 2)
        end
        @test bits_equal(A1[idx, 1], T.(IB.fma_axpy.(α, IB.scale.(ts[1], xw[idx]), Aw[idx, 1])))
        @test bits_equal(A1[:, 2:3], A[:, 2:3]) && bits_equal(A1[setdiff(1:m, idx), 1],
                                                          A[setdiff(1:m, idx), 1])
        A1 = copy(A)
        GC.@preserve x A1 begin
            cols = ntuple(g -> IB.Contiguous{T}(pointer(A1, 1 + (g - 1) * m)), 3)
            IB.ger_group_step!(U, Val(w), C, α, ts, IB.Contiguous(x), cols, 2)
        end
        for g in 1:3
            @test bits_equal(A1[idx, g],
                             T.(IB.fma_axpy.(α, IB.scale.(ts[g], xw[idx]), Aw[idx, g])))
        end
        if w > 1
            A1 = copy(A)
            bs = map(t -> IB.scale_broadcasts(IB.raw_type(Val(w), C), t), ts)
            GC.@preserve x A1 begin
                cols = ntuple(g -> IB.Contiguous{T}(pointer(A1, 1 + (g - 1) * m)), 3)
                IB.ger_group_vector!(U, Val(w), C, α, bs, IB.Contiguous(x), cols, 2)
            end
            for g in 1:3
                @test bits_equal(A1[idx, g],
                                 T.(IB.fma_axpy.(α, IB.scale.(ts[g], xw[idx]), Aw[idx, g])))
            end
        end
    end
end

@testitem "Vectorized: the gemv loops compute in the type they are given" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(95)
    # The loops of gemv! take their compute element type from the kernel
    # body, the element type of every public call; on Float16 storage with
    # a Float32 compute type they give the Float32 reference result rounded
    # once into y, for the row blocks, the partial block, the column form
    # with its workspace and the transposed form.
    U = IB.UnitStride()
    R = IB.Reference()
    for T in (Float16, ComplexF16), (m, n) in ((9, 5), (21, 9), (35, 40))
        C = T <: Complex ? ComplexF32 : Float32
        A = test_randn(rng, T, m, n)
        x, y = test_randn(rng, T, n), test_randn(rng, T, m)
        α, β = C(0.75), C(-0.5)
        Aw, xw, yw = C.(A), C.(x), C.(y)
        a = GC.@preserve A IB.GemvMatrix(U, IB.ColumnAddress(A))
        for βs in (β, zero(C))
            ref = T.(IB.gemv!('N', α, Aw, xw, βs, copy(yw), R))
            y1 = copy(y)
            GC.@preserve A x y1 IB.gemv_n!(Val(4), Val(2), U, C, α, a, IB.Contiguous(x), βs,
                                           IB.Contiguous(y1), m, n)
            @test bits_equal(y1, ref)
            if m > 8
                y1 = copy(y)
                vectors, tail = divrem(m, 4)
                GC.@preserve A x y1 IB.gemv_n_rest!(Val(4), Val(min(vectors, 3)), U, C, α,
                                                    a, IB.Contiguous(x), βs,
                                                    IB.Contiguous(y1), 1, n,
                                                    min(vectors, 3), 0)
                @test bits_equal(y1[1:(4 * min(vectors, 3))], ref[1:(4 * min(vectors, 3))])
                if tail > 0
                    y1 = copy(y)
                    GC.@preserve A x y1 IB.gemv_n_partial!(Val(4), Val(1), U, C, α, a,
                                                           IB.Contiguous(x), βs,
                                                           IB.Contiguous(y1), 1, n, tail)
                    @test bits_equal(y1[1:(4 + tail)], ref[1:(4 + tail)])
                end
            end
            y1 = copy(y)
            acc = zeros(C, m)
            GC.@preserve A x y1 acc begin
                IB.gemv_n_columns!(Val(4), Val(2), U, C, α, a, IB.Contiguous(x),
                                   IB.Contiguous(acc), m, n, βs, IB.Contiguous(y1))
            end
            @test bits_equal(y1, ref)
            # The transposed forms, whose lane order is their own: the loops
            # on Float32 copies, rounded once. The stored matrix has m rows,
            # the length of x, and n columns.
            xt, yt = test_randn(rng, T, m), test_randn(rng, T, n)
            xtw, ytw = C.(xt), C.(yt)
            aw = GC.@preserve Aw IB.GemvMatrix(U, IB.ColumnAddress(Aw))
            for flag in (IB.Trans(), IB.ConjTrans())
                y1, y2 = copy(yt), copy(ytw)
                GC.@preserve A xt y1 IB.gemv_t!(Val(4), Val(2), U, C, flag, α, a,
                                                IB.Contiguous(xt), βs, IB.Contiguous(y1), m, n)
                GC.@preserve Aw xtw y2 IB.gemv_t!(Val(4), Val(2), U, C, flag, α, aw,
                                                  IB.Contiguous(xtw), βs, IB.Contiguous(y2),
                                                  m, n)
                @test bits_equal(y1, T.(y2))
            end
        end
    end
end

@testitem "Vectorized: the triangular column and dot forms take the compute type" tags = [:other] setup = [
    TestUtils, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(96)
    # The column forms of trsv! and trmv! and the dot form of trmv! take the
    # compute element type of the kernel body, the element type for every
    # public call, and give the bits of the public call. The column forms
    # store the partial sums of the later elements into x between the groups
    # of columns, so the widened algorithm runs them on a copy of x in the
    # compute type, and the column form of trsv! rounds each unknown to the
    # type its last argument names, here the element type.
    U = IB.UnitStride()
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 5, 13), uplo in ('U', 'L'),
        diag in ('U', 'N')
        A, x = triangular_operands(rng, T, uplo, diag, n)
        W, V = 4, IB.Vectorized{4,2}()
        forward, lower, unit = uplo == 'L', uplo == 'L', diag == 'U'
        x1 = copy(x)
        GC.@preserve A x1 IB.trsv_columns!(Val(W), Val(2), T, forward, unit, IB.ColumnAddress(A),
                                           IB.Contiguous(x1), n, T)
        @test bits_equal(x1, IB.trsv!(uplo, 'N', diag, A, copy(x), V))
        x1 = copy(x)
        GC.@preserve A x1 IB.trmv_columns!(Val(W), Val(2), T, lower, unit, IB.ColumnAddress(A),
                                           IB.Contiguous(x1), n)
        @test bits_equal(x1, IB.trmv!(uplo, 'N', diag, A, copy(x), V))
        # The dot forms take the triangle of op(A), the other one of A.
        for (flag, c) in ((IB.Trans(), 'T'), (IB.ConjTrans(), 'C'))
            x1 = copy(x)
            GC.@preserve A x1 IB.trmv_dots!(Val(W), Val(2), U, T, !lower, unit, flag,
                                            IB.ColumnAddress(A), IB.Contiguous(x1), n)
            @test bits_equal(x1, IB.trmv!(uplo, c, diag, A, copy(x), V))
        end
    end
end

@testitem "Vectorized: the reductions compute in the type they are given" tags = [:other] setup = [
    TestUtils, VectorizedCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(97)
    # The bodies of asum, iamax and nrm2 take their compute element type from
    # the kernel entry, the element type of every public call; on Float16
    # storage with a Float32 compute type they give the bits of the body on
    # converted copies, and the index of the first largest key in Float32.
    U, N = IB.UnitStride(), IB.NonUnitStride()
    for n in (1, 3, 8, 17, 33, 100, 600), T in (Float16, ComplexF16)
        C = T <: Complex ? ComplexF32 : Float32
        x = test_randn(rng, T, n)
        x[rand(rng, 1:n)] *= T(1e3)
        xw = C.(x)
        xs, m = view(x, 1:2:n), cld(n, 2)
        for (W, A) in ((4, 1), (8, 3))
            a = GC.@preserve x IB.vasum(Val(W), Val(A), U, C, IB.Contiguous(x), n)
            @test a isa Float32 && bits_equal(a, IB.vasum(Val(W), Val(A), U, C, xw, n))
            a = GC.@preserve x IB.vasum(Val(W), Val(A), N, C, IB.Strided(xs), m)
            @test bits_equal(a, IB.vasum(Val(W), Val(A), N, C, C.(xs), m))
            chunk = IB.iamax_chunk(Val(W), Val(A), Float32)
            for loop in (IB.viamax, IB.viamax_search)
                n >= W || continue
                k = GC.@preserve x loop(Val(W), Val(A), U, C, IB.Contiguous(x), n, chunk)
                @test k == loop(Val(W), Val(A), U, C, xw, n, chunk) == IB.iamax(xw)
                m >= W || continue
                k = GC.@preserve x loop(Val(W), Val(A), N, C, IB.Strided(xs), m, chunk)
                @test k == IB.iamax(C.(xs))
            end
            # The loops of nrm2 after the dispatch of short vectors.
            nrm2_loop(lay, v, k) = k < W && !(T <: Real && k == 1) ?
                IB.nrm2_short(Val(W), Val(A), lay, C, v, k) :
                IB.vnrm2(Val(W), Val(A), lay, C, v, k)
            r = GC.@preserve x nrm2_loop(U, IB.Contiguous(x), n)
            @test r isa Float32 && bits_equal(r, nrm2_loop(U, xw, n))
            r = GC.@preserve x nrm2_loop(N, IB.Strided(xs), m)
            @test bits_equal(r, nrm2_loop(N, C.(xs), m))
        end
    end
end

@testitem "Vectorized, Streaming and BySize: byte-based and keyword constructors" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64)
        @test IB.Vectorized(T; unroll=2) === IB.Vectorized{IB.default_width(T),2}()
        @test IB.Vectorized(T; bytes=32, unroll=4) === IB.Vectorized{IB.narrow_width(T),4}()
        @test IB.Streaming(T; unroll=2) ===
              IB.Streaming{IB.default_width(T),2}(IB.DEFAULT_STREAMING_BYTES)
        @test IB.Streaming(T; bytes=32, unroll=1, min_bytes=0) ===
              IB.Streaming{IB.narrow_width(T),1}(0)
    end
    @test_throws ArgumentError IB.Vectorized(Float64; bytes=12, unroll=1)
    @test_throws ArgumentError IB.Vectorized(Float64; bytes=0, unroll=1)
    @test_throws ArgumentError IB.Vectorized(Float64; bytes=24, unroll=1)
    @test_throws ArgumentError IB.Vectorized(Float64; unroll=0)
    @test_throws UndefKeywordError IB.Vectorized(Float64)
    d = IB.default_algorithm(IB.gemm!, Float64)
    t = IB.PackThreshold(1, 2, 3, 4)
    s = IB.TrsmThreshold(IB.PackThreshold(5, 6, 7, 8))
    @test IB.BySize(d.unpacked, d.packed; a_columns=d.a_columns, a_rows=d.a_rows, both=d.both,
                    trsm=d.trsm, trsm_transposed=d.trsm_transposed, rank_k=d.rank_k,
                    rank_k_transposed=d.rank_k_transposed, rank_k_small=d.rank_k_small,
                    strides=d.strides) === d
    @test IB.BySize(d.unpacked, d.packed; a_columns=t, a_rows=t, both=t) ===
          IB.BySize(d.unpacked, d.packed, t, t, t)
    @test IB.BySize(d.unpacked, d.packed; a_columns=t, a_rows=d.a_rows, both=t, trsm=s,
                    trsm_transposed=s) ===
          IB.BySize(d.unpacked, d.packed, t, d.a_rows, t, s, s)
    @test_throws UndefKeywordError IB.BySize(d.unpacked, d.packed; a_columns=t, a_rows=t)
end
