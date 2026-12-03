@testitem "Widened Fast dot: selection, accuracy and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, BFloat16s
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    for T in (Float16, BFloat16, Float32, Float64, ComplexF16, ComplexF32, ComplexF64),
        F in (Float32, Float64), n in ((0:193)..., 257), f in (IB.dot, IB.dotc, IB.dotu)
        alg = IB.Widened{F}(IB.Fast())
        S = promote_type(F, T)
        x, y = T.(randn(rng, n)), T.(randn(rng, n))
        T <: Complex && (x .+= T(im) .* T.(randn(rng, n)))
        inner = T === BFloat16 && F === Float64 ? IB.Reference() : IB.default_algorithm(f, S)
        concrete = T <: Complex && S === T ? alg.inner : IB.Widened{F}(inner)
        for (a, b) in ((x, y), (view(x, 1:2:n), view(y, 1:2:n)))
            got = f(a, b, alg)
            @test got isa S
            @test isequal(got, f(a, b, concrete))
            @test IB.rounding_depth(f, alg, T, length(a)) >=
                  IB.rounding_depth(f, concrete, S, length(a))
            @test IB.underflow_weight(f, alg, T, length(a)) >=
                  IB.underflow_weight(f, concrete, S, length(a))
        end
        @test IB.storage_roundings(f, alg, n) == 0
    end
    for f in (IB.dot, IB.dotc, IB.dotu)
        alg = IB.Widened{Float64}(IB.Fast())
        x, y = Float16[1, 2, 3], Float32[4, 5, 6]
        @test f(x, y, alg) === f(x, y, IB.Widened{Float64}(IB.Reference()))
        @test f(Int[1, 2], Int[3, 4], alg) === 11.0
        @test_throws DimensionMismatch f(x, y[1:2], alg)
        @test_throws ArgumentError f(["x"], ["y"], alg)
        @test_throws ArgumentError f(Real[1], Real[2], alg)
        @test isnan(f(Float16[NaN], Float16[1], alg))
        for T in (Float16, ComplexF16, Float32, Float64)
            @test isempty(allocations(f, Vector{T}, Vector{T}, typeof(alg)))
        end
    end
end

@testitem "Enzyme rules: widened Fast dot precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, ForwardDiff, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    for f in (IB.dot, IB.dotc, IB.dotu),
        alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        x, y = Float32[1, 1, 1], Float32[1e8, 1, -1e8]
        # The middle term survives in Float64 and is lost in Float32.
        @test only(autodiff(Forward, f, Duplicated(x, ones(Float32, 3)),
                            Const(y), Const(alg))) == 1.0
        dx, dy = zeros(Float32, 3), zeros(Float32, 3)
        autodiff(Reverse, f, Active, Duplicated(x, dx), Duplicated(y, dy), Const(alg))
        @test dx == y
        @test dy == x
        # Finite differences use well-scaled operands; cancellation is checked
        # analytically above instead of relaxing their tolerance.
        a, b = [1.0, 2.0, 3.0], [4.0, 5.0, 6.0]
        test_forward(f, Duplicated, (a, Duplicated), (b, Duplicated), (alg, Const); rng)
        test_reverse(f, Active, (a, Duplicated), (b, Duplicated), (alg, Const); rng)
        @test ForwardDiff.gradient(v -> f(v, Float64.(y), alg), Float64.(x)) == Float64.(y)
    end
end

@testitem "unchanged precision uses native Fast for vector reductions and symmetric products" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6131)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        native = IB.Fast()
        alg = IB.Widened{real(T)}(native)
        x = randn(rng, T, 1023)
        for f in (IB.asum, IB.nrm2)
            @test f(x, alg) === f(x, native)
            @test IB.rounding_depth(f, alg, T, length(x)) >= IB.rounding_depth(f, native, T, length(x))
            @test IB.underflow_weight(f, alg, T, length(x)) >= IB.underflow_weight(f, native, T, length(x))
            @test isempty(allocations(f, typeof(x), typeof(alg)))
        end
        n = 67
        A = randn(rng, T, n, n)
        v = x[1:n]
        y = zeros(T, n)
        bytes = IB.symv_workspace_size(T, n, alg)
        @test bytes == IB.symv_workspace_size(T, n, native)
        for f in (IB.symv!, IB.hemv!)
            @test IB.rounding_depth(f, alg, T, n) >= IB.rounding_depth(f, native, T, n)
            ws = zeros(UInt8, bytes)
            for beta in (0, 1)
                # Keep the output address fixed across Fast calls.
                fill!(y, 1)
                f('U', 1, A, v, beta, y, native)
                expected = copy(y)
                fill!(y, 1)
                @test isequal(f('U', 1, A, v, beta, y, alg), expected)
                fill!(y, 1)
                f('U', 1, A, v, beta, y, ws, native)
                expected = copy(y)
                fill!(y, 1)
                @test isequal(f('U', 1, A, v, beta, y, ws, alg), expected)
            end
            # A workspace shorter than the query is rejected, as for native Fast.
            if bytes > 0
                short = zeros(UInt8, bytes - 1)
                @test_throws ArgumentError f('U', 1, A, v, 1, y, short, native)
                @test_throws ArgumentError f('U', 1, A, v, 1, y, short, alg)
            end
        end
    end
end

@testitem "unchanged precision uses native Fast for symmetric and rank-k products" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6132)
    # The call with `alg` after the call with `native` on the same arrays,
    # so that both run at the same addresses.
    function same_bits(call!, C, native, alg)
        C0 = copy(C)
        call!(native)
        expected = copy(C)
        copyto!(C, C0)
        call!(alg)
        return isequal(C, expected)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        native = IB.Fast()
        alg = IB.Widened{real(T)}(native)
        a, b = T(0.75), T(-0.5)
        for (n, k) in ((7, 5), (40, 33), (96, 70))
            S = randn(rng, T, n, n)
            B = randn(rng, T, n, k)
            C = randn(rng, T, n, k)
            X = randn(rng, T, n, k)
            Y = randn(rng, T, n, k)
            D = randn(rng, T, n, n)
            bytes = IB.symm_workspace_size(T, 'L', n, k, alg)
            @test bytes >= IB.symm_workspace_size(T, 'L', n, k, native)
            @test IB.symm_workspace_size(T, alg) >= IB.symm_workspace_size(T, native)
            ws = zeros(UInt8, bytes)
            for f in (IB.symm!, IB.hemm!), uplo in ('U', 'L')
                @test same_bits(p -> f('L', uplo, a, S, B, b, C, p), C, native, alg)
                @test same_bits(p -> f('L', uplo, a, S, B, b, C, ws, p), C, native, alg)
            end
            rank = max(IB.syrk_workspace_size(T, n, k, alg), IB.gemmt_workspace_size(T, n, k, alg))
            @test IB.syrk_workspace_size(T, n, k, alg) >= IB.syrk_workspace_size(T, n, k, native)
            @test IB.gemmt_workspace_size(T, n, k, alg) >= IB.gemmt_workspace_size(T, n, k, native)
            @test IB.syrk_workspace_size(T, alg) >= IB.syrk_workspace_size(T, native)
            @test IB.gemmt_workspace_size(T, alg) >= IB.gemmt_workspace_size(T, native)
            wr = zeros(UInt8, rank)
            for uplo in ('U', 'L')
                @test same_bits(p -> IB.syrk!(uplo, 'N', a, X, b, D, p), D, native, alg)
                @test same_bits(p -> IB.syrk!(uplo, 'N', a, X, b, D, wr, p), D, native, alg)
                @test same_bits(p -> IB.herk!(uplo, 'N', 0.75, X, -0.5, D, p), D, native, alg)
                @test same_bits(p -> IB.herk!(uplo, 'N', 0.75, X, -0.5, D, wr, p), D, native,
                                alg)
                @test same_bits(p -> IB.syr2k!(uplo, 'N', a, X, Y, b, D, p), D, native, alg)
                @test same_bits(p -> IB.syr2k!(uplo, 'N', a, X, Y, b, D, wr, p), D, native, alg)
                @test same_bits(p -> IB.her2k!(uplo, 'N', a, X, Y, -0.5, D, wr, p), D, native,
                                alg)
                @test same_bits(p -> IB.gemmt!(uplo, 'N', 'T', a, X, Y, b, D, p), D, native, alg)
                @test same_bits(p -> IB.gemmt!(uplo, 'N', 'T', a, X, Y, b, D, wr, p), D, native,
                                alg)
            end
        end
        M = Matrix{T}
        @test isempty(allocations(IB.symm!, Char, Char, T, M, M, T, M, Vector{UInt8}, typeof(alg)))
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M, Vector{UInt8}, typeof(alg)))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, T, M, M, T, M, Vector{UInt8},
                                  typeof(alg)))
    end
    # Arrays of two types keep the widened tiles.
    A = randn(rng, Float32, 12, 12)
    B = randn(rng, Float64, 12, 5)
    C = zeros(Float64, 12, 5)
    alg = IB.Widened{Float64}(IB.Fast())
    IB.symm!('L', 'U', 1, A, B, 0, C, alg)
    R = zeros(Float64, 12, 5)
    IB.symm!('L', 'U', 1, A, B, 0, R, IB.Widened{Float64}(IB.Reference()))
    @test isapprox(C, R; rtol=1e-12)
end
