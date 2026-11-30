@testitem "Fast generalized reductions: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils, GeneralizedCases] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261111)
    # The workspace of the reference, with which Fast agrees up to the order
    # of the sums.
    wsr = zeros(UInt8, 1 << 22)
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64),
        n in ((0:49)..., 65), itype in 1:3, uplo in ('U', 'L'), f in reductions(T)
        A = randn(rng, T, n, n)
        B = randn(rng, T, n, n) ./ T(max(n, 1))
        for j in 1:n, i in 1:n
            i == j && (B[i, j] = T(2))
            if uplo == 'U' ? i > j : i < j
                A[i, j] = T(NaN)
                B[i, j] = T(NaN)
            end
        end
        ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, n, IB.Fast()))
        expected = f(itype, uplo, copy(A), B, wsr, IB.Reference())
        out = f(itype, uplo, copy(A), B, ws, IB.Fast())
        @test rounding_close(out, expected, n)
        @test all((uplo == 'U' ? i <= j : i >= j) ? isfinite(out[i, j]) :
                  isnan(out[i, j]) for j in 1:n for i in 1:n)
        f === IB.hegst! && @test all(iszero, imag.(diag(out)))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64, BigFloat), f in (IB.sygst!, IB.hegst!), itype in 1:3
        A, B = ones(T, 3, 3), Matrix{T}(2I, 3, 3)
        ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, 3, IB.Fast()))
        @test isequal(f(itype, 'l', strided(A), strided(B), ws, IB.Fast()),
                      f(itype, 'l', copy(A), B, ws))
    end
    for T in (Float64, ComplexF64), f in (IB.sygst!, IB.hegst!)
        for itype in 1:3, alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, itype, 65) >=
                  IB.rounding_depth(f, alg, T, itype, 65)
        end
        @test isempty(allocations(f, Int, Char, Matrix{T}, Matrix{T}, Vector{UInt8}, typeof(IB.Fast())))
    end
    for f in (IB.sygst!, IB.hegst!), itype in 1:3
        A, B = ones(3, 3), Matrix{Float32}(2I, 3, 3)
        ws = zeros(UInt8, IB.hegst_workspace_size(Float64, itype, 3, IB.Fast()))
        @test_throws ArgumentError f(itype, 'U', A, B, view(ws, 1:(length(ws) - 1)), IB.Fast())
        @test A == ones(3, 3)
        @test rounding_close(f(itype, 'U', copy(A), B, ws, IB.Fast()),
                             f(itype, 'U', copy(A), B, wsr, IB.Reference()), 3)
    end
    @test_throws ArgumentError IB.hegst!(0, 'U', ones(2, 2), ones(2, 2), zeros(UInt8, 4096), IB.Fast())
end

@testitem "Fast generalized reductions: the blocked reduction from HEGST_FAST_ORDER" tags = [:other] setup = [
    TestUtils, GeneralizedCases,
] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    @test IB.HEGST_FAST_ORDER == 96 && IB.HEGST_FAST_BLOCK == 64
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in (IB.HEGST_FAST_ORDER - 1, IB.HEGST_FAST_ORDER, 131), itype in 1:3,
        uplo in ('U', 'L'), f in reductions(T)

        G = randn(rng, T, n, n)
        B = Matrix(cholesky(Hermitian(G * G' / n + I)).factors)
        uplo == 'L' && (B = Matrix(B'))
        A = randn(rng, T, n, n)
        d = IB.default_gemm(T)
        blocked = IB.Blocked(IB.HEGST_FAST_BLOCK, d, d)
        fast = IB.hegst_workspace_size(T, itype, n, IB.Fast())
        @test fast >= IB.hegst_workspace_size(T, itype, n, d)
        @test fast >= IB.hegst_workspace_size(T, itype, n, IB.Reference())
        n >= IB.HEGST_FAST_ORDER &&
            @test fast >= IB.hegst_workspace_size(T, itype, n, blocked)
        ws = zeros(UInt8, fast)
        expected = f(itype, uplo, copy(A), B, ws, n >= IB.HEGST_FAST_ORDER ? blocked : d)
        @test isequal(f(itype, uplo, copy(A), B, ws, IB.Fast()), expected)
        # Exercise profile wrapping on one real and one complex type to
        # bound compilation. These reductions retain the same composition
        # for this profile; Fast in general does not promise equal bits.
        if T in (Float64, ComplexF64)
            profile = IB.Fast(IB.gemm_profile(T, :avx512))
            wp = zeros(UInt8, IB.hegst_workspace_size(T, itype, n, profile))
            @test isequal(f(itype, uplo, copy(A), B, wp, profile), expected)
        end
        @test IB.rounding_depth(f, IB.Fast(), T, itype, n) >=
              max(IB.rounding_depth(f, d, T, itype, n),
                  IB.rounding_depth(f, IB.Reference(), T, itype, n),
                  n >= IB.HEGST_FAST_ORDER ? IB.rounding_depth(f, blocked, T, itype, n) : 0)
    end
    # Mixed operands run the reference composition within the Fast workspace.
    n = IB.HEGST_FAST_ORDER
    A, B = randn(rng, n, n), Matrix{Float32}(2I, n, n)
    ws = zeros(UInt8, IB.hegst_workspace_size(Float64, 1, n, IB.Fast()))
    @test isequal(IB.sygst!(1, 'L', copy(A), B, ws, IB.Fast()),
                  IB.sygst!(1, 'L', copy(A), B, ws, IB.Reference()))
end
