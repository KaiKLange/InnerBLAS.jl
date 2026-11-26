@testitem "Fast GEMMT: selection and triangle contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261102)
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = IB.gemmt!(deepcopy(operands)..., IB.Reference())
        out = IB.gemmt!(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        uplo in ('U', 'L'), ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'),
        (n, k) in (((i, i + 1) for i in 0:49)..., (7, 0), (65, 257))
        A = randn(rng, T, ta == 'N' ? (n, k) : (k, n))
        B = randn(rng, T, tb == 'N' ? (k, n) : (n, k))
        C = fill(T(NaN), n, n)
        for j in 1:n, i in 1:n
            (uplo == 'U' ? i > j : i < j) && (C[i, j] = T(17))
        end
        compare_call(uplo, ta, tb, 0.7, A, B, 0, C)
        bytes = IB.gemmt_workspace_size(T, n, k, IB.Fast())
        compare_call(uplo, ta, tb, 0.7, A, B, 0, C, zeros(UInt8, bytes))
        actual = IB.gemmt!(uplo, ta, tb, 0.7, A, B, 0, copy(C), IB.Fast())
        @test all((uplo == 'U' ? i > j : i < j) ? actual[i, j] === T(17) :
                  isfinite(actual[i, j]) for j in 1:n for i in 1:n)
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64)
        A, B, C = randn(rng, T, 9, 7), randn(rng, T, 9, 7), randn(rng, T, 7, 7)
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, 7, 9, IB.Fast()))
        compare_call('l', 'c', 'n', 0.7, strided(A), strided(B), 0.2, strided(C), ws)
        compare_call('u', 't', 'n', 0.7, strided(A), strided(B), 0.2, strided(C))
    end
    A, B, C = ones(Float32, 65, 257), ones(257, 65), zeros(65, 65)
    bytes = IB.gemmt_workspace_size(Float64, 65, 257, IB.Fast())
    @test bytes > 0
    @test_throws ArgumentError IB.gemmt!('L', 'N', 'N', 1, A, B, 0, C,
                                        zeros(UInt8, bytes - 1), IB.Fast())
    @test iszero(C)
    compare_call('L', 'N', 'N', 1, A, B, 0, C, zeros(UInt8, bytes))
    for T in (Int, BigFloat)
        compare_call('L', 'N', 'N', 1, ones(T, 3, 4), ones(T, 4, 3), 0, zeros(T, 3, 3))
    end
    compare_call('U', 'N', 'N', 0, fill(NaN, 3, 4), fill(NaN, 4, 3), 0, fill(NaN, 3, 3))
    @test_throws DimensionMismatch IB.gemmt!('U', 'N', 'N', 1, A, B, 0, zeros(2, 2), IB.Fast())
    @test_throws ArgumentError IB.gemmt!('X', 'N', 'N', 1, A, B, 0, C, IB.Fast())
end

@testitem "Fast GEMMT: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for (n, k) in ((0, 3), (7, 0), (7, 9), (65, 1025)),
            alg in (IB.default_algorithm(IB.gemmt!, T), IB.Reference())
            @test IB.rounding_depth(IB.gemmt!, IB.Fast(), T, n, k) >=
                  IB.rounding_depth(IB.gemmt!, alg, T, n, k)
            @test IB.underflow_weight(IB.gemmt!, IB.Fast(), T, 0.7, n, k) >=
                  IB.underflow_weight(IB.gemmt!, alg, T, 0.7, n, k)
        end
        M = Matrix{T}
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, Int, M, M, Int, M,
                                 Vector{UInt8}, typeof(IB.Fast())))
    end
end
