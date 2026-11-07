@testitem "Fast inverse pullbacks: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float16, Float64, ComplexF64), n in (0, 1, 17, 65), u in ('u', 'l'),
        views in (false, true)
        F = zeros(T, n,n)
        for i in 1:n
            F[i,i] = T(2)
        end
        views && (F = view(repeat(F; inner=(2,2)), 1:2:2n, 1:2:2n))
        for (f, prefix, query) in
            ((IB.trtri_pullback!, (u, 'n', F), IB.trtri_pullback_workspace_size),
             (IB.trtri_pullback!, (u, 'u', F), IB.trtri_pullback_workspace_size),
             (IB.potri_pullback!, (u, F), IB.potri_pullback_workspace_size))
            G = fill(T(0.25), n,n)
            ws = zeros(UInt8, query(T, n, IB.Fast()))
            @test isequal(f(prefix..., copy(G), ws, IB.Fast()), f(prefix..., copy(G), ws))
            @test_throws ArgumentError f(prefix..., G, zeros(UInt8, length(ws)-1), IB.Fast())
            @test all(==(T(0.25)), G)
        end
    end
    for T in (Float64, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.trtri_pullback!, Char, Char, M, M, Vector{UInt8}, typeof(IB.Fast())))
        @test isempty(allocations(IB.potri_pullback!, Char, M, M, Vector{UInt8}, typeof(IB.Fast())))
    end
    for (f, prefix, query) in ((IB.trtri_pullback!, ('L','N'), IB.trtri_pullback_workspace_size),
                               (IB.potri_pullback!, ('L',), IB.potri_pullback_workspace_size))
        F, G = Float32[2 0; 0 3], ones(2,2)
        ws = zeros(UInt8, query(Float64, 2, IB.Fast()))
        @test isequal(f(prefix..., F, copy(G), ws, IB.Fast()), f(prefix..., F, copy(G), ws))
        @test_throws DimensionMismatch f(prefix..., ones(2,3), G, ws, IB.Fast())
        @test G == ones(2,2)
    end
end
