@testitem "Fast batches: selection, layouts and validation" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261028)
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(f, args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = f(deepcopy(operands)..., IB.Reference())
        out = f(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
    end
    strided(A) = view(repeat(A; inner=ntuple(_ -> 2, ndims(A))),
                      ntuple(d -> 1:2:2size(A, d), ndims(A))...)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        n in ((0:49)..., 65), b in (0, 1, 3)
        A = randn(rng, T, n, n, b) ./ max(n, 1)
        for j in 1:b, i in 1:n
            A[i, i, j] += 3
        end
        X, Y = randn(rng, T, n, b), randn(rng, T, n, b)
        M = randn(rng, T, n, n)
        for f in (IB.ger_batch!, IB.gerc_batch!)
            compare_call(f, 0.7, X, Y, A)
        end
        compare_call(IB.nrm2_batch!, zeros(real(T), b), X)
        for trans in ('N', 'T', 'C')
            compare_call(IB.gemv_batch!, trans, 0.7, M, X, 0, fill(T(NaN), n, b))
            ws = zeros(UInt8, IB.gemv_workspace_size(T, n, n, IB.Fast()))
            compare_call(IB.gemv_batch!, trans, 0.7, M, X, 0.2, Y, ws)
            for uplo in ('U', 'L'), diag in ('N', 'U')
                compare_call(IB.trsv_batch!, uplo, trans, diag, A, X)
            end
        end
    end
    for T in (Float64, ComplexF64, Float16)
        A = strided(randn(rng, T, 7, 7, 3))
        for j in 1:3, i in 1:7
            A[i, i, j] += 10
        end
        X, Y = strided(randn(rng, T, 7, 3)), strided(randn(rng, T, 7, 3))
        compare_call(IB.ger_batch!, 1, X, Y, A)
        compare_call(IB.gerc_batch!, 1, X, Y, A)
        compare_call(IB.trsv_batch!, 'L', 'C', 'N', A, X)
        compare_call(IB.gemv_batch!, 'T', 1, view(A, :, :, 1), X, 0, Y)
        compare_call(IB.nrm2_batch!, strided(zeros(real(T), 3)), X)
    end
    A, X, Y = ones(Float32, 7, 5), ones(5, 3), zeros(7, 3)
    compare_call(IB.gemv_batch!, 'N', 1, A, X, 0, Y)
    bytes = IB.gemv_workspace_size(Float64, 7, 5, IB.Fast())
    @test_throws ArgumentError IB.gemv_batch!('N', 1, A, X, 0, Y,
                                             zeros(UInt8, bytes - 1), IB.Fast())
    @test Y == zeros(7, 3)
    compare_call(IB.gemv_batch!, 'N', 1, A, X, 0, Y, zeros(UInt8, bytes))
    compare_call(IB.nrm2_batch!, zeros(Float32, 3), X)
    compare_call(IB.gemv_batch!, 'N', 1, Int.(A), Int.(X), 0, zeros(Int, 7, 3))
    compare_call(IB.ger_batch!, 1, Int.(Y), Int.(X), zeros(Int, 7, 5, 3))
    compare_call(IB.nrm2_batch!, zeros(BigFloat, 3), BigFloat.(X))
    compare_call(IB.gemv_batch!, 'N', 0, fill(NaN, 7, 5), fill(NaN, 5, 3), 0, Y)
    @test_throws DimensionMismatch IB.gemv_batch!('N', 1, A, X, 0, zeros(6, 3), IB.Fast())
    @test_throws ArgumentError IB.trsv_batch!('Q', 'N', 'N', zeros(2, 2, 1),
                                             zeros(2, 1), IB.Fast())
    @test_throws DimensionMismatch IB.nrm2_batch!(zeros(2), X, IB.Fast())
    @test_throws DimensionMismatch IB.ger_batch!(1, X, X, zeros(5, 5, 2), IB.Fast())
end

@testitem "Fast batches: output row threshold" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    for T in (Float32, ComplexF32), trans in ('N', 'T', 'C'),
        (m, n) in ((63, 65), (64, 64), (65, 63)), b in (4, 8),
        rows in (0, 65, typemax(Int)), beta in (0, -0.3)
        alg = IB.Fast(gemv_batch_rows=rows)
        A = test_randn(rng, T, (trans == 'N' ? (m, n) : (n, m))...)
        X = test_randn(rng, T, n, b)
        Y = iszero(beta) ? nan_filled(T, m, b) : test_randn(rng, T, m, b)
        # The threshold only removes the shared-matrix route; its other
        # type, flag and shape rules still apply.
        selected = m >= rows && (T <: Real || trans != 'N') &&
                   (trans == 'N' ? m * sizeof(T) < IB.GEMV_BATCH_GEMM_N_BYTES :
                    n <= IB.GEMV_BATCH_GEMM_INNER ||
                    m * n * sizeof(T) >= IB.batch_gemm_bytes(T))
        g = IB.default_algorithm(IB.gemm!, A, X, Y)
        bytes = max(IB.gemv_workspace_size(T, m, n, alg),
                    IB.gemm_workspace_size(T, m, b, n, g))
        for w in ((), (zeros(UInt8, bytes),))
            expected = selected ? IB.gemm!(trans, 'N', 0.7, A, X, beta, copy(Y), w..., g) :
                       IB.gemv_batch!(trans, 0.7, A, X, beta, copy(Y), w...,
                                      IB.default_algorithm(IB.gemv_batch!, A, X, Y))
            @test bits_equal(IB.gemv_batch!(trans, 0.7, A, X, beta, copy(Y), w..., alg),
                             expected)
        end
    end
end

@testitem "Fast batches: allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        A, X, Y = ones(T, 7, 7, 3), ones(T, 7, 3), ones(T, 7, 3)
        M, r = ones(T, 7, 7), zeros(real(T), 3)
        ws = zeros(UInt8, IB.gemv_workspace_size(T, 7, 7, IB.Fast()))
        for (f, args) in (
            (IB.ger_batch!, (1, X, Y, A)), (IB.gerc_batch!, (1, X, Y, A)),
            (IB.trsv_batch!, ('L', 'T', 'N', A, X)),
            (IB.gemv_batch!, ('N', 1, M, X, 0, Y)),
            (IB.gemv_batch!, ('T', 1, M, X, 0, Y, ws)),
            (IB.nrm2_batch!, (r, X)))
            @test isempty(allocations(f, map(typeof, args)..., typeof(IB.Fast())))
        end
    end
end

@testitem "Fast batches: gemv_batch! as one gemm!" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2331)
    c, r = IB.GEMV_BATCH_GEMM_COLUMNS, IB.GEMV_BATCH_GEMM_ROWS
    for T in (Float32, Float64, ComplexF32, ComplexF64), trans in ('N', 'T', 'C'),
        (m, n) in ((r, r), (r - 1, r - 1), (2r, r), (2r + 1, r), (r, 2r + 1), (40, 33), (100, 64),
                   (63, 40), (64, 40), (40, 65)),
        b in (c - 1, c, 2c + 1), (α, β) in ((0.7, 0), (0.7, -0.3), (0, 0.5))

        A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
        X = test_randn(rng, T, n, b)
        Y = iszero(β) ? nan_filled(T, m, b) : test_randn(rng, T, m, b)
        flag = IB.op_flag(trans, T)
        # The size bounds: an output column of fewer than
        # GEMV_BATCH_GEMM_N_BYTES with 'N', at most GEMV_BATCH_GEMM_INNER
        # columns of op(A) with 'T' and 'C', or an op(A) of at least
        # GEMV_BATCH_GEMM_BYTES.
        small = (trans == 'N' ? m * sizeof(T) < IB.GEMV_BATCH_GEMM_N_BYTES :
                 n <= IB.GEMV_BATCH_GEMM_INNER) ||
                m * n * sizeof(T) >= IB.batch_gemm_bytes(T)
        gemm = IB.batch_gemm(IB.default_gemv(T), T, flag, b) && n >= r && n <= 2m &&
               m <= 2n && small
        g = IB.default_algorithm(IB.gemm!, A, X, Y)
        ws = zeros(UInt8, max(IB.gemv_workspace_size(T, m, n, IB.Fast()),
                              IB.gemm_workspace_size(T, m, b, n, g)))
        for w in ((), (ws,))
            out = IB.gemv_batch!(trans, α, A, X, β, copy(Y), w..., IB.Fast())
            expected = gemm ? IB.gemm!(trans, 'N', α, A, X, β, copy(Y), w..., g) :
                       IB.gemv_batch!(trans, α, A, X, β, copy(Y), w...)
            @test bits_equal(out, expected)
            # The packed and the unpacked product give the same bits.
            gemm && @test bits_equal(out, IB.gemv_batch!(trans, α, A, X, β, copy(Y), IB.Fast()))
            opA = trans == 'N' ? A : trans == 'T' ? transpose(A) : adjoint(A)
            Yr = iszero(β) ? zeros(reference_type(T), m, b) : to_reference(Y)
            exact = to_reference(α) .* (to_reference(opA) * to_reference(X)) .+ to_reference(β) .* Yr
            S = abs(to_reference(α)) .* (abs.(to_reference(opA)) * abs.(to_reference(X))) .+
                abs(to_reference(β)) .* abs.(Yr)
            D = IB.rounding_depth(IB.gemv!, IB.Fast(), T, m, n)
            μ = IB.underflow_weight(IB.gemv!, IB.Fast(), T, α, m, n)
            @test error_ratio(out, exact, product_bound(S, D, complex_factor(T, α, β), μ, T)) <= 1
        end
    end
    # Products near the subnormal range with a small α: the product stores the
    # sum of each block of the inner dimension, which the queries of gemv!
    # bound, at the largest inner dimension of the route
    # (GEMV_BATCH_GEMM_INNER).
    k = IB.GEMV_BATCH_GEMM_INNER
    for T in (Float32, ComplexF32), (m, n) in ((40, k), (k, k))
        R = real(T)
        α = R(2)^-20
        a = sqrt(10 * Float64(nextfloat(zero(R))) / (Float64(α) * sqrt(n)))
        A = R(a) .* test_randn(rng, T, n, m)
        X = R(a) .* test_randn(rng, T, n, 8)
        out = IB.gemv_batch!('T', α, A, X, 0, zeros(T, m, 8), IB.Fast())
        @test bits_equal(out, IB.gemm!('T', 'N', α, A, X, 0, zeros(T, m, 8)))
        exact = to_reference(α) .* (transpose(to_reference(A)) * to_reference(X))
        S = abs(to_reference(α)) .* (abs.(transpose(to_reference(A))) * abs.(to_reference(X)))
        D = IB.rounding_depth(IB.gemv!, IB.Fast(), T, m, n)
        μ = IB.underflow_weight(IB.gemv!, IB.Fast(), T, α, m, n)
        @test error_ratio(out, exact, product_bound(S, D, complex_factor(T, α, 0), μ, T)) <= 1
        @test μ >= IB.underflow_weight(IB.gemm!, IB.Fast(), T, α, m, 8, n)
    end
    # A non-finite α keeps the batch: a zero block sum times an infinite α
    # would give NaN where the batch gives an infinity.
    for α in (Inf, -Inf, NaN)
        A = randn(rng, 64, 40); X = randn(rng, 64, 8)
        A[1:32, :] .= 0
        out = IB.gemv_batch!('T', α, A, X, 0, zeros(40, 8), IB.Fast())
        @test bits_equal(out, IB.gemv_batch!('T', α, A, X, 0, zeros(40, 8)))
        isnan(α) || @test !any(isnan, out)
    end
    # From GEMV_BATCH_GEMM_BYTES, an op(A) beyond the other size bounds takes
    # the product; one order less keeps the batch.
    for T in (Float32, Float64, ComplexF32), trans in ('N', 'T')
        T <: Complex && trans == 'N' && continue
        m = ceil(Int, sqrt(IB.batch_gemm_bytes(T) / sizeof(T)))
        for k in (m - 1, m)
            A, X, Y = test_randn(rng, T, k, k), test_randn(rng, T, k, 4), test_randn(rng, T, k, 4)
            g = IB.default_algorithm(IB.gemm!, A, X, Y)
            ws = zeros(UInt8, max(IB.gemv_workspace_size(T, k, k, IB.Fast()),
                                  IB.gemm_workspace_size(T, k, 4, k, g)))
            for w in ((), (ws,))
                out = IB.gemv_batch!(trans, 0.7, A, X, -0.3, copy(Y), w..., IB.Fast())
                expected = k == m ? IB.gemm!(trans, 'N', 0.7, A, X, -0.3, copy(Y), w..., g) :
                           IB.gemv_batch!(trans, 0.7, A, X, -0.3, copy(Y), w...)
                @test bits_equal(out, expected)
            end
        end
    end
    # Strided operands, a short workspace and allocation.
    A, X = randn(rng, 40, 40), view(randn(rng, 80, 8), 1:2:80, :)
    Y = view(zeros(40, 16), :, 1:2:16)
    @test IB.gemv_batch!('T', 1, A, X, 0, Y, IB.Fast()) ==
          IB.gemm!('T', 'N', 1, A, X, 0, zero(Y))
    # 'N' takes the product for output columns of fewer than
    # GEMV_BATCH_GEMM_N_BYTES.
    A, X = randn(rng, 24, 24), view(randn(rng, 48, 8), 1:2:48, :)
    Y = view(zeros(24, 16), :, 1:2:16)
    short = zeros(UInt8, IB.gemv_workspace_size(Float64, 24, 24, IB.Fast()))
    @test IB.gemv_batch!('N', 1, A, X, 0, copy(Y), short, IB.Fast()) ==
          IB.gemv_batch!('N', 1, A, X, 0, copy(Y), IB.Fast()) ==
          IB.gemm!('N', 'N', 1, A, X, 0, zero(Y))
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.gemv_batch!, Char, Int, M, M, Int, M, typeof(IB.Fast())))
        @test isempty(allocations(IB.gemv_batch!, Char, Int, M, M, Int, M, Vector{UInt8},
                                  typeof(IB.Fast())))
    end
end

@testitem "Fast shared GEMV batch checks alpha in compute precision" tags = [:products] begin
    const IB = InnerBLAS
    A = zeros(Float32, 512, 512)
    A[end, :] .= 1
    X = ones(Float32, 512, 4)
    X[:, 2:2:end] .= -1
    Y = zeros(Float32, 512, 4)
    alg = IB.default_algorithm(IB.gemv_batch!, A, X, Y)
    expected = IB.gemv_batch!('T', 1e39, A, X, 0, copy(Y), alg)
    @test all(==(Inf32), expected[:, 1:2:end])
    @test all(==(-Inf32), expected[:, 2:2:end])
    @test IB.gemv_batch!('T', 1e39, A, X, 0, Y, IB.Fast()) == expected
end
