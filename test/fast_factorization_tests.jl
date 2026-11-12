@testitem "Fast factorizations: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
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
            # BLAS types take the recursion (RecursiveGetrf) for small
            # matrices with as many rows as columns.
            d = IB.default_getrf(T)
            expected = d isa IB.Blocked ?
                       IB.getrf!(copy(G), zeros(Int, n), rest..., IB.RecursiveGetrf(d)) :
                       IB.getrf!(copy(G), zeros(Int, n), rest...)
            @test isequal(IB.getrf!(copy(G), zeros(Int, n), rest..., IB.Fast()), expected)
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

@testitem "Fast factorizations: getrf! by recursion" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2371)
    base = IB.GETRF_FAST_BASE
    low, top = first(IB.GETRF_FAST_COLUMNS), last(IB.GETRF_FAST_COLUMNS)
    @test IB.getrf_recursion(Float64, top, top) && IB.getrf_recursion(Float32, 3low, low)
    @test !IB.getrf_recursion(Float64, low - 1, low - 1) && !IB.getrf_recursion(Float64, low, top)
    @test !IB.getrf_recursion(ComplexF64, top, top) && !IB.getrf_recursion(ComplexF32, low, low)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for (m, n) in ((base, base), (base + 1, base + 1), (2base + 3, 2base + 3), (low, low),
                       (low + 13, low + 13), (top, top), (top + 1, top + 1), (3top, top),
                       (top, top + 5))
            G = test_randn(rng, T, m, n)
            k = min(m, n)
            ws = zeros(UInt8, IB.getrf_workspace_size(T, m, n, IB.Fast()))
            d = IB.default_getrf(T)
            for w in ((), (ws,))
                A, p, info = IB.getrf!(copy(G), zeros(Int, k), w..., IB.Fast())
                @test info == 0
                alg = IB.getrf_recursion(T, m, n) ? IB.RecursiveGetrf(d) : d
                @test isequal((A, p), IB.getrf!(copy(G), zeros(Int, k), w..., alg)[1:2])
                # The backward error: P*G = L*U within the Fast depth.
                L = tril(to_reference(A)[:, 1:k], -1)
                foreach(i -> L[i, i] = 1, 1:k)
                U = triu(to_reference(A)[1:k, :])
                PG = to_reference(G)
                for j in 1:k
                    PG[[j, p[j]], :] = PG[[p[j], j], :]
                end
                D = IB.rounding_depth(IB.getrf!, IB.Fast(), T, m, n)
                S = abs.(L) * abs.(U)
                bound = product_bound(S, D, complex_factor(T, 1, 0),
                                      IB.underflow_weight(IB.getrf!, IB.Fast(), T, m, n), T)
                @test residual_ratio(L * U - PG, bound) <= 1
            end
            # A zero column gives the info of the default.
            Z = copy(G)
            Z[:, min(3, n)] .= 0
            @test IB.getrf!(copy(Z), zeros(Int, k), IB.Fast())[3] ==
                  IB.getrf!(copy(Z), zeros(Int, k))[3]
        end
        @test IB.rounding_depth(IB.getrf!, IB.Fast(), T, top, top) >=
              IB.rounding_depth(IB.getrf!, IB.default_getrf(T), T, top, top)
        M = Matrix{T}
        @test isempty(allocations(IB.getrf!, M, Vector{Int}, Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast QR: wider blocks from order 512" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261111)
    order, nb = IB.QR_WIDE_BLOCK
    alg = IB.Fast()
    for (m, n) in ((order - 1, order + 9), (order + 9, order - 1), (4order, 8))
        @test IB.fast_qr_blocked(Float64, alg, m, n).nb == IB.DEFAULT_QR_NB
    end
    @test IB.fast_qr_blocked(Float64, alg, order, order + 1).nb == nb
    @test IB.fast_qr_blocked(Float16, alg, order, order) === IB.default_geqrf(Float16)
    for T in (Float64, ComplexF32), (m, n) in ((order + 5, order), (order, order + 3))
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        ws = zeros(UInt8, IB.geqrf_workspace_size(T, m, n, alg))
        F, tau = IB.geqrf!(copy(A), zeros(T, k), ws, alg)
        inner = IB.peeled_panel(IB.fast_qr(T, alg, m, n))
        @test inner.nb == nb
        E, et = IB.geqrf!(copy(A), zeros(T, k), ws, inner)
        @test bits_equal(F, E) && bits_equal(tau, et)
        d = IB.default_geqrf(T)
        G, gt = IB.geqrf!(copy(A), zeros(T, k), d)
        scale = sqrt(T <: Complex ? 2 : 1) * 64k * eps(real(T))
        @test maximum(abs, abs.(triu(F)[1:k, 1:k]) .- abs.(triu(G)[1:k, 1:k])) <=
              scale * maximum(abs, A) * sqrt(m)
    end
end
