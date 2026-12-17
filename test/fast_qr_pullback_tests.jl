@testitem "Fast QR pullback: explicit primal schedule and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    for T in (Float16, Float64, ComplexF64), (m,n) in ((0,0), (0,3), (5,3), (3,5), (35,34)),
        primal_workspace in (false, true), crossover in (0, 2, 64)
        policy = IB.Fast(qr_crossover=crossover)
        A = randn(rng, T, m,n)
        tau = zeros(T, min(m,n))
        pws = zeros(UInt8, IB.geqrf_workspace_size(T, m,n, policy))
        rest = primal_workspace ? (pws,) : ()
        F, tau = IB.geqrf!(A, tau, rest..., policy)
        inner = primal_workspace ? IB.fast_qr(T, policy, m, n) : IB.default_geqrf(T)
        bytes = IB.geqrf_pullback_workspace_size(T, m,n, policy; primal_workspace)
        @test bytes == IB.geqrf_pullback_workspace_size(T, m,n, inner)
        G, dt = randn(rng, T, m,n), randn(rng, T, min(m,n))
        g, t, ge, te = copy(G), copy(dt), copy(G), copy(dt)
        ws = zeros(UInt8, bytes)
        @test IB.geqrf_pullback!(F, tau, g, t, ws, policy; primal_workspace) === g
        IB.geqrf_pullback!(F, tau, ge, te, ws, inner)
        @test isequal(g, ge) && isequal(t, te)
    end
    F, tau, G, dt = [2.0 1; 0.5 3], [0.2,0.3], ones(2,2), ones(2)
    policy = IB.Fast(qr_crossover=0)
    bytes = IB.geqrf_pullback_workspace_size(Float64, 2,2, policy; primal_workspace=true)
    ws = zeros(UInt8, bytes)
    @test_throws ArgumentError IB.geqrf_pullback_workspace_size(Float64, 2,2, policy)
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, G, dt, ws, policy)
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, Float32.(G), dt, ws, policy; primal_workspace=true)
    @test_throws ArgumentError IB.geqrf_pullback!(F, tau, G, dt, zeros(UInt8, bytes-1), policy; primal_workspace=true)
    @test G == ones(2,2) && dt == ones(2)
    with_workspace(F, tau, G, dt, ws, p) = IB.geqrf_pullback!(F,tau,G,dt,ws,p; primal_workspace=true)
    without_workspace(F, tau, G, dt, ws, p) = IB.geqrf_pullback!(F,tau,G,dt,ws,p; primal_workspace=false)
    for T in (Float64, ComplexF64), f in (with_workspace, without_workspace)
        @test isempty(allocations(f, Matrix{T}, Vector{T}, Matrix{T}, Vector{T}, Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "QR finite reflector derivatives" tags = [:enzyme_factorizations, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    M = floatmax(Float64)
    function direction(z)
        A = Duplicated(reshape([1e305, 6e306, 8e306] ./ z, 3, 1),
                       reshape((M .* [-0.2, 0.99, -0.9]) ./ z, 3, 1))
        t = Duplicated(zeros(1), zeros(1))
        cfg = EnzymeRules.FwdConfig{false,false,1,false,false}()
        EnzymeRules.forward(cfg, Const(IB.geqrf!), Duplicated, A, t, Const(IB.Reference()))
        return [A.dval[2:3]; t.dval]
    end
    @test direction(1.0) ≈ direction(1e307)
    F, t = IB.geqrf!(reshape([3., 4.], 2, 1), zeros(1), IB.Reference())
    G = reshape([0.8M, 0.], 2, 1)
    ws = zeros(UInt8, IB.geqrf_pullback_workspace_size(Float64, 2, 1, IB.Reference()))
    IB.geqrf_pullback!(F, t, G, zeros(1), ws, IB.Reference())
    @test vec(G) ./ M ≈ [-0.48, -0.64]
    policy = IB.Fast(qr_crossover=0)
    for n in (63, 64, 128)
        blocked = n^3 >= IB.TASK_WORKSPACE_WORK
        expected = blocked ? IB.fast_qr_blocked(Float64, policy, n, n) : IB.default_geqrf(Float64)
        @test IB.fast_qr_pullback(Float64, policy, false, n, n) == expected
        @test IB.geqrf_pullback_workspace_size(Float64, n, n, policy; primal_workspace=false) ==
              IB.geqrf_pullback_workspace_size(Float64, n, n, expected)
    end
end
