# Tests of the cross-basis product `gemm3!`: the bits of its two calls of
# `gemm!` in each order, accuracy against a higher precision with the depth
# of the composition, the order query, the quick paths, the errors and
# allocation.

@testitem "gemm3!: the bits of two calls of gemm!, and accuracy" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4801)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, p, q, n) in ((1, 1, 1, 1), (5, 7, 3, 4), (40, 9, 30, 17), (9, 60, 5, 40))

        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        d = IB.default_algorithm(IB.gemm!, T)
        for tv in flags, tu in flags, order in ('L', 'R'), alg in (IB.Reference(), d)
            V = tv == 'N' ? test_randn(rng, T, m, p) : test_randn(rng, T, p, m)
            U = tu == 'N' ? test_randn(rng, T, q, n) : test_randn(rng, T, n, q)
            A, C0 = test_randn(rng, T, p, q), test_randn(rng, T, m, n)
            α, β = T(0.5), T(-0.25)
            ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, m, p, q, n, alg))
            got = IB.gemm3!(order, tv, tu, α, V, A, U, β, copy(C0), ws, alg)
            inner = zeros(UInt8, length(ws))
            if order == 'L'
                Y = IB.gemm!(tv, 'N', 1, V, A, 0, zeros(T, m, q), inner, alg)
                expected = IB.gemm!('N', tu, α, Y, U, β, copy(C0), inner, alg)
            else
                Y = IB.gemm!('N', tu, 1, A, U, 0, zeros(T, p, n), inner, alg)
                expected = IB.gemm!(tv, 'N', α, V, Y, β, copy(C0), inner, alg)
            end
            @test bits_equal(got, expected)
            op(X, t) = t == 'N' ? X : t == 'T' ? transpose(X) : adjoint(X)
            Vb, Ab, Ub = op(to_reference(V), tv), to_reference(A), op(to_reference(U), tu)
            exact = α .* (Vb * Ab * Ub) .+ β .* to_reference(C0)
            S = abs(α) .* (abs.(Vb) * abs.(Ab) * abs.(Ub)) .+ abs(β) .* abs.(to_reference(C0))
            D = IB.rounding_depth(IB.gemm3!, alg, T, order, m, p, q, n)
            bound = product_bound(S, D, complex_factor(T, α, β), 2(p + q) + 4, T)
            @test record!(worst, (T, order), error_ratio(got, exact, bound .+ (bound .== 0))) <=
                  1
        end
    end
    report(worst, "gemm3!")
end

@testitem "gemm3!: scaling depth with empty inner dimensions" tags = [:products] begin
    const IB = InnerBLAS
    x = nextfloat(1.0)
    for order in ('L', 'R'), (p, q) in ((0, 1), (1, 0), (0, 0))
        alg = IB.Reference()
        ws = zeros(UInt8, IB.gemm3_workspace_size(Float64, order, 1, p, q, 1, alg))
        C = IB.gemm3!(order, 'N', 'N', 1, zeros(1, p), zeros(p, q), zeros(q, 1),
                      x, fill(x, 1, 1), ws, alg)
        @test only(C) == x * x
        @test BigFloat(only(C)) != BigFloat(x)^2
        for a in (alg, IB.Fast(), IB.Widened{Float64}(alg))
            @test IB.rounding_depth(IB.gemm3!, a, Float64, order, 1, p, q, 1) == 1
            @test IB.rounding_depth(IB.gemm3!, a, ComplexF64, order, 1, p, q, 1) == 2
            @test IB.rounding_depth(IB.gemm3!, a, Float64, order, 0, p, q, 1) == 0
            @test IB.rounding_depth(IB.gemm3!, a, Float64, order, 1, p, q, 0) == 0
        end
    end
    @test_throws ArgumentError IB.rounding_depth(IB.gemm3!, IB.Reference(), Float64,
                                                  'L', 0, IB.MAX_DEPTH_DIM + 1, 1, 1)
end

@testitem "gemm3!: order, quick paths, errors and allocation" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    @test IB.gemm3_order(100, 10, 10, 1) == 'R'
    @test IB.gemm3_order(1, 10, 10, 100) == 'L'
    @test IB.gemm3_order(10, 10, 100, 100) == 'L'
    for k in ((Int64(1) << 42) - 1, Int64(1) << 44, UInt128(1) << 100, big(1) << 160)
        for dims in ((2k, k, k, k), (k, k, k, 2k), (k, k, k, k), (k, 0, k, k))
            m, p, q, n = big.(dims)
            left = m*p*q + m*q*n
            right = p*q*n + m*p*n
            @test IB.gemm3_order(dims...) == (left <= right ? 'L' : 'R')
        end
    end
    @test_throws ArgumentError IB.gemm3_order(-1, 1, 1, 1)
    for T in (Float64, ComplexF32)
        V, A, U, C = ones(T, 4, 3), ones(T, 3, 2), ones(T, 2, 5), ones(T, 4, 5)
        ws = zeros(UInt8, max(IB.gemm3_workspace_size(T, 'L', 4, 3, 2, 5),
                              IB.gemm3_workspace_size(T, 'R', 4, 3, 2, 5)))
        @test IB.gemm3!('L', 'N', 'N', 1, V, A, U, 0, fill(T(NaN), 4, 5), ws) == fill(T(6), 4, 5)
        @test IB.gemm3!('R', 'N', 'N', 1, V, A, U, 0, fill(T(NaN), 4, 5), ws) == fill(T(6), 4, 5)
        @test IB.gemm3!('L', 'N', 'N', 0, fill(T(NaN), 4, 3), fill(T(NaN), 3, 2),
                        fill(T(NaN), 2, 5), 2, copy(C), ws) == 2 .* C
        @test IB.gemm3!('R', 'N', 'N', 1, zeros(T, 4, 0), zeros(T, 0, 2), U, 3, copy(C), ws) ==
              3 .* C
        Cc = copy(C)
        @test_throws ArgumentError IB.gemm3!('X', 'N', 'N', 1, V, A, U, 1, Cc, ws)
        @test_throws DimensionMismatch IB.gemm3!('L', 'N', 'N', 1, V, ones(T, 2, 2), U, 1, Cc, ws)
        @test_throws ArgumentError IB.gemm3!('L', 'N', 'N', 1, V, A, U, 1, Cc,
                                             zeros(UInt8, IB.gemm3_workspace_size(T, 'L', 4, 3,
                                                                                  2, 5) - 1))
        @test_throws ArgumentError IB.gemm3!('L', 'N', 'N', 1, V, A, U, 1, Cc, ws,
                                             IB.Vectorized{4,2}())
        @test Cc == C
        M, W = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.gemm3!, Char, Char, Char, T, M, M, M, T, M, W))
    end
    @test_throws ArgumentError IB.gemm3_workspace_size(Float64, 'X', 1, 1, 1, 1)
    @test_throws ArgumentError IB.gemm3_workspace_size(Float64, 'L', 1, -1, 1, 1)
end

@testitem "gemm3!: lazy middle operand in both product orders" tags = [:products, :allocation] begin
    using Random
    const IB = InnerBLAS
    function check(rng, A, order, alg)
        T = eltype(A)
        p, q = size(A)
        m, n = 5, 19
        V, U = randn(rng, T, p, m), randn(rng, T, n, q)
        initial = randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, m, p, q, n, alg))
        for β in (zero(T), T(0.25))
            C = iszero(β) ? fill(T(NaN), m, n) : copy(initial)
            expected = IB.gemm3!(order, 'C', 'T', one(T), V, Matrix(A), U, β, copy(C), ws, alg)
            @test IB.gemm3!(order, 'C', 'T', one(T), V, A, U, β, C, ws, alg) === C
            @test isequal(C, expected)
            @test (@allocated IB.gemm3!(order, 'C', 'T', one(T), V, A, U, β, C, ws, alg)) == 0
        end
    end
    rng = Xoshiro(2171)
    for T in (Float64, ComplexF64)
        # A rectangular slice detects a swapped inner dimension.
        P = randn(rng, T, 25, 24, 2)
        L = view(P, :, :, 2)
        for order in ('L', 'R'), op in (transpose, adjoint)
            check(rng, op(L), order, IB.Fast())
        end
    end
end
