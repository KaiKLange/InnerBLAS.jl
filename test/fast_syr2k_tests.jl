@testitem "Fast SYR2K HER2K: selection and structural contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261101)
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
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        f in (IB.syr2k!, IB.her2k!), uplo in ('U', 'L'),
        trans in ('N', f === IB.her2k! ? 'C' : 'T'),
        (n, k) in (((i, i + 1) for i in 0:49)..., (7, 0), (65, 257))
        dims = trans == 'N' ? (n, k) : (k, n)
        A, B = randn(rng, T, dims), randn(rng, T, dims)
        C = fill(T(NaN), n, n)
        alpha = T <: Complex ? T(0.7 + 0.2im) : T(0.7)
        for j in 1:n, i in 1:n
            (uplo == 'U' ? i > j : i < j) && (C[i, j] = T(17))
        end
        compare_call(f, uplo, trans, alpha, A, B, 0, C)
        bytes = IB.gemmt_workspace_size(T, n, k, IB.Fast())
        @test bytes <= IB.gemmt_workspace_size(T, IB.Fast())
        compare_call(f, uplo, trans, alpha, A, B, 0, C, zeros(UInt8, bytes))
        actual = f(uplo, trans, alpha, A, B, 0, copy(C), IB.Fast())
        @test all((uplo == 'U' ? i > j : i < j) ? actual[i, j] === T(17) :
                  isfinite(actual[i, j]) for j in 1:n for i in 1:n)
        f === IB.her2k! && @test all(iszero, imag.(diag(actual)))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64), f in (IB.syr2k!, IB.her2k!)
        A, B, C = randn(rng, T, 7, 9), randn(rng, T, 7, 9), randn(rng, T, 7, 7)
        ws = zeros(UInt8, IB.gemmt_workspace_size(T, 7, 9, IB.Fast()))
        compare_call(f, 'l', 'n', 0.7, strided(A), strided(B), 0.2, strided(C), ws)
        compare_call(f, 'u', 'n', 0.7, strided(A), strided(B), 0.2, strided(C))
        if f === IB.her2k!
            for i in 1:7
                C[i, i] = T <: Complex ? complex(real(C[i, i]), NaN) : C[i, i]
            end
            out = f('L', 'N', 0, fill(T(NaN), 7, 9), fill(T(NaN), 7, 9), 1,
                    copy(C), IB.Fast())
            @test all(isfinite, real.(diag(out)))
            @test all(iszero, imag.(diag(out)))
        end
    end
    for f in (IB.syr2k!, IB.her2k!)
        A, B, C = ones(Float32, 65, 257), ones(65, 257), zeros(65, 65)
        bytes = IB.gemmt_workspace_size(Float64, 65, 257, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError f('L', 'N', 1, A, B, 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        compare_call(f, 'L', 'N', 1, A, B, 0, C, zeros(UInt8, bytes))
        for T in (Int, BigFloat)
            compare_call(f, 'L', 'N', 1, ones(T, 3, 4), ones(T, 3, 4), 0, zeros(T, 3, 3))
        end
        @test_throws DimensionMismatch f('U', 'N', 1, A, B, 0, zeros(2, 2), IB.Fast())
        @test_throws ArgumentError f('X', 'N', 1, A, B, 0, C, IB.Fast())
    end
    @test_throws ArgumentError IB.her2k!('L', 'N', 1, ones(2, 3), ones(2, 3),
                                        1im, zeros(2, 2), IB.Fast())
end

@testitem "Fast SYR2K HER2K: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), f in (IB.syr2k!, IB.her2k!)
        for (n, k) in ((0, 3), (7, 0), (7, 9), (65, 1025)),
            alg in (IB.default_algorithm(f, T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, n, k) >=
                  IB.rounding_depth(f, alg, T, n, k)
            @test IB.underflow_weight(f, IB.Fast(), T, 0.7, n, k) >=
                  IB.underflow_weight(f, alg, T, 0.7, n, k)
        end
        M = Matrix{T}
        @test isempty(allocations(f, Char, Char, Int, M, M, Int, M, Vector{UInt8}, typeof(IB.Fast())))
    end
end
