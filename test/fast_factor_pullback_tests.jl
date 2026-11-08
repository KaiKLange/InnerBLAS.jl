@testitem "Fast factor pullbacks: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    strided(A) = view(repeat(A; inner=(2,2)), 1:2:2size(A, 1), 1:2:2size(A, 2))
    for T in (Float16, Float64, ComplexF64), n in (0, 2, 65), views in (false, true)
        F = zeros(T, n, n)
        for i in 1:n
            F[i,i] = T(2)
        end
        views && (F = strided(F))
        piv = collect(1:n)
        for (f, prefix, query, dims) in
            ((IB.potrf_pullback!, ('l', F), IB.potrf_pullback_workspace_size, (n,)),
             (IB.getrf_pullback!, (F, piv), IB.getrf_pullback_workspace_size, (n,n)))
            G = fill(T(0.25), n,n)
            ws = zeros(UInt8, query(T, dims..., IB.Fast()))
            @test isequal(f(prefix..., copy(G), ws, IB.Fast()), f(prefix..., copy(G), ws))
            before = copy(G)
            @test_throws ArgumentError f(prefix..., G, zeros(UInt8, length(ws)-1), IB.Fast())
            @test isequal(G, before)
        end
        for (f, prefix, query) in
            ((IB.potrs_pullback!, ('l', F), IB.potrs_pullback_workspace_size),
             (IB.getrs_pullback!, ('c', F, piv), IB.getrs_pullback_workspace_size))
            X, G, H = fill(T(0.5), n,2), fill(T(0.25), n,2), fill(T(NaN), n,n)
            ws = zeros(UInt8, query(T, n, 2, IB.Fast()))
            g, h, ge, he = copy(G), copy(H), copy(G), copy(H)
            @test f(prefix..., X, g, 0, h, ws, IB.Fast()) === g
            f(prefix..., X, ge, 0, he, ws)
            @test isequal(g, ge) && isequal(h, he)
            @test_throws ArgumentError f(prefix..., X, G, 0, H, zeros(UInt8, length(ws)-1), IB.Fast())
            @test all(==(T(0.25)), G) && all(isnan, H)
        end
    end
    for T in (Float64, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.potrf_pullback!, Char, M, M, Vector{UInt8}, typeof(IB.Fast())))
        @test isempty(allocations(IB.getrf_pullback!, M, Vector{Int}, M, Vector{UInt8}, typeof(IB.Fast())))
        @test isempty(allocations(IB.potrs_pullback!, Char, M, M, M, T, M, Vector{UInt8}, typeof(IB.Fast())))
        @test isempty(allocations(IB.getrs_pullback!, Char, M, Vector{Int}, M, M, T, M, Vector{UInt8}, typeof(IB.Fast())))
    end
    F, X, G, H = [2.0 0; 0 3], ones(2,1), ones(2,1), ones(2,2)
    ws = zeros(UInt8, IB.getrs_pullback_workspace_size(Float64, 2, 1, IB.Fast()))
    @test_throws ArgumentError IB.getrs_pullback!('N', F, [1,3], X, G, 0, H, ws, IB.Fast())
    @test G == ones(2,1) && H == ones(2,2)
    @test_throws ArgumentError IB.potrs_pullback!('L', F, Float32.(X), G, 0, H, ws, IB.Fast())
    @test G == ones(2,1) && H == ones(2,2)
end

@testitem "Fast factor pullbacks: Fast steps on random factors" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    # Fast runs Fast steps, which can change the bits: the cotangents agree
    # with those of the default within a bound of the order. A profile does
    # not change a direct pullback.
    close_to(x, y, n, T) = norm(x - y) <= 64 * n * eps(real(T)) * max(norm(y), floatmin(real(T)))
    for T in (Float32, Float64, ComplexF64), n in (1, 9, 40, 130)
        fast = IB.Fast()
        profiled = IB.Fast(IB.gemm_profile(T, :avx2))
        Y = test_randn(rng, T, n, n)
        A = Y * Y' + T(n) * I
        G = test_randn(rng, T, n, n)
        for u in ('L', 'U')
            F = copy(A)
            @test IB.potrf!(u, F)[2] == 0
            for (f, query) in ((IB.potrf_pullback!, IB.potrf_pullback_workspace_size),
                               (IB.potri_pullback!, IB.potri_pullback_workspace_size))
                ws = zeros(UInt8, query(T, n, fast))
                r = f(u, F, copy(G), ws, fast)
                @test close_to(r, f(u, F, copy(G), ws), n, T)
                @test bits_equal(f(u, F, copy(G), ws, profiled), r)
            end
            r = 3
            X, X̄ = test_randn(rng, T, n, r), test_randn(rng, T, n, r)
            ws = zeros(UInt8, IB.potrs_pullback_workspace_size(T, n, r, fast))
            g, h = copy(X̄), fill(T(NaN), n, n)
            ge, he = copy(X̄), fill(T(NaN), n, n)
            IB.potrs_pullback!(u, F, X, g, 0, h, ws, fast)
            IB.potrs_pullback!(u, F, X, ge, 0, he, ws)
            mask = u == 'L' ? tril(trues(n, n)) : triu(trues(n, n))
            @test close_to(g, ge, n, T) && close_to(h[mask], he[mask], n, T)
            @test all(isnan, h[.!mask])
            Z = test_randn(rng, T, n, n) ./ sqrt(real(T)(n)) + T(3) * I
            Z = u == 'L' ? tril(Z) : triu(Z)
            @test IB.trtri!(u, 'N', Z)[2] == 0
            ws = zeros(UInt8, IB.trtri_pullback_workspace_size(T, n, fast))
            r = IB.trtri_pullback!(u, 'N', Z, copy(G), ws, fast)
            @test close_to(r, IB.trtri_pullback!(u, 'N', Z, copy(G), ws), n, T)
        end
        M = test_randn(rng, T, n, n) + T(n) * I
        F, ipiv = copy(M), zeros(Int, n)
        @test IB.getrf!(F, ipiv)[3] == 0
        ws = zeros(UInt8, IB.getrf_pullback_workspace_size(T, n, n, fast))
        r = IB.getrf_pullback!(F, ipiv, copy(G), ws, fast)
        @test close_to(r, IB.getrf_pullback!(F, ipiv, copy(G), ws), n, T)
        for tr in ('N', 'T', 'C')
            r = 3
            X, X̄ = test_randn(rng, T, n, r), test_randn(rng, T, n, r)
            ws = zeros(UInt8, IB.getrs_pullback_workspace_size(T, n, r, fast))
            g, h, ge, he = copy(X̄), zeros(T, n, n), copy(X̄), zeros(T, n, n)
            IB.getrs_pullback!(tr, F, ipiv, X, g, 0, h, ws, fast)
            IB.getrs_pullback!(tr, F, ipiv, X, ge, 0, he, ws)
            @test close_to(g, ge, n, T) && close_to(h, he, n, T)
        end
    end
end
