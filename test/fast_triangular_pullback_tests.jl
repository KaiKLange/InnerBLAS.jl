@testitem "Fast triangular pullbacks: fallback, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for (f, query) in ((IB.trsm_pullback!, IB.trsm_pullback_workspace_size),
                       (IB.trmm_pullback!, IB.trmm_pullback_workspace_size)),
        T in (Float16, Float64, ComplexF64), side in ('l', 'r')
        A = T[2 0; 0.25 3]
        B = fill(T(0.5), 2, 2)
        X = fill(T(0.25), 2, 2)
        G = fill(T(NaN), 2, 2)
        for mixed in (false, true), strided in (false, true), alpha in (0.0, 0.75)
            M = mixed ? Float32.(real.(A)) : copy(A)
            strided && (M = view(repeat(M; inner=(2,2)), 1:2:4, 1:2:4))
            ws = zeros(UInt8, query(promote_type(eltype(M), T), side, 2, 2, IB.Fast()))
            x, g, xe, ge = copy(X), copy(G), copy(X), copy(G)
            operand = iszero(alpha) ? fill(T(NaN), 2, 2) : B
            iszero(alpha) && fill!(M, eltype(M)(NaN))
            @test f(side, 'l', 'c', 'n', alpha, M, operand, x, 0, g, ws, IB.Fast()) === x
            f(side, 'l', 'c', 'n', alpha, M, operand, xe, 0, ge, ws)
            @test isequal(x, xe)
            @test isequal(g, ge)
        end
        ws = zeros(UInt8, query(T, side, 2, 2, IB.Fast()))
        x, g = copy(X), copy(G)
        @test_throws DimensionMismatch f(side, 'L', 'N', 'N', 1, A, B, ones(T, 3, 3), 0, g, ws, IB.Fast())
        @test_throws ArgumentError f('X', 'L', 'N', 'N', 1, A, B, x, 0, g, ws, IB.Fast())
        @test isequal(g, G) && x == X
        bytes = query(T, side, 65, 65, IB.Fast())
        if bytes > 0
            a, b, x, g = (fill(T(1), 65, 65) for _ in 1:4)
            @test_throws ArgumentError f(side, 'L', 'N', 'N', 1, a, b, x, 0, g,
                                          zeros(UInt8, bytes - 1), IB.Fast())
            @test all(isone, x) && all(isone, g)
        end
        if T !== Float16
            M = Matrix{T}
            @test isempty(allocations(f, Char, Char, Char, Char, Float64, M, M, M,
                                      Float64, M, Vector{UInt8}, typeof(IB.Fast())))
        end
    end
end
