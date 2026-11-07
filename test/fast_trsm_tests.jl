@testitem "Fast TRSM: selection and triangular contracts" tags = [:other] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261103)
    function compare_call(args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(IB.trsm!(a..., IB.Fast()), IB.trsm!(b...))
        last_operand = args[end] isa Vector{UInt8} ? length(args) - 1 : length(args)
        @test isequal(a[1:last_operand], b[1:last_operand])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
        k in ((0:49)..., 65)
        m, n = side == 'L' ? (k, 7) : (7, k)
        A = randn(rng, T, k, k) ./ max(k, 1)
        for j in 1:k, i in 1:k
            if (uplo == 'U' ? i > j : i < j) || (i == j && diag == 'U')
                A[i, j] = T(NaN)
            elseif i == j
                A[i, j] += 3
            end
        end
        B = randn(rng, T, m, n)
        compare_call(side, uplo, trans, diag, 0.7, A, B)
        bytes = IB.trsm_workspace_size(T, side, m, n, IB.Fast())
        @test bytes <= IB.trsm_workspace_size(T, IB.Fast())
        compare_call(side, uplo, trans, diag, 0.7, A, B, zeros(UInt8, bytes))
        @test all(isfinite, IB.trsm!(side, uplo, trans, diag, 0.7, A, copy(B), IB.Fast()))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64), side in ('l', 'r')
        A, B = randn(rng, T, 7, 7), randn(rng, T, 7, 7)
        for i in 1:7
            A[i, i] += 10
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, 7, 7, IB.Fast()))
        compare_call(side, 'l', 'c', 'n', 0.7, strided(A), strided(B), ws)
        compare_call(side, 'u', 't', 'n', 0.7, strided(A), strided(B))
    end
    # A larger right solve exercises the packing query and its mixed fallback.
    k = 257
    A = zeros(Float32, k, k)
    for i in 1:k
        A[i, i] = 2
    end
    B = ones(65, k)
    bytes = IB.trsm_workspace_size(Float64, 'R', 65, k, IB.Fast())
    @test bytes > 0
    @test_throws ArgumentError IB.trsm!('R', 'U', 'N', 'N', 1, A, B,
                                       zeros(UInt8, bytes - 1), IB.Fast())
    @test B == ones(65, k)
    compare_call('R', 'U', 'N', 'N', 1, A, B, zeros(UInt8, bytes))
    compare_call('R', 'U', 'N', 'N', 1, Float64.(A), B, zeros(UInt8, bytes))
    # A short workspace raises the error of the query of `Fast` before `B`
    # changes, with and without the blocks of the left side.
    for (side, m, n) in (('R', 65, k), ('L', 512, 32), ('L', 300, 300))
        a = zeros(m == 65 ? k : m, m == 65 ? k : m)
        for i in axes(a, 1)
            a[i, i] = 2
        end
        b = ones(m, n)
        bytes = IB.trsm_workspace_size(Float64, side, m, n, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError IB.trsm!(side, 'L', 'T', 'N', 1, a, b,
                                           zeros(UInt8, bytes - 1), IB.Fast())
        @test b == ones(m, n)
    end
    compare_call('L', 'U', 'N', 'N', 1, BigFloat[2 1; 0 3], ones(BigFloat, 2, 3))
    compare_call('L', 'U', 'N', 'N', 0, fill(NaN, 3, 3), fill(NaN, 3, 2))
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, ones(Int, 2, 2),
                                      ones(Int, 2, 3), IB.Fast())
    @test_throws DimensionMismatch IB.trsm!('L', 'U', 'N', 'N', 1, A, B, IB.Fast())
    @test_throws ArgumentError IB.trsm!('X', 'U', 'N', 'N', 1, A, B, IB.Fast())
end

@testitem "Fast TRSM: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for k in (0, 7, 257), alg in (IB.default_algorithm(IB.trsm!, T), IB.Reference())
            @test IB.rounding_depth(IB.trsm!, IB.Fast(), T, k) ==
                  IB.rounding_depth(IB.trsm!, alg, T, k)
            @test IB.underflow_weight(IB.trsm!, IB.Fast(), T, 0.7, k) ==
                  IB.underflow_weight(IB.trsm!, alg, T, 0.7, k)
        end
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M, typeof(IB.Fast())))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M,
                                 Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast TRSM: blocks of the left side from an order" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2351)
    k0, nb = IB.TRSM_FAST_ORDER, IB.TRSM_FAST_BLOCK
    # The blocks as documented: the solve of each block, then one gemm! of
    # its terms into the rows after (lower op(A)) or before it.
    function blocked(uplo, trans, diag, α, A, B, ws)
        T = eltype(B); m = size(B, 1)
        ts, g = IB.default_trsm(T), IB.default_gemm(T)
        forward = (uplo == 'U') == (trans != 'N')
        op(r, c) = trans == 'N' ? view(A, r, c) : view(A, c, r)
        # Forward blocks start at the first row, backward ones end at the last.
        blocks = forward ? [i:min(i + nb - 1, m) for i in 1:nb:m] :
                 [max(i - nb + 1, 1):i for i in m:-nb:1]
        for (q, r) in enumerate(blocks)
            a = q == 1 ? α : 1
            IB.trsm!('L', uplo, trans, diag, a, view(A, r, r), view(B, r, :), ws, ts)
            rest = forward ? ((last(r) + 1):m) : (1:(first(r) - 1))
            isempty(rest) || IB.gemm!(trans, 'N', -1, op(rest, r), view(B, r, :), a,
                                      view(B, rest, :), ws, g)
        end
        return B
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((k0, 32), (k0 + 1, (k0 + 1) ÷ 4)),
        uplo in ('U', 'L'), trans in ('N', T <: Complex ? 'C' : 'T'), diag in ('N', 'U')
        A, _ = triangular_operands(rng, T, uplo, diag, m)
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.5 - 0.25im) : T(-0.5)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast()))
        X = IB.trsm!('L', uplo, trans, diag, α, A, copy(B), ws, IB.Fast())
        @test bits_equal(X, blocked(uplo, trans, diag, α, A, copy(B), ws))
        @test bits_equal(X, IB.trsm!('L', uplo, trans, diag, α, A, copy(B), ws, IB.Fast()))
        # A profile takes the same blocks with its tiles, and the bits of Fast().
        for p in (IB.gemm_profile(T, :avx512), IB.gemm_profile(T, :neon))
            wp = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast(p)))
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), wp, IB.Fast(p)), X)
        end
        # Without a workspace and outside the shapes: the solve without blocks.
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), IB.Fast()),
                         IB.trsm!('L', uplo, trans, diag, α, A, copy(B)))
        Bs = B[:, 1:16]
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(Bs), ws, IB.Fast()),
                         IB.trsm!('L', uplo, trans, diag, α, A, copy(Bs), ws))
        # The residual within the Fast depth.
        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        M = op_dense(to_reference, A, uplo, trans, diag)
        Xr, Br = to_reference(X), to_reference(α) .* to_reference(B)
        S = abs.(M) * abs.(Xr) + abs.(Br)
        D = IB.rounding_depth(IB.trsm!, IB.Fast(), T, m)
        μ = IB.underflow_weight(IB.trsm!, IB.Fast(), T, α, m) + maximum(i -> abs(M[i, i]), 1:m)
        @test residual_ratio(Br - M * Xr, product_bound(S, D, K, μ, T)) <= 1
    end
    # From the right with op(A) transposed: blocks of columns, forward for an
    # upper op(A) and backward for a lower one.
    function right_blocked(uplo, trans, diag, α, A, B, ws)
        T = eltype(B); n = size(B, 2)
        ts, g = IB.default_trsm(T), IB.default_gemm(T)
        forward = (uplo == 'U') == (trans == 'N')
        op(c, r) = trans == 'N' ? view(A, c, r) : view(A, r, c)
        blocks = forward ? [j:min(j + nb - 1, n) for j in 1:nb:n] :
                 [max(j - nb + 1, 1):j for j in n:-nb:1]
        for (q, c) in enumerate(blocks)
            a = q == 1 ? α : 1
            IB.trsm!('R', uplo, trans, diag, a, view(A, c, c), view(B, :, c), ws, ts)
            rest = forward ? ((last(c) + 1):n) : (1:(first(c) - 1))
            isempty(rest) || IB.gemm!('N', trans, -1, view(B, :, c), op(c, rest), a,
                                      view(B, :, rest), ws, g)
        end
        return B
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((32, k0), ((k0 + 1) ÷ 4, k0 + 1)),
        uplo in ('U', 'L'), trans in ('N', T <: Complex ? 'C' : 'T'), diag in ('N', 'U')
        A, _ = triangular_operands(rng, T, uplo, diag, n)
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.5 - 0.25im) : T(-0.5)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n, IB.Fast()))
        X = IB.trsm!('R', uplo, trans, diag, α, A, copy(B), ws, IB.Fast())
        if trans == 'N'
            @test bits_equal(X, IB.trsm!('R', uplo, trans, diag, α, A, copy(B), ws))
            continue
        end
        @test bits_equal(X, right_blocked(uplo, trans, diag, α, A, copy(B), ws))
        p = IB.gemm_profile(T, :avx2)
        wp = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n, IB.Fast(p)))
        @test bits_equal(IB.trsm!('R', uplo, trans, diag, α, A, copy(B), wp, IB.Fast(p)), X)
        @test bits_equal(IB.trsm!('R', uplo, trans, diag, α, A, copy(B[1:16, :]), ws, IB.Fast()),
                         IB.trsm!('R', uplo, trans, diag, α, A, copy(B[1:16, :]), ws))
        # The residual X op(A) - α B within the Fast depth.
        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        M = op_dense(to_reference, A, uplo, trans, diag)
        Xr, Br = to_reference(X), to_reference(α) .* to_reference(B)
        S = abs.(Xr) * abs.(M) + abs.(Br)
        D = IB.rounding_depth(IB.trsm!, IB.Fast(), T, n)
        μ = IB.underflow_weight(IB.trsm!, IB.Fast(), T, α, n) + maximum(i -> abs(M[i, i]), 1:n)
        @test residual_ratio(Br - Xr * M, product_bound(S, D, K, μ, T)) <= 1
    end
    for T in (Float64, ComplexF32)
        @test IB.trsm_workspace_size(T, 'R', 64, k0, IB.Fast()) <= IB.trsm_workspace_size(T, IB.Fast())
        @test IB.rounding_depth(IB.trsm!, IB.Fast(), T, k0) ==
              IB.rounding_depth(IB.trsm!, IB.Reference(), T, k0) + (T <: Complex ? 2 : 1) * cld(k0, nb)
        @test IB.trsm_workspace_size(T, 'L', k0, 64, IB.Fast()) <= IB.trsm_workspace_size(T, IB.Fast())
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M, Vector{UInt8},
                                  typeof(IB.Fast())))
    end
end
