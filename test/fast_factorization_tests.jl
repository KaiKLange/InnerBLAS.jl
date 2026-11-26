@testitem "Fast factorizations: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261110)
    # A factorization of Fast against that of the reference: the factor up to
    # the order of the sums, and the same pivots and status.
    function same_factorization(computed::Tuple, expected::Tuple, n)
        @test rounding_close(first(computed), first(expected), n)
        @test isequal(Base.tail(computed), Base.tail(expected))
    end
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
            same_factorization(IB.potrf!(uplo, copy(F), rest..., IB.Fast()),
                               IB.potrf!(uplo, copy(F), IB.Reference()), n)
        end
        for (m, k) in ((n + 2, n), (n, n + 2))
            G = randn(rng, T, m, k)
            for i in 1:n
                G[i, i] += T(n + 1)
            end
            ws = zeros(UInt8, IB.getrf_workspace_size(T, m, k, IB.Fast()))
            rest = workspace ? (ws,) : ()
            expected = IB.getrf!(copy(G), zeros(Int, n), IB.Reference())
            same_factorization(IB.getrf!(copy(G), zeros(Int, n), rest..., IB.Fast()), expected,
                               n + 2)
        end
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64)
        A = T[4 1; 1 3]
        same_factorization(IB.potrf!('l', strided(A), IB.Fast()),
                           IB.potrf!('l', copy(A), IB.Reference()), 2)
        same_factorization(IB.getrf!(strided(A), zeros(Int, 2), IB.Fast()),
                           IB.getrf!(copy(A), zeros(Int, 2), IB.Reference()), 2)
        # A failed factorization leaves the output of the reference.
        bad = T[1 2; 2 1]
        @test isequal(IB.potrf!('L', copy(bad), IB.Fast()),
                      IB.potrf!('L', copy(bad), IB.Reference()))
        singular = T[0 1; 0 2]
        @test isequal(IB.getrf!(copy(singular), zeros(Int, 2), IB.Fast()),
                      IB.getrf!(copy(singular), zeros(Int, 2), IB.Reference()))
        for (f, alg, dims) in ((IB.potrf!, IB.default_potrf(T), (129,)),
                               (IB.getrf!, IB.default_getrf(T), (129, 131)))
            @test IB.rounding_depth(f, IB.Fast(), T, dims...) == IB.rounding_depth(f, alg, T, dims...)
            @test IB.underflow_weight(f, IB.Fast(), T, dims...) == IB.underflow_weight(f, alg, T, dims...)
        end
        M = Matrix{T}
        @test isempty(allocations(IB.potrf!, Char, M, Vector{UInt8}, typeof(IB.Fast())))
        @test isempty(allocations(IB.getrf!, M, Vector{Int}, Vector{UInt8}, typeof(IB.Fast())))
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
