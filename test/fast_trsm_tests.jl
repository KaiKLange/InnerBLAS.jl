@testitem "Fast TRSM: selection and triangular contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261103)
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = IB.trsm!(deepcopy(operands)..., IB.Reference())
        out = IB.trsm!(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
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
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M,
                                 Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast TRSM: blocks of the left side from an order, Float32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(Float32)
end

@testitem "Fast TRSM: blocks of the left side from an order, Float64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(Float64)
end

@testitem "Fast TRSM: blocks of the left side from an order, ComplexF32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(ComplexF32)
end

@testitem "Fast TRSM: blocks of the left side from an order, ComplexF64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(ComplexF64)
end

@testitem "Fast TRSM: real blocks below order 512" tags = [:structured] begin
    using LinearAlgebra: I
    const IB = InnerBLAS
    for (T, side, k, r) in ((Float64, 'L', 384, 32), (Float32, 'R', 511, 255))
        @test IB.trsm_blocks(T, side == 'L', k, r)
        @test !IB.trsm_blocks(T, side == 'L', k, r - 1)
        A = Matrix{T}(I, k, k)
        # A single off-diagonal couples unknowns in different 64-row blocks.
        A[1, k] = 0.5
        B = ones(T, side == 'L' ? (k, r) : (r, k))
        expected = copy(B)
        if side == 'L'
            expected[end, :] .= 0.5
        else
            expected[:, 1] .= 0.5
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., IB.Fast()))
        @test IB.trsm!(side, 'U', 'T', 'N', 1, A, B, ws, IB.Fast()) == expected
    end
end
