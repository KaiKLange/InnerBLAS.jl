@testitem "Fast triple products: selection and contracts" begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261107)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        order in ('L', 'R'), n in ((0:17)..., 49, 65),
        tv in ('N', 'T', 'C'), tu in ('N', 'T', 'C')
        m, p, q = n + 1, n + 2, n + 3
        V = randn(rng, T, tv == 'N' ? (m, p) : (p, m))
        A = randn(rng, T, p, q)
        U = randn(rng, T, tu == 'N' ? (q, n) : (n, q))
        C = fill(T(NaN), m, n)
        ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, m, p, q, n, IB.Fast()))
        expected = IB.gemm3!(order, tv, tu, 0.7, V, A, U, 0, copy(C), ws)
        @test isequal(IB.gemm3!(order, tv, tu, 0.7, V, A, U, 0, C, ws, IB.Fast()), expected)
        @test all(isfinite, C)
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Int, BigFloat, Float64, ComplexF64), order in ('l', 'r')
        V, A, U, C = ones(T, 3, 4), ones(T, 4, 5), ones(T, 5, 2), ones(T, 3, 2)
        ws = zeros(UInt8, IB.gemm3_workspace_size(T, order, 3, 4, 5, 2, IB.Fast()))
        @test IB.gemm3!(order, 'N', 'N', 1, strided(V), strided(A), strided(U),
                        2, strided(C), ws, IB.Fast()) == fill(T(22), 3, 2)
    end
    for order in ('L', 'R')
        V, A, U, C = ones(Float32, 65, 4), ones(4, 257), ones(Float32, 257, 65), zeros(65, 65)
        bytes = IB.gemm3_workspace_size(Float64, order, 65, 4, 257, 65, IB.Fast())
        @test_throws ArgumentError IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, C,
                                            zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        ws = zeros(UInt8, bytes)
        @test isequal(IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, copy(C), ws, IB.Fast()),
                      IB.gemm3!(order, 'N', 'N', 1, V, A, U, 0, C, ws))
        fill!(V, NaN); fill!(A, NaN); fill!(U, NaN); fill!(C, NaN)
        @test iszero(IB.gemm3!(order, 'N', 'N', 0, V, A, U, 0, C, ws, IB.Fast()))
    end
end

@testitem "Fast triple products: bounds and allocation" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64), order in ('L', 'R')
        for alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(IB.gemm3!, IB.Fast(), T, order, 7, 257, 9, 65) >=
                  IB.rounding_depth(IB.gemm3!, alg, T, order, 7, 257, 9, 65)
        end
    end
    for T in (Float64, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.gemm3!, Char, Char, Char, Int, M, M, M, Int,
                                 M, Vector{UInt8}, typeof(IB.Fast())))
    end
end
