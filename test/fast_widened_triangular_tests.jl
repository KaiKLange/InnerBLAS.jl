@testitem "Widened Fast triangular vectors: workspace, structure and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261030)
    alg = IB.Widened{Float64}(IB.Fast())
    ref = IB.Widened{Float64}(IB.Reference())
    for T in (Float16, Float64, ComplexF16, ComplexF64), n in ((0:33)..., 65),
        uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
        A = T.(randn(rng, n, n) ./ max(n, 1))
        for j in 1:n, i in 1:n
            if (uplo == 'U' ? i > j : i < j) || (i == j && diag == 'U')
                A[i, j] = T(NaN)
            elseif i == j
                A[i, j] += 3
            end
        end
        x = T.(randn(rng, n))
        S = promote_type(Float64, T)
        concrete = IB.Widened{Float64}(IB.default_algorithm(IB.trsv!, S))
        bytes = IB.trsv_workspace_size(T, n, alg)
        @test bytes == IB.trsv_workspace_size(T, n, concrete)
        ws = zeros(UInt8, bytes)
        y = similar(x)
        for f in (IB.trsv!, IB.trmv!)
            if S === T
                # Nothing widens: the selection of Fast, at the same addresses.
                native = IB.Fast()
                @test bytes >= IB.trsv_workspace_size(T, n, native)
                expected = copy(f(uplo, trans, diag, A, copyto!(y, x), native))
                @test isequal(f(uplo, trans, diag, A, copyto!(y, x), alg), expected)
                expected = copy(f(uplo, trans, diag, A, copyto!(y, x), ws, native))
                @test isequal(f(uplo, trans, diag, A, copyto!(y, x), ws, alg), expected)
            else
                @test isequal(f(uplo, trans, diag, A, copy(x), alg),
                              f(uplo, trans, diag, A, copy(x), ref))
                @test isequal(f(uplo, trans, diag, A, copy(x), ws, alg),
                              f(uplo, trans, diag, A, copy(x), ws, concrete))
            end
            @test IB.rounding_depth(f, alg, T, n) >= IB.rounding_depth(f, concrete, S, n)
            @test IB.underflow_weight(f, alg, T, n) >= IB.underflow_weight(f, concrete, S, n)
            @test IB.storage_roundings(f, alg, n) == 1
        end
    end
    for f in (IB.trsv!, IB.trmv!)
        A, x = Float16[3 1; 0 4], Float32[2, 3]
        bytes = IB.trsv_workspace_size(Float32, 2, alg)
        @test f('U', 'N', 'N', A, copy(x), zeros(UInt8, bytes), alg) ==
              f('U', 'N', 'N', A, copy(x), ref)
        out = copy(x)
        @test_throws ArgumentError f('U', 'N', 'N', A, out, zeros(UInt8, bytes - 1), alg)
        @test out == x
        @test_throws DimensionMismatch f('U', 'N', 'N', A, ones(3), alg)
        for T in (Float16, Float64, ComplexF16, ComplexF64)
            @test isempty(allocations(f, Char, Char, Char, Matrix{T}, Vector{T}, typeof(alg)))
            @test isempty(allocations(f, Char, Char, Char, Matrix{T}, Vector{T},
                                     Vector{UInt8}, typeof(alg)))
        end
    end
    @test_throws ArgumentError IB.trsv_workspace_size(Float16, -1, alg)
end

@testitem "Enzyme rules: widened Fast triangular vector precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261031)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        A = Float32[1e8 1 -1e8; 0 1 0; 0 0 1]
        x, dx = ones(Float32, 3), ones(Float32, 3)
        autodiff(Forward, IB.trmv!, Const('U'), Const('N'), Const('N'), Const(A),
                 Duplicated(x, dx), Const(alg))
        @test x == dx == ones(Float32, 3)
        x, dx = ones(Float32, 3), ones(Float32, 3)
        autodiff(Reverse, IB.trmv!, Const, Const('U'), Const('T'), Const('N'), Const(A),
                 Duplicated(x, dx), Const(alg))
        @test dx == ones(Float32, 3)
        for f in (IB.trsv!, IB.trmv!), T in (Float64, ComplexF64), trans in ('N', 'T', 'C')
            A, x = T[3 1; 0.2 4], T[2, 3]
            test_forward(f, Duplicated, ('U', Const), (trans, Const), ('N', Const),
                         (A, Duplicated), (x, Duplicated), (alg, Const); rng)
            test_reverse(f, Duplicated, ('U', Const), (trans, Const), ('N', Const),
                         (A, Duplicated), (x, Duplicated), (alg, Const); rng)
        end
    end
end
