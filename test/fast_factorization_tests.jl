@testitem "Fast factorizations: contracts and allocation" setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261110)
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64),
        n in ((0:49)..., 65, 129), workspace in (false, true)
        R = randn(rng, T, n, n)
        A = R * R' + T(n + 1) * I
        ws = zeros(UInt8, IB.potrf_workspace_size(T, n, IB.Fast()))
        rest = workspace ? (ws,) : ()
        for uplo in ('U', 'L')
            F = copy(A)
            for j in 1:n, i in 1:n
                (uplo == 'U' ? i > j : i < j) && (F[i, j] = T(NaN))
            end
            @test isequal(IB.potrf!(uplo, copy(F), rest..., IB.Fast()),
                          IB.potrf!(uplo, copy(F), rest...))
        end
        for (m, k) in ((n + 2, n), (n, n + 2))
            G = randn(rng, T, m, k)
            for i in 1:n
                G[i, i] += T(n + 1)
            end
            ws = zeros(UInt8, IB.getrf_workspace_size(T, m, k, IB.Fast()))
            rest = workspace ? (ws,) : ()
            @test isequal(IB.getrf!(copy(G), zeros(Int, n), rest..., IB.Fast()),
                          IB.getrf!(copy(G), zeros(Int, n), rest...))
        end
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64)
        A = T[4 1; 1 3]
        @test isequal(IB.potrf!('l', strided(A), IB.Fast()), IB.potrf!('l', copy(A)))
        @test isequal(IB.getrf!(strided(A), zeros(Int, 2), IB.Fast()),
                      IB.getrf!(copy(A), zeros(Int, 2)))
        bad = T[1 2; 2 1]
        @test isequal(IB.potrf!('L', copy(bad), IB.Fast()), IB.potrf!('L', copy(bad)))
        singular = T[0 1; 0 2]
        @test isequal(IB.getrf!(copy(singular), zeros(Int, 2), IB.Fast()),
                      IB.getrf!(copy(singular), zeros(Int, 2)))
        for (f, alg, dims) in ((IB.potrf!, IB.default_potrf(T), (129,)),
                               (IB.getrf!, IB.default_getrf(T), (129, 131)))
            @test IB.rounding_depth(f, IB.Fast(), T, dims...) == IB.rounding_depth(f, alg, T, dims...)
            @test IB.underflow_weight(f, IB.Fast(), T, dims...) == IB.underflow_weight(f, alg, T, dims...)
        end
        M = Matrix{T}
        for rest in ((), (Vector{UInt8},))
            @test isempty(allocations(IB.potrf!, Char, M, rest..., typeof(IB.Fast())))
            @test isempty(allocations(IB.getrf!, M, Vector{Int}, rest..., typeof(IB.Fast())))
        end
    end
    A = Matrix{Float64}(I, 129, 129)
    for (f, args, bytes) in ((IB.potrf!, ('U', A), IB.potrf_workspace_size(Float64, 129, IB.Fast())),
                             (IB.getrf!, (A, zeros(Int, 129)), IB.getrf_workspace_size(Float64, 129, 129, IB.Fast())))
        @test bytes > 0
        @test_throws ArgumentError f(args..., zeros(UInt8, bytes - 1), IB.Fast())
        @test A == I
    end
    @test_throws ArgumentError IB.potrf!('L', ones(Int, 2, 2), IB.Fast())
    @test_throws ArgumentError IB.getrf!(ones(2, 2), zeros(Int32, 2), IB.Fast())
end
