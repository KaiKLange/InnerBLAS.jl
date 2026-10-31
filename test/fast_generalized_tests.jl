@testitem "Fast generalized reductions: contracts and allocation" setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261111)
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64),
        n in ((0:49)..., 65), itype in 1:3, uplo in ('U', 'L'), f in (IB.sygst!, IB.hegst!)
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
        expected = f(itype, uplo, copy(A), B, ws)
        out = f(itype, uplo, copy(A), B, ws, IB.Fast())
        @test isequal(out, expected)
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
        @test isequal(f(itype, 'U', copy(A), B, ws, IB.Fast()), f(itype, 'U', copy(A), B, ws))
    end
    @test_throws ArgumentError IB.hegst!(0, 'U', ones(2, 2), ones(2, 2), zeros(UInt8, 4096), IB.Fast())
end
