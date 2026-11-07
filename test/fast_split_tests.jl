@testitem "Split Fast: fallbacks, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.Split(IB.Fast())
    for T in (Float16, Float64, ComplexF64), S in (Float32, T),
        f in (IB.sycong!, IB.hecong!), trans in ('N', f === IB.hecong! ? 'C' : 'T'),
        n in (0, 1, 7)
        A = fill(S(0.25), 3, 3)
        U = fill(T(0.5), trans == 'N' ? (n, 3) : (3, n))
        C = fill(T(NaN), n, n)
        R = promote_type(S, T)
        concrete = IB.Split(IB.default_algorithm(f, A, U, C))
        bytes = IB.sycong_workspace_size(R, trans, 3, n, alg)
        @test bytes == IB.sycong_workspace_size(R, trans, 3, n,
                                               IB.Split(IB.default_algorithm(IB.gemm!, R)))
        expected = f('U', trans, 'L', 0.7, A, U, 0, copy(C), zeros(UInt8, bytes), concrete)
        @test isequal(f('U', trans, 'L', 0.7, A, U, 0, copy(C), zeros(UInt8, bytes), alg), expected)
        @test IB.rounding_depth(f, alg, R, 3, n) >= IB.rounding_depth(f, concrete, R, 3, n)
        out = copy(C)
        @test_throws ArgumentError f('U', trans, 'L', 0.7, A, U, 0, out,
                                     zeros(UInt8, bytes - 1), alg)
        @test isequal(out, C)
    end
    @test_throws ArgumentError IB.sycong!('U', 'T', 'U', 1, ones(Int, 2, 2),
        ones(Int, 2, 2), 0, zeros(Int, 2, 2), zeros(UInt8, 4096), alg)
    @test_throws ArgumentError IB.sycong_workspace_size(Float64, 'T', -1, 2, alg)
    for T in (Float64, ComplexF64), f in (IB.sycong!, IB.hecong!)
        M = Matrix{T}
        @test isempty(allocations(f, Char, Char, Char, Int, M, M, Int, M,
                                 Vector{UInt8}, typeof(alg)))
    end
end
