@testitem "Fast SYRK HERK: selection and structural contracts" begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261031)
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        last_operand = args[end] isa Vector{UInt8} ? length(args) - 1 : length(args)
        @test isequal(a[1:last_operand], b[1:last_operand])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        f in (IB.syrk!, IB.herk!), uplo in ('U', 'L'),
        trans in ('N', f === IB.herk! ? 'C' : 'T'),
        (n, k) in (((i, i + 1) for i in 0:49)..., (7, 0), (65, 257))
        A = randn(rng, T, trans == 'N' ? (n, k) : (k, n))
        C = fill(T(NaN), n, n)
        for j in 1:n, i in 1:n
            (uplo == 'U' ? i > j : i < j) && (C[i, j] = T(17))
        end
        compare_call(f, uplo, trans, 0.7, A, 0, C)
        bytes = IB.syrk_workspace_size(T, n, k, IB.Fast())
        @test bytes <= IB.syrk_workspace_size(T, IB.Fast())
        compare_call(f, uplo, trans, 0.7, A, 0, C, zeros(UInt8, bytes))
        actual = f(uplo, trans, 0.7, A, 0, copy(C), IB.Fast())
        for j in 1:n, i in 1:n
            if uplo == 'U' ? i > j : i < j
                @test actual[i, j] === T(17)
            else
                @test isfinite(actual[i, j])
                f === IB.herk! && i == j && @test iszero(imag(actual[i, j]))
            end
        end
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64), f in (IB.syrk!, IB.herk!)
        A, C = randn(rng, T, 7, 9), randn(rng, T, 7, 7)
        ws = zeros(UInt8, IB.syrk_workspace_size(T, 7, 9, IB.Fast()))
        compare_call(f, 'l', 'n', 0.7, strided(A), 0.2, strided(C), ws)
        compare_call(f, 'u', 'n', 0.7, strided(A), 0.2, strided(C))
        # Hermitian quick paths still write a real diagonal with alpha zero.
        if f === IB.herk!
            for i in 1:7
                C[i, i] = T <: Complex ? complex(real(C[i, i]), NaN) : C[i, i]
            end
            out = f('L', 'N', 0, fill(T(NaN), 7, 9), 1, copy(C), IB.Fast())
            @test all(isfinite, real.(diag(out)))
            @test all(iszero, imag.(diag(out)))
        end
    end
    for f in (IB.syrk!, IB.herk!)
        A, C = ones(Float32, 65, 257), zeros(65, 65)
        bytes = IB.syrk_workspace_size(Float64, 65, 257, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError f('L', 'N', 1, A, 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        compare_call(f, 'L', 'N', 1, A, 0, C, zeros(UInt8, bytes))
        for T in (Int, BigFloat)
            compare_call(f, 'L', 'N', 1, ones(T, 3, 4), 0, zeros(T, 3, 3))
        end
        @test_throws DimensionMismatch f('U', 'N', 1, A, 0, zeros(2, 2), IB.Fast())
        @test_throws ArgumentError f('X', 'N', 1, A, 0, C, IB.Fast())
    end
    @test_throws ArgumentError IB.herk!('L', 'N', 1im, ones(2, 3), 0, zeros(2, 2), IB.Fast())
    @test_throws ArgumentError IB.herk!('L', 'T', 1, ones(ComplexF64, 3, 2), 0,
                                       zeros(ComplexF64, 2, 2), IB.Fast())
    @test_throws ArgumentError IB.syrk!('L', 'C', 1, ones(ComplexF64, 3, 2), 0,
                                       zeros(ComplexF64, 2, 2), IB.Fast())
end

@testitem "Fast SYRK HERK: accuracy queries and allocation" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), f in (IB.syrk!, IB.herk!)
        for (n, k) in ((0, 3), (7, 0), (7, 9), (65, 257)),
            alg in (IB.default_algorithm(f, T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, n, k) >=
                  IB.rounding_depth(f, alg, T, n, k)
            @test IB.underflow_weight(f, IB.Fast(), T, 0.7, n, k) >=
                  IB.underflow_weight(f, alg, T, 0.7, n, k)
        end
        M = Matrix{T}
        @test isempty(allocations(f, Char, Char, Int, M, Int, M, typeof(IB.Fast())))
        @test isempty(allocations(f, Char, Char, Int, M, Int, M, Vector{UInt8}, typeof(IB.Fast())))
    end
end
