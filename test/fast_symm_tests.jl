@testitem "Fast SYMM HEMM: selection and structural contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261030)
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
        f in (IB.symm!, IB.hemm!), side in ('L', 'R'), uplo in ('U', 'L'),
        k in ((0:49)..., 65)
        m, n = side == 'L' ? (k, 7) : (7, k)
        A, B = randn(rng, T, k, k), randn(rng, T, m, n)
        for j in 1:k, i in 1:k
            if uplo == 'U' ? i > j : i < j
                A[i, j] = T(NaN)
            elseif f === IB.hemm! && T <: Complex && i == j
                A[i, j] = complex(real(A[i, j]), NaN)
            end
        end
        C = fill(T(NaN), m, n)
        compare_call(f, side, uplo, 0.7, A, B, 0, C)
        bytes = IB.symm_workspace_size(T, side, m, n, IB.Fast())
        @test bytes <= IB.symm_workspace_size(T, IB.Fast())
        compare_call(f, side, uplo, 0.7, A, B, 0, C, zeros(UInt8, bytes))
        # An independent dense reference also detects reads of poisoned storage.
        S = f === IB.hemm! ? Hermitian(A, Symbol(uplo)) : Symmetric(A, Symbol(uplo))
        dense = Matrix(S)
        expected = side == 'L' ? 0.7 .* (dense * B) : 0.7 .* (B * dense)
        actual = f(side, uplo, 0.7, A, B, 0, copy(C), IB.Fast())
        @test actual ≈ expected rtol=100max(k, 1)*eps(real(T)) atol=100eps(real(T))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64), f in (IB.symm!, IB.hemm!), side in ('l', 'r')
        A, B, C = randn(rng, T, 7, 7), randn(rng, T, 7, 7), randn(rng, T, 7, 7)
        ws = zeros(UInt8, IB.symm_workspace_size(T, side, 7, 7, IB.Fast()))
        compare_call(f, side, 'l', 0.7, strided(A), strided(B), 0.2, strided(C), ws)
        compare_call(f, side, 'u', 0.7, strided(A), strided(B), 0.2, strided(C))
    end
    for f in (IB.symm!, IB.hemm!)
        A, B, C = ones(Float32, 7, 7), ones(7, 3), zeros(7, 3)
        bytes = IB.symm_workspace_size(Float64, 'L', 7, 3, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError f('L', 'U', 1, A, B, 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        compare_call(f, 'L', 'U', 1, A, B, 0, C, zeros(UInt8, bytes))
        for T in (Int, BigFloat)
            compare_call(f, 'L', 'U', 1, T.(A), T.(B), 0, T.(C))
        end
        compare_call(f, 'L', 'U', 0, fill(NaN, 7, 7), fill(NaN, 7, 3), 0, C)
        @test_throws DimensionMismatch f('R', 'U', 1, A, B, 0, C, IB.Fast())
        @test_throws ArgumentError f('L', 'X', 1, A, B, 0, C, IB.Fast())
    end
end

@testitem "Fast SYMM HEMM: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), f in (IB.symm!, IB.hemm!)
        for k in (0, 7, 257), alg in (IB.default_algorithm(f, T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, k, 3, k) >=
                  IB.rounding_depth(f, alg, T, k, 3, k)
            @test IB.underflow_weight(f, IB.Fast(), T, 0.7, k, 3, k) >=
                  IB.underflow_weight(f, alg, T, 0.7, k, 3, k)
        end
        M = Matrix{T}
        @test isempty(allocations(f, Char, Char, Int, M, M, Int, M, Vector{UInt8}, typeof(IB.Fast())))
    end
end
