# Tests of the Vectorized kernels of level 1 (implementation plan, sections 3.1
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

@testitem "Vectorized: axpy! equals the reference bit for bit" setup = [
    TestUtils, VectorizedCases,
] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(90)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.axpy!, 2),), T)
        alg = IB.Vectorized{W,U}()
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)], α in scalars
            x = randn(rng, T, n)
            y0 = randn(rng, T, n)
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
           bit for bit" setup = [TestUtils, VectorizedCases] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(92)
    kernels = ((IB.copy!, 2), (IB.swap!, 2), (IB.fill!, 1), (IB.scal!, 1), (IB.axpby!, 2))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (W, U) in params(kernels, T)
        alg = IB.Vectorized{W,U}()
        scalars = T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)]
            x = randn(rng, T, n)
            y = randn(rng, T, n)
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

@testitem "Streaming: copy! and fill! equal the reference bit for bit" setup = [
    TestUtils,
    VectorizedCases,
] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(93)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for (W, U) in params(((IB.copy!, 2), (IB.fill!, 1)), T)
            # min_bytes = 0 streams every unit-stride output that can be
            # aligned, so that the head, the main loop and the tail of the
            # streamed loop run at every size and alignment.
            alg = IB.Streaming{W,U}(0)
            a = T <: Complex ? T(1.5, -2) : T(1.5)
            for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)]
                x = randn(rng, T, n)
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
    x = randn(rng, ComplexF64, 40)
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

@testitem "Vectorized: dot accuracy and layouts" setup = [TestUtils, VectorizedCases] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(91)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.dotc, 2),), T)
        alg = IB.Vectorized{W,U}()
        sizes = [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 2000)]
        for n in unique(sizes)
            x = randn(rng, T, n)
            y = randn(rng, T, n)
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

@testitem "Vectorized: reductions follow their documented order" setup = [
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
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(96)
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
                x = randn(rng, T, n)
                y = randn(rng, T, n)
                @test bits_equal(IB.dotc(x, y, alg), dot_model(x, y, W, U, true))
                @test bits_equal(IB.dotu(x, y, alg), dot_model(x, y, W, U, false))
                @test bits_equal(IB.asum(x, alg), asum_model(x, W, U))
                @test bits_equal(IB.nrm2(x, alg), nrm2_model(x, W, U))
            end
        end
    end
end

@testitem "Vectorized: asum accuracy and iamax equal to the reference" setup = [
    TestUtils, VectorizedCases,
] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(93)
    worst = WorstRatios()
    kernels = ((IB.asum, 1), (IB.iamax, 1))
    for T in (Float32, Float64, ComplexF32, ComplexF64), (W, U) in params(kernels, T)
        alg = IB.Vectorized{W,U}()
        # iamax takes iterations of U W elements and a last vector that ends at
        # n and can overlap elements already compared.
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 100 * U * W)]
            x = randn(rng, T, n)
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

@testitem "Vectorized: rot! equals the reference bit for bit" setup = [
    TestUtils, VectorizedCases,
] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(94)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.rot!, 2),), T)
        alg = IB.Vectorized{W,U}()
        sines = T <: Complex ? (real(T)(0.8), T(0.48 - 0.64im)) : (T(0.8),)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 500)], s in sines
            x0 = randn(rng, T, n)
            y0 = randn(rng, T, n)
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

@testitem "Vectorized: nrm2 accuracy, magnitudes and layouts" setup = [
    TestUtils, VectorizedCases,
] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(95)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in params(((IB.nrm2, 1),), T)
        alg = IB.Vectorized{W,U}()
        R = real(T)
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 3000)]
            x = randn(rng, T, n)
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

@testitem "Vectorized: realigned loads of misaligned operands give the same bits" setup = [
    TestUtils,
] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(70)
    # The real dot loads misaligned unit-stride operands of REALIGN_BYTES
    # and more from aligned vectors and shuffles: the lanes, and so the
    # bits, are those of the unaligned loads. Every lane offset, lengths on
    # both sides of the threshold, and lengths that end the realigned loop
    # in every block of the plain loop after it; complex operands, and asum,
    # keep the plain loads and give the same bits. A parent array need not
    # start at a multiple of the vector size, so some views are aligned and
    # take the plain loads, which the bits do not show.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))).parameters
        base = IB.REALIGN_BYTES ÷ sizeof(T)
        lengths = [base - 1; base; [base + k for k in 1:(2U * W + 1)]; 3base + 7]
        for o in 1:(W - 1), n in lengths
            px = randn(rng, T, n + W)
            py = randn(rng, T, n + W)
            x = view(px, (1 + o):(n + o))
            y = view(py, (1 + o):(n + o))
            xc, yc = collect(x), collect(y)
            @test bits_equal(IB.dotc(x, y), IB.dotc(xc, yc))
            @test bits_equal(IB.dotu(x, y), IB.dotu(xc, yc))
            @test bits_equal(IB.asum(x), IB.asum(xc))
            # Operands at different offsets take the unaligned loads.
            yd = view(py, (2 + (o + 1) % W):(n + 1 + (o + 1) % W))
            @test bits_equal(IB.dotc(x, yd), IB.dotc(xc, collect(yd)))
        end
    end
    # No allocation, and the realigned main loop of dot has no spills, also
    # with the 16 registers of AVX2.
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    for T in (Float64, Float32, ComplexF32)
        S = typeof(view(zeros(T, 4), 2:3))
        @test isempty(allocations(IB.dotc, S, S))
        T <: Real || continue
        W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1), zeros(T, 1))).parameters
        Rx = IB.Realigned{T,1}
        mktempdir() do dir
            loops = inspect_code(IB.vdot,
                                 (Val{W}, Val{U}, IB.UnitStride, IB.Trans, Rx, Rx, Int);
                                 name="dot_realigned", outdir=dir)
            main = argmax(l -> l.vector_fma, loops)
            @test main.vector_fma > 0 && main.stack == 0 && main.scalar_fp == 0
        end
    end
end

@testitem "Vectorized: depth, defaults and errors" setup = [TestUtils] begin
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

@testitem "Vectorized: default kernels vectorize and allocate nothing" setup = [
    TestUtils,
] begin
    using LinearAlgebra
    include(joinpath(@__DIR__, "..", "dev", "asm.jl"))
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        @test isempty(allocations(IB.dotc, V, V))
        @test isempty(allocations(IB.dotu, S, V))
        @test isempty(allocations(IB.axpy!, T, V, V))
        @test isempty(allocations(IB.axpy!, real(T), S, S))
    end
    # The groups of medium lanes of nrm2 over x, with their results reduced,
    # keeping the smallest values (`nonzero = Val(false)`) or the smallest
    # nonzero ones.
    function medium_group(nonzero::Val, ::Val{W}, ::Val{U}, x::Vector{T}) where {W,U,T}
        V = IB.raw_type(Val(W), T)
        tsml = V(IB.nrm2_constants(real(T))[1])
        ms, hi, lo, _ = IB.nrm2_medium_group(nonzero, Val(W), ntuple(_ -> zero(V), Val(U)),
                                             IB.UnitStride(), x, 1, length(x), tsml)
        return IB.hsum(IB.tree_sum(ms)) + IB.hmax(hi) + reduced(lo)
    end
    # Inlined, as the kernel's uses of `lo` are: a call would take `lo` by
    # reference, and Julia 1.12 then stores it to the stack in the loop.
    @inline reduced(lo::IB.Vec{<:Any,<:Integer}) = IB.hsum(lo)
    @inline reduced(lo::IB.Vec) = IB.hmin(lo)
    # The column form of gemv! on the addresses of its arrays.
    function column_form(::Val{W}, ::Val{U}, α, A::Matrix, x::Vector, y::Vector) where {W,U}
        lay = IB.UnitStride()
        m, n = size(A)
        GC.@preserve A x y IB.gemv_n_columns!(Val(W), Val(U), lay, α, IB.ColumnAddress(A),
                                              IB.Contiguous(x), IB.Contiguous(y), m, n)
        return nothing
    end
    # The rows of a group of columns of ger! on the addresses of its arrays.
    function ger_group_rows(alg, α, ts::NTuple{G,T}, x::Vector{T},
                            A::Matrix{T}) where {G,T}
        GC.@preserve x A begin
            a = IB.ColumnAddress(A)
            cols = ntuple(@inline(g -> IB.Contiguous{T}(pointer(a, 1, g))), Val(G))
            IB.ger_group_rows!(alg, α, ts, IB.Contiguous(x), cols, size(A, 1))
        end
        return nothing
    end
    # One column of ger! per pass, the form of long columns whose offsets
    # differ, on the addresses of its arrays.
    function ger_column(alg, α, t::T, x::Vector{T}, A::Matrix{T}) where {T}
        GC.@preserve x A IB.ger_column!(alg, IB.UnitStride(), α, t, IB.Contiguous(x),
                                        IB.Contiguous(A), size(A, 1))
        return nothing
    end
    # The main loops of the defaults on unit-stride vectors: vector FMAs, no
    # scalar arithmetic, and no register spills. The main loop is the
    # innermost loop with the most instructions of the kind `key`. A failure
    # prints the loop with the CPU name, so that the listing of a CI runner
    # can be read from its log.
    # `stack` is the number of stack accesses that the loop may have: the
    # defaults that the records of `doc/measurements/` chose over the
    # register budget keep a few with the 16 registers of AVX2 and the
    # 128-bit registers of NEON, and the records show them faster still.
    function main_loop_ok(loops, key, name, dir; stack::Int=0)
        main = argmax(l -> getproperty(l, key), loops)
        ok = getproperty(main, key) > 0 && main.scalar_fp == 0 && main.stack <= stack
        if !ok
            listing = split(read(joinpath(dir, "$name.s"), String), '\n')
            println("$name on $(Sys.CPU_NAME): $main\n", join(listing[main.lines], '\n'))
        end
        return ok
    end
    mktempdir() do dir
        for T in (Float64, ComplexF64)
            flag = T <: Complex ? IB.ConjTrans : IB.Trans
            W, U = typeof(IB.default_algorithm(IB.dotc, zeros(T, 1),
                                               zeros(T, 1))).parameters
            # Every kernel takes the length as its last argument.
            loops = inspect_code(IB.vdot, (Val{W}, Val{U}, IB.UnitStride, flag, Vector{T},
                                           Vector{T}, Int); name="dot", outdir=dir)
            # The ComplexF64 default, two complex accumulators, keeps 2 stack
            # accesses with AVX2 code (zdot_tuning_skylake-avx512_20261001).
            @test main_loop_ok(loops, :vector_fma, "dot", dir;
                               stack=T === ComplexF64 ? 2 : 0)
            alg = IB.default_algorithm(IB.axpy!, zeros(T, 1), zeros(T, 1))
            loops = inspect_code(IB.axpy_kernel!, (typeof(alg), IB.UnitStride, T, Vector{T},
                                                   Vector{T}, Int); name="axpy", outdir=dir)
            @test main_loop_ok(loops, :vector_fma, "axpy", dir)
            # The reductions asum and iamax: vector loads, no scalar arithmetic.
            # iamax runs its loop over vectors with U = 1 for short vectors and
            # its search loop with the default U for longer ones.
            for (f, g, extra, u1) in ((IB.asum, IB.vasum, (), false),
                                      (IB.iamax, IB.viamax, (Int,), true),
                                      (IB.iamax, IB.viamax_search, (Int,), false))
                W, U = typeof(IB.default_algorithm(f, zeros(T, 1))).parameters
                U = u1 ? 1 : U
                name = string(nameof(g))
                loops = inspect_code(g, (Val{W}, Val{U}, IB.UnitStride, Vector{T}, Int,
                                         extra...); name, outdir=dir)
                @test main_loop_ok(loops, :vector_load, name, dir)
            end
            # The main loop of nrm2 is the loop of groups of medium lanes. The
            # loop that classifies every vector runs only for groups with a
            # small, large or not finite component, and is not checked: with
            # the 16 vector registers of AVX2 it keeps some values on the stack.
            # The group is inspected inlined into a caller, as in the kernel;
            # returned from a function of its own, its accumulators would be
            # stored to the return value in the loop.
            W, U = typeof(IB.default_algorithm(IB.nrm2, zeros(T, 1))).parameters
            for nonzero in (Val{false}, Val{true})
                loops = inspect_code(medium_group, (nonzero, Val{W}, Val{U}, Vector{T});
                                     name="nrm2", outdir=dir)
                # LLVM spills three stack accesses for the minimum-value
                # group and five for the nonzero group on the M1, including
                # on the base revision. The vector FMAs remain in the loop.
                stack = Sys.CPU_NAME == "apple-m1" ?
                        (nonzero === Val{true} ? 5 : 3) : 0
                @test main_loop_ok(loops, :vector_fma, "nrm2", dir; stack)
            end
            alg_rot = IB.default_algorithm(IB.rot!, zeros(T, 1), zeros(T, 1))
            for s in (real(T)(0.5), T(0.5))
                loops = inspect_code(IB.rot_kernel!,
                                     (typeof(alg_rot), IB.UnitStride, real(T), typeof(s),
                                      Vector{T}, Vector{T}, Int);
                                     name="rot", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "rot", dir)
            end
            # The kernels without arithmetic: vector loads and stores only.
            # The defaults of copy! and fill! are Streaming, whose main loop
            # uses non-temporal stores; it calls the Vectorized kernel for
            # outputs that it does not stream.
            stream = IB.default_algorithm(IB.copy!, zeros(T, 1), zeros(T, 1))
            @test stream isa IB.Streaming
            alg = IB.loop_algorithm(stream)
            for (f, args) in ((IB.copy_kernel!, (Vector{T}, Vector{T})),
                              (IB.swap_kernel!, (Vector{T}, Vector{T})),
                              (IB.fill_kernel!, (T, Vector{T})))
                name = string(nameof(f))
                loops = inspect_code(f, (typeof(alg), IB.UnitStride, args..., Int); name,
                                     outdir=dir)
                @test main_loop_ok(loops, :vector_store, name, dir)
                f === IB.swap_kernel! && continue
                loops = inspect_code(f, (typeof(stream), IB.UnitStride, args..., Int); name,
                                     outdir=dir)
                @test main_loop_ok(loops, :stream_store, name, dir)
            end
            # gemv!: the blocks and the column form of 'N' and the groups of
            # 'T', inlined into the kernel, where the addresses are values;
            # the column form, chosen by the size at run time, through a
            # caller that makes the addresses, as the kernel does.
            alg_gemv = IB.default_algorithm(IB.gemv!, zeros(T, 1, 1), zeros(T, 1),
                                            zeros(T, 1))
            W, U = typeof(alg_gemv).parameters
            for α in (real(T)(0.5), T(0.5)), flag in (IB.NoTrans, IB.Trans)
                loops = inspect_code(IB.gemv_kernel!,
                                     (typeof(alg_gemv), IB.UnitStride, flag, typeof(α),
                                      Matrix{T}, Vector{T}, typeof(α), Vector{T}, Int, Int,
                                      Nothing); name="gemv", outdir=dir)
                # The complex 'T' form with two columns per group keeps up to
                # 6 stack accesses with AVX2 code (m1_open_items_20261002).
                stack = T <: Complex && flag === IB.Trans ? 6 : 0
                @test main_loop_ok(loops, :vector_fma, "gemv", dir; stack)
                loops = inspect_code(column_form, (Val{W}, Val{U}, typeof(α), Matrix{T},
                                                   Vector{T}, Vector{T});
                                     name="gemv_columns", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemv_columns", dir)
            end
            # ger!: the loop over the rows of a group of columns and the loop
            # down one column, each through a caller that makes the addresses,
            # as the kernel does. In the kernel, the loop over groups of
            # columns shorter than a vector has more FMAs with 512-bit vectors
            # than the loop over rows. That loop is not checked: it runs the
            # narrower steps of each group, the last one scalar, and with
            # 512-bit vectors it reloads column addresses from the stack.
            alg_ger = IB.default_algorithm(IB.ger!, zeros(T, 1), zeros(T, 1),
                                           zeros(T, 1, 1))
            G = IB.ger_group(T)
            for α in (real(T)(0.5), T(0.5))
                loops = inspect_code(ger_group_rows,
                                     (typeof(alg_ger), typeof(α), NTuple{G,T}, Vector{T},
                                      Matrix{T}); name="ger", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "ger", dir)
                loops = inspect_code(ger_column,
                                     (typeof(alg_ger), typeof(α), T, Vector{T}, Matrix{T});
                                     name="ger_column", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "ger_column", dir)
            end
            # The register tile of the matrix product with 384 bytes of
            # accumulators, the register budget: R = 1 vector of 64 bytes of
            # elements by NR = 6 columns, for a complex type 32-byte vectors
            # of parts, with B by rows and by columns, and for a complex type
            # the plain form and the form with both conjugations and swapped
            # factors. Larger tiles need more than the 16 registers of AVX2
            # and are not checked.
            tile = IB.RegisterTile{64 ÷ sizeof(T),1,6,1}
            S = T <: Real ? T : IB.ScalarParts{real(T)}
            forms = T <: Real ? (IB.TileProduct{false,false,false},) :
                    (IB.TileProduct{false,false,false}, IB.TileProduct{true,true,true})
            for B in (IB.RowPanel{T,1}, IB.ColumnPanel{T}), form in forms
                loops = inspect_code(IB.gemm_tile!,
                                     (tile, form, Int, S, IB.ColumnPanel{T}, B, S,
                                      IB.ColumnPanel{T}); name="gemm_tile", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemm_tile", dir)
            end
            # The complex tile of the packed driver: A packed with separate
            # parts, B packed by rows, the plain form.
            if T <: Complex
                loops = inspect_code(IB.gemm_tile!,
                                     (tile, forms[1], Int, S, IB.SplitPanel{real(T)},
                                      IB.RowPanel{T,1}, S, IB.ColumnPanel{T});
                                     name="gemm_tile_split", outdir=dir)
                @test main_loop_ok(loops, :vector_fma, "gemm_tile_split", dir)
            end
            # axpby! has its own default width.
            alg_axpby = IB.default_algorithm(IB.axpby!, zeros(T, 1), zeros(T, 1))
            for α in (real(T)(0.5), T(0.5))
                loops = inspect_code(IB.scal_kernel!,
                                     (typeof(alg), IB.UnitStride, typeof(α), Vector{T},
                                      Int); name="scal", outdir=dir)
                @test main_loop_ok(loops, :vector_store, "scal", dir)
                for β in (real(T)(0.5), T(0.5))
                    loops = inspect_code(IB.axpby_kernel!,
                                         (typeof(alg_axpby), IB.UnitStride, typeof(α),
                                          Vector{T}, typeof(β), Vector{T}, Int);
                                         name="axpby", outdir=dir)
                    @test main_loop_ok(loops, :vector_fma, "axpby", dir)
                end
            end
        end
    end
end

@testitem "Vectorized: the largest parameters compile and allocate nothing" setup = [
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
           reference" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(97)
    # From ALIGN_HEAD_BYTES of output on, a unit-stride output whose first
    # element is inside a cache line takes a head that aligns the stores of
    # the vectors after it. Views at every element offset into a parent
    # aligned to 64 bytes, at lengths around the threshold, must give the
    # reference kernels' bits.
    function placed(T, n, off)
        p = randn(rng, T, n + off + 64)
        q = off + 1 - Int(mod(UInt(pointer(p)) ÷ sizeof(T), 64 ÷ sizeof(T)))
        q = q < 1 ? q + 64 ÷ sizeof(T) : q
        return view(p, q:(q + n - 1))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        n0 = IB.ALIGN_HEAD_BYTES ÷ sizeof(T)
        W = 64 ÷ sizeof(T)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        β = T <: Complex ? real(T)(-0.6) : T(-0.6)
        for n in (n0 - 1, n0, n0 + 1, n0 + W + 3, 3n0 + 5), off in 0:(W - 1)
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
end
