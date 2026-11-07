@testitem "Fast product pullbacks: fallback, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    fs = (IB.gemm_pullback_a!, IB.gemm_pullback_b!, IB.symm_pullback_a!,
          IB.symm_pullback_b!, IB.hemm_pullback_a!, IB.hemm_pullback_b!,
          IB.syrk_pullback!, IB.herk_pullback!)
    for f in fs
        flags = f in (IB.gemm_pullback_a!, IB.gemm_pullback_b!) ? ('n', 'n') :
                f in (IB.syrk_pullback!, IB.herk_pullback!) ? ('u', 'n') : ('l', 'u')
        for T in (Float16, Float64, ComplexF64)
            A, C, G = fill(T(0.25), 3, 3), fill(T(0.5), 3, 3), fill(T(NaN), 3, 3)
            query = f in (IB.gemm_pullback_a!, IB.gemm_pullback_b!) ? IB.gemm_pullback_workspace_size :
                    f in (IB.syrk_pullback!, IB.herk_pullback!) ? IB.syrk_pullback_workspace_size :
                    IB.symm_pullback_workspace_size
            dims = query === IB.gemm_pullback_workspace_size ? (3, 3, 3) :
                   query === IB.syrk_pullback_workspace_size ? (3, 3) : ('L', 3, 3)
            bytes = query(T, dims..., IB.Fast())
            ws = zeros(UInt8, bytes)
            @test isequal(f(flags..., 0.75, A, C, 0, copy(G), ws, IB.Fast()),
                          f(flags..., 0.75, A, C, 0, copy(G), ws))
            # A mixed operand must keep the reference fallback and storage type.
            mixed = Float32.(real.(A))
            mws = zeros(UInt8, query(promote_type(Float32, T), dims..., IB.Fast()))
            @test isequal(f(flags..., 0.75, mixed, C, 0, copy(G), mws, IB.Fast()),
                          f(flags..., 0.75, mixed, C, 0, copy(G), mws))
            S = view(repeat(A; inner=(2,2)), 1:2:6, 1:2:6)
            @test isequal(f(flags..., 0, S, C, 0.5, copy(A), ws, IB.Fast()),
                          f(flags..., 0, S, C, 0.5, copy(A), ws))
            if bytes > 0
                out = copy(A)
                @test_throws ArgumentError f(flags..., 1, A, C, 0, out, zeros(UInt8, bytes - 1), IB.Fast())
                @test out == A
            end
            if T !== Float16
                M = Matrix{T}
                @test isempty(allocations(f, Char, Char, Float64, M, M, Float64, M, Vector{UInt8}, typeof(IB.Fast())))
            end
        end
    end
end
