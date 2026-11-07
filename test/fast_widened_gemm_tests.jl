@testitem "Widened Fast GEMM: selection, block rounding and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261101)
    alg = IB.Widened{Float32}(IB.Fast())
    for T in (Float16, Float32, Float64, ComplexF16),
        (m, n, k) in ((0, 3, 4), (3, 0, 4), (3, 4, 0), (3, 5, 7), (9, 7, 257), (4, 5, 513)),
        ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
        S = promote_type(Float32, T)
        A = T.(randn(rng, ta == 'N' ? (m, k) : (k, m)))
        B = T.(randn(rng, tb == 'N' ? (k, n) : (n, k)))
        T <: Complex && (A .+= T(im) .* T.(randn(rng, size(A))))
        concrete = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, S))
        bytes = IB.gemm_workspace_size(T, m, n, k, alg)
        @test bytes == IB.gemm_workspace_size(T, m, n, k, concrete)
        @test bytes <= IB.gemm_workspace_size(T, alg)
        for beta in (0, 0.3)
            C = iszero(beta) ? fill(T(NaN), m, n) : T.(randn(rng, m, n))
            for ws in (nothing, zeros(UInt8, bytes))
                args = ws === nothing ? () : (ws,)
                @test isequal(IB.gemm!(ta, tb, 0.7, A, B, beta, copy(C), args..., alg),
                              IB.gemm!(ta, tb, 0.7, A, B, beta, copy(C), args..., concrete))
            end
        end
        @test IB.storage_roundings(IB.gemm!, alg, m, n, k) >=
              IB.storage_roundings(IB.gemm!, concrete, m, n, k)
        @test IB.rounding_depth(IB.gemm!, alg, T, m, n, k) >=
              IB.rounding_depth(IB.gemm!, concrete, S, m, n, k)
        @test IB.underflow_weight(IB.gemm!, alg, T, 0.7, m, n, k) >=
              IB.underflow_weight(IB.gemm!, concrete, S, 0.7, m, n, k)
    end
    for T in (Float16, ComplexF16)
        A, B = T.(randn(rng, 65, 257)), T.(randn(rng, 257, 65))
        C = zeros(T, 65, 65)
        concrete = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, promote_type(T, Float32)))
        bytes = IB.gemm_workspace_size(T, 65, 65, 257, alg)
        ws = zeros(UInt8, bytes)
        @test isequal(IB.gemm!('N', 'N', 1, A, B, 0, copy(C), ws, alg),
                      IB.gemm!('N', 'N', 1, A, B, 0, copy(C), ws, concrete))
        @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, B, 0, C, ws[1:(end - 1)], alg)
        @test all(iszero, C)
    end
    A, B, C = Float16[1 2; 3 4], ones(Float64, 2, 2), zeros(Float64, 2, 2)
    ref = IB.Widened{Float32}(IB.Reference())
    @test IB.gemm!('N', 'N', 1, A, B, 0, copy(C), alg) ==
          IB.gemm!('N', 'N', 1, A, B, 0, copy(C), ref)
    for T in (Float16, Float64, ComplexF16, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.gemm!, Char, Char, Int, M, M, Int, M, typeof(alg)))
        @test isempty(allocations(IB.gemm!, Char, Char, Int, M, M, Int, M,
                                 Vector{UInt8}, typeof(alg)))
    end
end

@testitem "Enzyme rules: widened Fast GEMM precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261102)
    alg = IB.Widened{Float64}(IB.Fast())
    A, B, C = reshape(Float32[1e8, 1, -1e8], 1, 3), ones(Float32, 3, 1), zeros(Float32, 1, 1)
    dC = zeros(Float32, 1, 1)
    autodiff(Forward, IB.gemm!, Const('N'), Const('N'), Const(1), Const(A),
             Duplicated(B, ones(Float32, 3, 1)), Const(0), Duplicated(C, dC), Const(alg))
    @test C == dC == ones(Float32, 1, 1)
    A, B, C = Float32[1e8 0; 1 1; -1e8 0], ones(Float32, 2, 1), zeros(Float32, 3, 1)
    dB, dC = zeros(Float32, 2, 1), ones(Float32, 3, 1)
    autodiff(Reverse, IB.gemm!, Const, Const('N'), Const('N'), Const(1), Const(A),
             Duplicated(B, dB), Const(0), Duplicated(C, dC), Const(alg))
    @test dB == ones(Float32, 2, 1)
    C, dC = reshape(Float32[1e8, 1, -1e8], 3, 1), ones(Float32, 3, 1)
    derivatives = only(autodiff(Reverse, IB.gemm!, Const, Const('N'), Const('N'),
                                Const(0), Const(zeros(Float32, 3, 1)),
                                Const(zeros(Float32, 1, 1)), Active(1.0),
                                Duplicated(C, dC), Const(alg)))
    @test derivatives[6] == 1.0
    for T in (Float64, ComplexF64), ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
        A, B, C = T[1 2; 3 4], T[2 3; 4 5], T[0.5 0.7; 0.2 0.4]
        test_forward(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (0.7, Duplicated),
                     (A, Duplicated), (B, Duplicated), (0.2, Duplicated),
                     (C, Duplicated), (alg, Const); rng)
        test_reverse(IB.gemm!, Duplicated, (ta, Const), (tb, Const), (0.7, Active),
                     (A, Duplicated), (B, Duplicated), (0.2, Active),
                     (C, Duplicated), (alg, Const); rng)
    end
end
