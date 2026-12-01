@testitem "Fast SYRK HERK: selection and structural contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261031)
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
        return out
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        f in (T <: Real ? (IB.syrk!,) : (IB.syrk!, IB.herk!)), uplo in ('U', 'L'),
        trans in ('N', f === IB.herk! ? 'C' : 'T'),
        (n, k) in (((i, i + 1) for i in 0:49)..., (7, 0), (65, 257))
        A = randn(rng, T, trans == 'N' ? (n, k) : (k, n))
        C = fill(T(NaN), n, n)
        for j in 1:n, i in 1:n
            (uplo == 'U' ? i > j : i < j) && (C[i, j] = T(17))
        end
        actual = compare_call(f, uplo, trans, 0.7, A, 0, C)
        bytes = IB.syrk_workspace_size(T, n, k, IB.Fast())
        @test bytes <= IB.syrk_workspace_size(T, IB.Fast())
        compare_call(f, uplo, trans, 0.7, A, 0, C, zeros(UInt8, bytes))
        @test all((uplo == 'U' ? i <= j : i >= j) ? isfinite(actual[i, j]) :
                  actual[i, j] === T(17) for j in 1:n, i in 1:n)
        f === IB.herk! && @test all(iszero, imag.(diag(actual)))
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

@testitem "Fast SYRK HERK: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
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
        @test isempty(allocations(f, Char, Char, Int, M, Int, M, Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast SYRK HERK GEMMT: the triangle by inner products" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    inside(uplo, i, j) = uplo == 'U' ? i <= j : i >= j
    for T in (Float32, Float64, ComplexF32, ComplexF64), herm in (T <: Real ? (false,) : (false, true)),
        uplo in ('U', 'L'), n in (1, 2, 4, 5, 8, 13, 32, 33), k in (255, 256, 300, 512, 600)

        trans = herm ? 'C' : 'T'
        f = herm ? IB.herk! : IB.syrk!
        dots = IB.rank_k_dots(IB.Fast(), IB.op_flag(trans, T), IB.NoTrans(), T, n, k,
                              zeros(T, 1, 1))
        @test dots == (k >= 256 && n <= 32 && (T !== Float64 || n <= 4 || k >= 512))
        A = randn(rng, T, k, n)
        C0 = randn(rng, T, n, n)
        for (α, β) in ((0.7, 0.0), (-1.3, 0.4))
            Cin = iszero(β) ? fill(T(NaN), n, n) : copy(C0)
            for j in 1:n, i in 1:n
                inside(uplo, i, j) || (Cin[i, j] = T(17))
            end
            product = if dots
                IB.gemm!(trans, 'N', α, A, A, β, copy(Cin), IB.Fast())
            else
                f(uplo, trans, α, A, β, copy(Cin))
            end
            expected = copy(Cin)
            for j in 1:n, i in 1:n
                inside(uplo, i, j) || continue
                value = product[i, j]
                expected[i, j] = dots && herm && i == j ? complex(real(value), zero(real(T))) : value
            end
            ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, IB.Fast()))
            for C in (f(uplo, trans, α, A, β, copy(Cin), IB.Fast()),
                      f(uplo, trans, α, A, β, copy(Cin), ws, IB.Fast()),
                      f(uplo, trans, α, A, β, copy(Cin), IB.Fast(IB.gemm_profile(T, :avx512))))
                @test bits_equal(C, expected)
            end
            herm && continue
            # gemmt! with a second operand by columns.
            B = randn(rng, T, k, n)
            product = dots ? IB.gemm!(trans, 'N', α, A, B, β, copy(Cin), IB.Fast()) :
                      IB.gemmt!(uplo, trans, 'N', α, A, B, β, copy(Cin))
            C = IB.gemmt!(uplo, trans, 'N', α, A, B, β, copy(Cin), IB.Fast())
            @test all(bits_equal(C[i, j], inside(uplo, i, j) ? product[i, j] : T(17))
                      for j in 1:n, i in 1:n)
        end
    end
    # Strided operands and mixed types keep the default.
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    A, C = randn(rng, 300, 4), randn(rng, 4, 4)
    @test isequal(IB.syrk!('L', 'T', 1, strided(A), 0.5, copy(C), IB.Fast()),
                  IB.syrk!('L', 'T', 1, strided(A), 0.5, copy(C),
                           IB.default_algorithm(IB.syrk!, strided(A), C)))
    @test isequal(IB.syrk!('L', 'T', 1, Float32.(A), 0.5, copy(C), IB.Fast()),
                  IB.syrk!('L', 'T', 1, Float32.(A), 0.5, copy(C),
                           IB.default_algorithm(IB.syrk!, Float32.(A), C)))
    # α == 0 scales the triangle without reading A.
    @test isequal(IB.syrk!('U', 'T', 0, fill(NaN, 300, 4), 2, copy(C), IB.Fast()),
                  IB.syrk!('U', 'T', 0, fill(NaN, 300, 4), 2, copy(C), IB.Reference()))
end
