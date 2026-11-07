@testitem "Widened Fast GEMV: selection, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, BFloat16s, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    for T in (Float16, BFloat16, Float32, ComplexF16, ComplexF64), F in (Float32, Float64),
        n in ((0:49)..., 65), trans in ('N', 'T', 'C')
        alg = IB.Widened{F}(IB.Fast())
        S = promote_type(F, T)
        m = 7
        A = T.(randn(rng, m, n))
        T <: Complex && (A .+= T(im) .* T.(randn(rng, m, n)))
        rows, cols = trans == 'N' ? (m, n) : (n, m)
        x, y = T.(randn(rng, cols)), fill(T(NaN), rows)
        inner = T === BFloat16 && F === Float64 ? IB.Reference() : IB.default_algorithm(IB.gemv!, S)
        concrete = IB.Widened{F}(inner)
        bytes = IB.gemv_workspace_size(T, rows, cols, alg)
        @test bytes == IB.gemv_workspace_size(S, rows, cols, IB.Fast())
        for beta in (0, 0.3)
            initial = iszero(beta) ? y : T.(randn(rng, rows))
            expected = IB.gemv!(trans, 0.7, A, x, beta, copy(initial), concrete)
            @test isequal(IB.gemv!(trans, 0.7, A, x, beta, copy(initial), alg), expected)
            @test isequal(IB.gemv!(trans, 0.7, A, x, beta, copy(initial),
                                  zeros(UInt8, bytes), alg), expected)
        end
        out = copy(y)
        @test_throws ArgumentError IB.gemv!(trans, 1, A, x, 0, out, zeros(UInt8, bytes - 1), alg)
        @test isequal(out, y)
        @test IB.rounding_depth(IB.gemv!, alg, T, rows, cols) >=
              IB.rounding_depth(IB.gemv!, concrete, S, rows, cols)
        @test IB.underflow_weight(IB.gemv!, alg, T, 0.7, rows, cols) >=
              IB.underflow_weight(IB.gemv!, concrete, S, 0.7, rows, cols)
        @test IB.storage_roundings(IB.gemv!, alg, rows, cols) == 1
    end
    alg = IB.Widened{Float64}(IB.Fast())
    A, x, y = Float16[1 2; 3 4], Float32[2, 3], zeros(Float32, 2)
    ref = IB.Widened{Float64}(IB.Reference())
    @test IB.gemv!('N', 1, A, x, 0, copy(y), alg) == IB.gemv!('N', 1, A, x, 0, copy(y), ref)
    @test IB.gemv!(1, A', x, 0, copy(y), alg) == IB.gemv!('T', 1, A, x, 0, copy(y), ref)
    strided = view(repeat(A; inner=(2, 2)), 1:2:4, 1:2:4)
    @test IB.gemv!('C', 1, strided, x, 0, copy(y), alg) == IB.gemv!('C', 1, A, x, 0, copy(y), ref)
    @test_throws ArgumentError IB.gemv_workspace_size(Float16, -1, 2, alg)
    for T in (Float16, Float64, ComplexF16, ComplexF64)
        M, V = Matrix{T}, Vector{T}
        @test isempty(allocations(IB.gemv!, Char, Int, M, V, Int, V, typeof(alg)))
        @test isempty(allocations(IB.gemv!, Char, Int, M, V, Int, V, Vector{UInt8}, typeof(alg)))
    end
end

@testitem "Enzyme rules: widened Fast GEMV precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs, ForwardDiff
    const IB = InnerBLAS
    rng = StableRNG(20261027)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        A, x, y = reshape(Float32[1e8, 1, -1e8], 1, 3), ones(Float32, 3), zeros(Float32, 1)
        dy = zeros(Float32, 1)
        autodiff(Forward, IB.gemv!, Const('N'), Const(1), Const(A),
                 Duplicated(x, ones(Float32, 3)), Const(0), Duplicated(y, dy), Const(alg))
        @test y == dy == [1.0f0]
        for T in (Float64, ComplexF64), trans in ('N', 'T', 'C')
            A, x, y = T[1 2; 3 4], T[2, 3], T[0.5, 0.7]
            args = ((trans, Const), (0.7, Duplicated), (A, Duplicated), (x, Duplicated),
                    (0.2, Duplicated), (y, Duplicated), (alg, Const))
            test_forward(IB.gemv!, Duplicated, args...; rng)
            test_reverse(IB.gemv!, Duplicated, (trans, Const), (0.7, Active),
                         (A, Duplicated), (x, Duplicated), (0.2, Active),
                         (y, Duplicated), (alg, Const); rng)
        end
        @test ForwardDiff.derivative(a -> sum(IB.gemv!('N', a, [1.0 2.0], [2.0, 3.0],
                                                      0, [zero(a)], alg)), 0.0) == 8.0
    end
end
