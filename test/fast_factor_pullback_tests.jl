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
