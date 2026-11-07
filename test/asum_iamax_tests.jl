# Tests of `asum` and `iamax` with the Reference algorithm and the default
# algorithm. `iamax` is exact, so every result is compared exactly.

@testitem "asum: accuracy" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(100)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        dflt = IB.default_algorithm(IB.asum, zeros(T, 1))
        W, U = typeof(dflt).parameters
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 4, 200, 5000)]
            x = test_randn(rng, T, n)
            exact = IB.asum(to_reference(x))
            for alg in (IB.Reference(), dflt)
                s = IB.asum(x, alg)
                @test s isa real(T)
                D = IB.rounding_depth(IB.asum, alg, T, n)
                μ = IB.underflow_weight(IB.asum, alg, T, n)
                bound = product_bound(exact, D, 1, μ, T)
                @test record!(worst, (T, nameof(typeof(alg))),
                              error_ratio(s, exact, bound)) <= 1
            end
            # OpenBLAS adds the m nonnegative terms in an unknown order, so each
            # passes through at most m - 1 additions: D' = m, and the bound is
            # relative with K = 1 (doc/design.md, section 1; the harness
            # adapter in bench/backends.jl states the same depth).
            library = BLAS.asum(x)
            D = IB.rounding_depth(IB.asum, dflt, T, n)
            m = T <: Complex ? 2n : n
            bound = (gamma_bound(D, T) + gamma_bound(m, T)) * exact
            ratio = error_ratio(IB.asum(x), to_reference(library), bound)
            @test record!(worst, (T, :BLAS), ratio) <= 1
        end
    end
    report(worst, "asum")
end

@testitem "asum: layouts, exceptional values and generic types" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(101)
    for T in (Float32, ComplexF64)
        x = test_randn(rng, T, 57)
        for alg in (IB.Reference(), IB.default_algorithm(IB.asum, x))
            s = IB.asum(x, alg)
            for (_, xv) in vector_variants(x)
                @test bits_equal(IB.asum(xv, alg), s)
            end
            @test bits_equal(IB.asum(x, alg), s)
            for y in exceptional_copies(x)
                expected = any(isnan, reinterpret(real(T), y)) ? :nan : :posinf
                @test value_class(IB.asum(y, alg)) == expected
            end
            # A sum beyond the largest finite value overflows to Inf.
            @test IB.asum(fill(T(floatmax(real(T))), 3), alg) == Inf
        end
    end
    # The reference evaluation: (s + |re|) + |im| per element. Adding the
    # parts of the second element first would give 1 + 2^-52 instead.
    x = [complex(1.0, 0.0), complex(2.0^-53, 2.0^-53)]
    @test bits_equal(IB.asum(x, IB.Reference()), 1.0)
    @test IB.asum(x, IB.Reference()) != 1.0 + 2.0^-52
    @test IB.asum(big.([1.5, -2.5])) == 4
    @test IB.asum([-3, 4]) === 7
    @test IB.asum(Float32[]) === 0.0f0
    @test IB.asum(ComplexF64[]) === 0.0
end

@testitem "iamax: first index of the largest key" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(102)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        dflt = IB.default_algorithm(IB.iamax, zeros(T, 1))
        W, U = typeof(dflt).parameters
        # Every length up to three iterations of the vectorized search, whose
        # last vector ends at n and overlaps the one before it, and longer
        # random lengths.
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 6, 200, 40 * U * W)]
            n == 0 && continue
            x = test_randn(rng, T, n)
            r = IB.iamax(x, IB.Reference())
            @test IB.iamax(x) == r
            @test BLAS.iamax(x) == r
            # Repeated maxima at chosen positions: the first one wins.
            for positions in ([n], [1, n], [cld(n, 2), n], unique([2, W + 2, 2W + 1, n]))
                all(<=(n), positions) || continue
                y = copy(x)
                for p in positions
                    y[p] = T(p % 2 == 0 ? 9 : -9)
                end
                @test IB.iamax(y, IB.Reference()) == minimum(positions)
                @test IB.iamax(y) == minimum(positions)
            end
        end
    end
end

@testitem "iamax: NaN, Inf, ties of complex keys, layouts" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(103)
    for T in (Float32, ComplexF64)
        dflt = IB.default_algorithm(IB.iamax, zeros(T, 1))
        W, U = typeof(dflt).parameters
        n = 70 * U * W + 5
        x = test_randn(rng, T, n)
        for alg in (IB.Reference(), dflt)
            # The first NaN key wins, before and after larger finite keys and Inf.
            for (nanpos, bigpos) in ((5, 3), (3, 5), (n, 1), (40 * U * W + 1, 2), (7, n))
                y = copy(x)
                y[bigpos] = T(Inf)
                y[nanpos] = T(NaN)
                y[end - 1] = T(NaN)
                @test IB.iamax(y, alg) == min(nanpos, n - 1)
            end
            y = copy(x)
            y[17] = T(-Inf)
            y[33] = T(Inf)
            @test IB.iamax(y, alg) == 17
            @test IB.iamax(T[NaN], alg) == 1
            @test IB.iamax(zeros(T, 9), alg) == 1
            for (_, xv) in vector_variants(x)
                @test IB.iamax(xv, alg) == IB.iamax(x, IB.Reference())
            end
        end
        if T <: Complex
            # |re| + |im| ties: 3 + 4i and 5 + 2i have the key 7; the modulus
            # would pick the second.
            y = zeros(T, 20)
            y[4] = 3 + 4im
            y[12] = 5 + 2im
            @test IB.iamax(y) == 4 && IB.iamax(y, IB.Reference()) == 4
            # Keys that overflow to Inf are equal.
            y[15] = complex(floatmax(Float64), floatmax(Float64))
            y[18] = complex(Inf, 0)
            @test IB.iamax(y) == 15 && IB.iamax(y, IB.Reference()) == 15
        end
    end
    @test IB.iamax(Float64[]) == 0
    @test IB.iamax(big.([1.0, -3.0, 3.0])) == 2
    @test IB.iamax([2, -5, 5]) == 2
end

@testitem "iamax: chunks of the vectorized search" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(105)
    # The vectorized search takes chunks of at most 2^31 elements for 32-bit
    # parts, so that the lanes can count iterations in Int32. Short chunks
    # combine the same way: the first of equal maxima and the first NaN win
    # across chunk boundaries, and the last chunk takes the remaining elements.
    @test IB.iamax_chunk(Val(16), Val(1), Float32) == 16 * ((typemax(Int32) - 32) ÷ 16)
    @test IB.iamax_chunk(Val(8), Val(1), Float64) == 8 * ((typemax(Int) - 16) ÷ 8)
    # Both loops: over vectors with accumulators, and the search loop, with
    # unsigned maxima for 32-bit and floating-point maxima for 64-bit parts,
    # in both forms of the maxima (`IAMAX_FORM`).
    for loop in (IB.viamax, IB.viamax_search), T in (Float32, Float64, ComplexF64),
        (W, U) in ((4, 1), (2, 3)), chunks in (1, 2, 5), form in (Val(:select), Val(:maximum))
        step = U * W
        chunk = chunks * step
        for n in [step:(4 * chunk + 2 * step); random_sizes(rng, 3, 10 * chunk, 30 * chunk)]
            x = test_randn(rng, T, n)
            call(x) = loop(Val(W), Val(U), IB.UnitStride(), eltype(x), x, n, chunk, form)
            @test call(x) == IB.iamax(x, IB.Reference())
            # Ties at the last element of a chunk and the first of the next, in
            # either order of size, and inside the last vector.
            for (p, q) in ((chunk, chunk + 1), (chunk + 1, chunk), (n - 1, n), (1, n))
                (p <= n && q <= n) || continue
                y = copy(x)
                y[p] = T(9)
                y[q] = T(-9)
                @test call(y) == IB.iamax(y, IB.Reference()) == min(p, q)
                y[q] = T(10)
                @test call(y) == q
            end
            # A NaN in a later chunk after a larger key, and in two chunks.
            y = copy(x)
            y[1] = T(Inf)
            y[n] = T(NaN)
            @test call(y) == n
            n > chunk && (y[chunk + 1] = T(NaN); @test call(y) == chunk + 1)
        end
    end
end

@testitem "iamax: the search loop at every short size and layout" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(106)
    # The search loop runs from iamax_search_length on; called directly it is
    # checked at every size up to 3 U W + W + 3, including those with fewer
    # than W elements, on every layout, in both forms of the maxima.
    function search(xv, W, U, form)
        n = length(xv)
        lay = IB.layout(xv)
        chunk = IB.iamax_chunk(Val(W), Val(U), real(eltype(xv)))
        T = eltype(xv)
        lay isa IB.NonUnitStride ||
            return IB.viamax_search(Val(W), Val(U), lay, T, xv, n, chunk, form)
        return GC.@preserve xv IB.viamax_search(Val(W), Val(U), lay, T, IB.Strided(xv), n,
                                                chunk, form)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W0 = IB.default_width(T)
        Wd, Ud = typeof(IB.default_algorithm(IB.iamax, zeros(T, 1))).parameters
        for (W, U) in unique(((Wd, Ud), (W0, T <: Complex ? 2 : 4), (4, 2), (2, 3), (8, 1)))
            for n in 1:(3U * W + W + 3)
                xs = [test_randn(rng, T, n), T.(1:n), T.(n:-1:1), zeros(T, n),
                      fill(T(-0.0), n), fill(T(-3), n)]
                y = test_randn(rng, T, n)
                for p in unique(rand(rng, 1:n, min(n, 3)))
                    y[p] = T(-100)
                end
                push!(xs, y)
                y = test_randn(rng, T, n)
                y[rand(rng, 1:n)] = T(Inf)
                y[rand(rng, 1:n)] = nan_value(T)
                push!(xs, y)
                for x in xs
                    ref = IB.iamax(x, IB.Reference())
                    for (_, xv) in vector_variants(x), form in (Val(:select), Val(:maximum))
                        @test search(xv, W, U, form) == ref
                    end
                end
            end
        end
    end
    # Through the entry point, at lengths that take the search loop, with
    # subnormal keys under flush-to-zero, which the unsigned maxima of 32-bit
    # parts order and the comparisons of the scan treat as zero.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        n = IB.iamax_search_length(T) + 37
        @test IB.iamax(T.(1:n)) == n && IB.iamax(T.(n:-1:1)) == 1
        R = real(T)
        x = T.(floatmin(R) .* rand(rng, n) ./ 4)
        x[n ÷ 2] = T(2floatmin(R))
        y = T.(floatmin(R) .* rand(rng, n) ./ 4)
        old = get_zero_subnormals()
        set_zero_subnormals(true) || continue
        try
            @test IB.iamax(x) == IB.iamax(x, IB.Reference())
            @test IB.iamax(y) == IB.iamax(y, IB.Reference())
        finally
            set_zero_subnormals(old)
        end
    end
end

@testitem "iamax: both forms of the maxima agree" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(108)
    # The form of the maxima is chosen by the architecture at compile time:
    # NaN-propagating maxima on AArch64, selects elsewhere. Both run here, at
    # the default parameters of every type, from length 0 to three search
    # iterations past the search threshold and at larger lengths, with NaN,
    # Inf, ties, negative zeros and complex keys that tie with different
    # parts, through both loops on every layout.
    @test IB.IAMAX_FORM === (Sys.ARCH === :aarch64 ? Val(:maximum) : Val(:select))
    function run(xv, form)
        n = length(xv)
        T = eltype(xv)
        W, U = typeof(IB.default_algorithm(IB.iamax, zeros(T, 1))).parameters
        lay = IB.layout(xv)
        y = lay isa IB.NonUnitStride ? IB.Strided(xv) : xv
        GC.@preserve xv begin
            if n < IB.iamax_search_length(T)
                return IB.viamax(Val(W), Val(1), lay, T, y, n,
                                 IB.iamax_chunk(Val(W), Val(1), real(T)), form)
            end
            return IB.viamax_search(Val(W), Val(U), lay, T, y, n,
                                    IB.iamax_chunk(Val(W), Val(U), real(T)), form)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.iamax, zeros(T, 1))).parameters
        L = IB.iamax_search_length(T)
        sizes = [0:(3U * W); random_sizes(rng, 4, 3U * W, L - 1); L:(L + 3U * W);
                 random_sizes(rng, 4, L, 4L)]
        for n in sizes
            xs = [test_randn(rng, T, n), fill(T(-0.0), n), fill(T(2), n)]
            if n > 0
                y = test_randn(rng, T, n)
                y[rand(rng, 1:n)] = nan_value(T)
                y[rand(rng, 1:n)] = T(Inf)
                push!(xs, y)
                y = test_randn(rng, T, n)
                y[rand(rng, 1:n)] = T(-Inf)
                push!(xs, y)
                y = test_randn(rng, T, n)
                p, q = rand(rng, 1:n), rand(rng, 1:n)
                y[p] = T(-5)
                y[q] = T <: Complex ? T(complex(-2, 3)) : T(5)
                push!(xs, y)
                y = zeros(T, n)
                y[rand(rng, 1:n)] = T(-0.0)
                y[rand(rng, 1:n)] = T <: Complex ? T(complex(-0.0, nextfloat(0.0))) :
                                    T(nextfloat(0.0))
                push!(xs, y)
            end
            for x in xs
                ref = IB.iamax(x, IB.Reference())
                for (_, xv) in vector_variants(x)
                    @test run(xv, Val(:select)) == ref
                    @test run(xv, Val(:maximum)) == ref
                end
            end
        end
    end
end

@testitem "iamax: two overlapping vectors below one iteration" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(107)
    # Fewer than U W elements take two overlapping vectors of 4, 8 or 16
    # elements for w < n <= 2w and w < W (iamax_short): every such length, with
    # the largest key in each vector, in both, on ties and at NaN and Inf,
    # called directly with U vectors per iteration and through the entry point.
    function short(xv, W, U, form)
        n = length(xv)
        lay = IB.layout(xv)
        chunk = IB.iamax_chunk(Val(W), Val(U), real(eltype(xv)))
        T = eltype(xv)
        lay isa IB.NonUnitStride ||
            return IB.viamax(Val(W), Val(U), lay, T, xv, n, chunk, form)
        return GC.@preserve xv IB.viamax(Val(W), Val(U), lay, T, IB.Strided(xv), n, chunk,
                                         form)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (W, U) in ((32, 1), (16, 1), (8, 1), (8, 2), (4, 4))

        alg = IB.Vectorized{W,U}()
        for n in 1:(U * W - 1)
            xs = [test_randn(rng, T, n), T.(1:n), T.(n:-1:1), zeros(T, n), fill(T(-0.0), n),
                  fill(T(-3), n)]
            for p in 1:n
                y = test_randn(rng, T, n)
                y[p] = T(-100)
                push!(xs, y)
            end
            for (a, b) in ((1, n), (n, 1), (n ÷ 2 + 1, n ÷ 2 + 1), (2, n - 1))
                y = test_randn(rng, T, n)
                y[clamp(a, 1, n)] = T(Inf)
                y[clamp(b, 1, n)] = nan_value(T)
                push!(xs, y)
                y = test_randn(rng, T, n)
                y[clamp(a, 1, n)] = T(7)
                y[clamp(b, 1, n)] = T(-7)
                push!(xs, y)
            end
            for x in xs
                ref = IB.iamax(x, IB.Reference())
                for (_, xv) in vector_variants(x)
                    @test short(xv, W, U, Val(:select)) == ref
                    @test short(xv, W, U, Val(:maximum)) == ref
                    @test IB.iamax(xv, alg) == ref
                end
            end
        end
    end
end

@testitem "asum, iamax: errors, allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    v = view(zeros(4), Base.IdentityUnitRange(2:3))
    @test_throws ArgumentError IB.asum(v)
    @test_throws ArgumentError IB.iamax(v)
    @test_throws ArgumentError IB.asum(big.(ones(2)), IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.iamax([1, 2], IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.asum(BigFloat[], IB.Vectorized{2,1}())
    @test_throws ArgumentError IB.iamax(Int[], IB.Vectorized{2,1}())
    @test IB.asum(Float32[], IB.Vectorized{2,1}()) === 0.0f0
    @test IB.iamax(Float32[], IB.Vectorized{2,1}()) == 0
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        for A in (V, S)
            @test isempty(allocations(IB.asum, A))
            @test isempty(allocations(IB.iamax, A))
        end
        @test isempty(allocations(IB.asum, Vector{Int}, IB.Reference))
    end
    x = randn(StableRNG(104), 3000)
    @test concurrent_results_match(_ -> IB.asum(x), () -> nothing, (x,))
    @test concurrent_results_match(_ -> IB.iamax(x), () -> nothing, (x,))
    alg = IB.Vectorized{8,3}()
    # n = 1000: 42 additions per lane, 2 levels of accumulator tree, 3 of lane
    # tree and the final addition.
    @test IB.rounding_depth(IB.asum, alg, Float64, 1000) == 48
    @test IB.rounding_depth(IB.asum, alg, Float64, 5) == 8
    @test IB.rounding_depth(IB.asum, IB.Vectorized{8,1}(), ComplexF64, 1000) == 125 + 5
    @test IB.rounding_depth(IB.asum, IB.Vectorized{8,1}(), ComplexF64, 3) == 15
    @test IB.rounding_depth(IB.asum, IB.Reference(), ComplexF64, 7) == 14
    @test IB.underflow_weight(IB.asum, alg, Float64, 7) == 0
end
