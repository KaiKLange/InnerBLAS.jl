@testitem "Fast GEMM: selection, layouts and contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261029)
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = IB.gemm!(deepcopy(operands)..., IB.Reference())
        out = IB.gemm!(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        (m, n, k) in ((0, 3, 4), (3, 0, 4), (3, 4, 0),
                      ((i, 7, i + 1) for i in 1:49)..., (65, 67, 257)),
        ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
        A = randn(rng, T, ta == 'N' ? (m, k) : (k, m))
        B = randn(rng, T, tb == 'N' ? (k, n) : (n, k))
        C = fill(T(NaN), m, n)
        compare_call(ta, tb, 0.7, A, B, 0, C)
        @test IB.gemm_workspace_size(T, m, n, k, IB.Fast()) <=
              IB.gemm_workspace_size(T, IB.Fast())
        # The query without an algorithm sizes both calls.
        bytes = IB.gemm_workspace_size(T, m, n, k)
        @test IB.gemm_workspace_size(T, m, n, k, IB.Fast()) <= bytes <=
              IB.gemm_workspace_size(T)
        compare_call(ta, tb, 0.7, A, B, 0, C, zeros(UInt8, bytes))
    end
    for T in (Float64, ComplexF64)
        A, B, C = randn(rng, T, 9, 7), randn(rng, T, 9, 5), randn(rng, T, 7, 5)
        compare_call(0.7, adjoint(A), B, 0.2, C)
        strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
        ws = zeros(UInt8, IB.gemm_workspace_size(T))
        compare_call('C', 'N', 0.7, strided(A), strided(B), 0.2, strided(C), ws)
        compare_call('N', 'T', 0.7, strided(C), strided(B), 0.2, strided(copy(transpose(A))))
    end
    # Every dot consists of 257 exact unit products. Every partial sum and
    # the final result are exactly representable in Float16.
    exact = zeros(Float16, 65, 67)
    IB.gemm!('N', 'N', 1, ones(Float16, 65, 257), ones(Float16, 257, 67), 0, exact, IB.Fast())
    @test all(==(Float16(257)), exact)
    # The type-only workspace query is enforced for the mixed reference path too.
    # The minimum of unprofiled Fast is that of the default tile; its query
    # also covers the wide tile on x86-64.
    m, n, k = 65, 67, 257
    A, B, C = ones(Float32, m, k), ones(k, n), zeros(m, n)
    bytes = IB.gemm_workspace_size(Float64, m, n, k, IB.Fast(IB.gemm_profile(Float64, :default)))
    @test IB.gemm_workspace_size(Float64, m, n, k, IB.Fast()) >= bytes > 0
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, B, 0, C,
                                       zeros(UInt8, bytes - 1), IB.Fast())
    @test iszero(C)
    compare_call('N', 'N', 1, A, B, 0, C, zeros(UInt8, bytes))
    # Arrays of one BLAS type check the workspace once, before any write, for
    # the default tiles and for a profile.
    for T in (Float32, ComplexF64), alg in (IB.Fast(), IB.Fast(IB.gemm_profile(T, :avx512)))
        X, Y, Z = ones(T, m, k), ones(T, k, n), zeros(T, m, n)
        least = alg isa IB.Fast{Nothing} ? IB.Fast(IB.gemm_profile(T, :default)) : alg
        bytes = IB.gemm_workspace_size(T, m, n, k, least)
        @test IB.gemm_workspace_size(T, m, n, k, alg) >= bytes > 0
        @test_throws ArgumentError IB.gemm!('N', 'N', 1, X, Y, 0, Z,
                                           zeros(UInt8, bytes - 1), alg)
        @test iszero(Z)
        @test_throws DimensionMismatch IB.gemm!('N', 'N', 1, X, Y, 0, zeros(T, 2, 2),
                                               zeros(UInt8, bytes), alg)
    end
    for T in (Int, BigFloat)
        compare_call('N', 'N', 1, ones(T, 3, 4), ones(T, 4, 2), 0, zeros(T, 3, 2))
    end
    compare_call('N', 'N', 0, fill(NaN, 3, 4), fill(NaN, 4, 2), 0, fill(NaN, 3, 2))
    @test_throws ArgumentError IB.gemm!('X', 'N', 1, A, B, 0, C, IB.Fast())
    @test_throws DimensionMismatch IB.gemm!('N', 'N', 1, A, B, 0, zeros(2, 2), IB.Fast())
    @test_throws ArgumentError IB.gemm!('N', 'N', 1im, A, B, 0, C, IB.Fast())
    @test_throws ArgumentError IB.gemm_workspace_size(Float64, -1, 2, 3, IB.Fast())
end

@testitem "Fast GEMM: output threshold" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    @test !IB.gemm_dots(IB.Fast(gemm_dots_max=typemax(Int)), IB.Trans(), IB.NoTrans(),
                       Float64, typemax(Int), 1, 256)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n, k) in ((7, 5, 256), (16, 16, 257), (17, 16, 257),
                      (16, 17, 257), (17, 23, 513), (32, 32, 1024)),
        ta in ('T', 'C'), maximum in (0, 16, 31, IB.GEMM_DOTS_OUTPUT), beta in (0, -0.3)
        alg = IB.Fast(gemm_dots_max=maximum)
        A, B = test_randn(rng, T, k, m), test_randn(rng, T, k, n)
        C = iszero(beta) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        dots = m <= maximum && n <= maximum
        @test IB.gemm_dots(alg, IB.op_flag(ta, T), IB.NoTrans(), T, m, n, k) == dots
        selected = dots ? IB.default_gemv(T) : IB.default_algorithm(IB.gemm!, A, B, C)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        for w in ((), (ws,))
            @test bits_equal(IB.gemm!(ta, 'N', 0.7, A, B, beta, copy(C), w..., alg),
                             IB.gemm!(ta, 'N', 0.7, A, B, beta, copy(C), w..., selected))
        end
    end
    # With op(A) = A: one row, within the maximum.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n, k) in ((1, 1, 256), (2, 5, 257), (1, 0, 256), (1, 17, 300), (1, 33, 256),
                      (1, 8, 256), (3, 3, 300), (1, 32, 255), (1, 300, 16), (1, 300, 15),
                      (1, 40, 8192)),
        maximum in (0, 1, 16, IB.GEMM_DOTS_OUTPUT), beta in (0, -0.3)
        alg = IB.Fast(gemm_dots_max=maximum)
        A, B = test_randn(rng, T, m, k), test_randn(rng, T, k, n)
        C = iszero(beta) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        dots = k >= IB.GEMM_DOTS_ROW.inner && m == 1 && m <= maximum &&
               (n <= maximum || n * k * sizeof(T) <= IB.GEMM_DOTS_ROW.bytes)
        ta = 'N'
        @test IB.gemm_dots(alg, IB.op_flag(ta, T), IB.NoTrans(), T, m, n, k) == dots
        selected = dots ? IB.default_gemv(T) : IB.default_algorithm(IB.gemm!, A, B, C)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        for w in ((), (ws,))
            @test bits_equal(IB.gemm!(ta, 'N', 0.7, A, B, beta, copy(C), w..., alg),
                             IB.gemm!(ta, 'N', 0.7, A, B, beta, copy(C), w..., selected))
        end
    end
end

@testitem "Fast GEMM: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for (m, n, k) in ((0, 2, 3), (3, 4, 0), (7, 9, 11), (65, 67, 257))
            for alg in (IB.default_algorithm(IB.gemm!, T), IB.Reference())
                @test IB.rounding_depth(IB.gemm!, IB.Fast(), T, m, n, k) >=
                      IB.rounding_depth(IB.gemm!, alg, T, m, n, k)
                @test IB.underflow_weight(IB.gemm!, IB.Fast(), T, 0.7, m, n, k) >=
                      IB.underflow_weight(IB.gemm!, alg, T, 0.7, m, n, k)
            end
        end
        A = ones(T, 7, 7)
        # Without a workspace Fast can take the workspace of the task.
        @test isempty(allocations(IB.gemm!, Char, Char, Int, typeof(A), typeof(A),
                                 Int, typeof(A), Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast GEMM: inner products for small outputs with long inner dimensions" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(20261104)
    k0, o = IB.GEMM_DOTS_INNER, IB.GEMM_DOTS_OUTPUT
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n, k) in ((1, 1, k0), (o, o, k0 + 3), (5, 1, 2k0), (1, 7, 3k0 + 1), (o + 1, 3, k0),
                      (3, o + 1, k0), (4, 4, k0 - 1), (2, 2, IB.GEMM_DOTS_BYTES ÷ (2sizeof(T)) + 1),
                      (2, o, k0 + 5), (1, o + 1, k0), (4, 4, 31), (4, 4, 32), (4, 5, 63),
                      (4, 5, 64), (5, 4, k0 - 1), (1, 300, 15), (1, 300, 16), (1, 40, 8192)),
        ta in ('N', 'T', 'C'), tb in ('N', 'T')

        A = test_randn(rng, T, (ta == 'N' ? (m, k) : (k, m))...)
        B = test_randn(rng, T, (tb == 'N' ? (k, n) : (n, k))...)
        C = test_randn(rng, T, m, n)
        fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
        dots = IB.gemm_dots(fa, fb, T, m, n, k)
        row = IB.GEMM_DOTS_ROW
        shape = ta == 'N' ?
                m == 1 && k >= row.inner && (n <= o || n * k * sizeof(T) <= row.bytes) :
                n <= o && k >= IB.gemm_dots_inner(m, n)
        @test dots == (tb == 'N' && m <= o && shape && m * k * sizeof(T) <= IB.GEMM_DOTS_BYTES)
        α, β = T(0.7), T(-0.3)
        out = IB.gemm!(ta, tb, α, A, B, β, copy(C), IB.Fast())
        alg = dots ? IB.default_gemv(T) : IB.default_algorithm(IB.gemm!, A, B, C)
        @test bits_equal(out, IB.gemm!(ta, tb, α, A, B, β, copy(C), alg))
        # A workspace and a profile give the same bits.
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, IB.Fast()))
        @test bits_equal(out, IB.gemm!(ta, tb, α, A, B, β, copy(C), ws, IB.Fast()))
        p = IB.gemm_profile(T, :avx512)
        wp = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, IB.Fast(p)))
        @test bits_equal(out, IB.gemm!(ta, tb, α, A, B, β, copy(C), wp, IB.Fast(p)))
        dots || continue
        opA = ta == 'N' ? A : ta == 'T' ? transpose(A) : adjoint(A)
        exact = to_reference(α) .* (to_reference(opA) * to_reference(B)) .+
                to_reference(β) .* to_reference(C)
        S = abs(to_reference(α)) .* (abs.(to_reference(opA)) * abs.(to_reference(B))) .+
            abs(to_reference(β)) .* abs.(to_reference(C))
        D = IB.rounding_depth(IB.gemm!, IB.Fast(), T, m, n, k)
        μ = IB.underflow_weight(IB.gemm!, IB.Fast(), T, α, m, n, k)
        @test error_ratio(out, exact, product_bound(S, D, complex_factor(T, α, β), μ, T)) <= 1
        # β == 0 does not read C; an infinite element of A gives the class of the reference.
        @test !any(isnan, IB.gemm!(ta, tb, α, A, B, 0, fill(T(NaN), m, n), IB.Fast()))
        Ai = copy(A)
        Ai[(ta == 'N' ? (1, k) : (k, 1))...] = T(Inf)
        @test classes_match(IB.gemm!(ta, tb, α, Ai, B, 0, zeros(T, m, n), IB.Fast()),
                            IB.gemm!(ta, tb, α, Ai, B, 0, zeros(T, m, n), IB.Reference()))
    end
    # Strided operands take the same algorithm.
    A, B = randn(rng, 600, 6), randn(rng, 600, 4)
    As, Bs = view(repeat(A; inner=(1, 2)), :, 1:2:12), view(repeat(B; inner=(1, 2)), :, 1:2:8)
    Cs = view(zeros(6, 8), :, 1:2:8)
    @test bits_equal(IB.gemm!('T', 'N', 1, As, Bs, 0, Cs, IB.Fast()),
                     IB.gemm!('T', 'N', 1, A, B, 0, zeros(6, 4), IB.default_gemv(Float64)))
    # With op(A) = A of one row: a row of unit stride and a strided C take the
    # inner products; a padded or strided row of A keeps the tiles.
    for T in (Float64, ComplexF32)
        A, B = randn(rng, T, 1, 600), randn(rng, T, 600, 5)
        Ap = view(randn(rng, T, 6, 600), 2:2, :); copyto!(Ap, A)
        As = view(repeat(A; inner=(1, 2)), :, 1:2:1200)
        Cs = view(zeros(T, 1, 10), :, 1:2:10)
        dots = IB.gemm!('N', 'N', 1, A, B, 0, zeros(T, 1, 5), IB.default_gemv(T))
        tiles = IB.gemm!('N', 'N', 1, A, B, 0, zeros(T, 1, 5), IB.default_gemm(T))
        @test bits_equal(IB.gemm!('N', 'N', 1, view(A, :, :), B, 0, Cs, IB.Fast()), dots)
        @test bits_equal(IB.gemm!('N', 'N', 1, A, B, 0, Cs, IB.Fast()), dots)
        @test bits_equal(IB.gemm!('N', 'N', 1, Ap, B, 0, zeros(T, 1, 5), IB.Fast()), tiles)
        @test bits_equal(IB.gemm!('N', 'N', 1, As, B, 0, zeros(T, 1, 5), IB.Fast()), tiles)
    end
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Vector{UInt8},
                                  typeof(IB.Fast())))
    end
end
