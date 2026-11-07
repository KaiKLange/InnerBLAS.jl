@testitem "Fast Sided: execution, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    for T in (Float16, Float64, ComplexF64),
        policy in (IB.Sided(IB.Fast(), IB.Reference()),
                   IB.Sided(IB.Reference(), IB.Fast()),
                   IB.Sided(IB.Fast(), IB.Sided(IB.Reference(), IB.Fast()))),
        side in ('L', 'R'), k in (0, 1, 7, 49, 257)
        m, n = side == 'L' ? (k, 3) : (3, k)
        A = randn(rng, T, k, k) ./ max(k, 1)
        for i in 1:k
            A[i, i] += 3
        end
        B = randn(rng, T, m, n)
        selected = side == 'L' ? policy.left : policy.right
        bytes = IB.trsm_workspace_size(T, side, m, n, policy)
        @test bytes == IB.trsm_workspace_size(T, side, m, n, selected)
        @test bytes <= IB.trsm_workspace_size(T, policy)
        for trans in ('N', 'T', 'C'), unit in ('N', 'U')
            expected = IB.trsm!(side, 'U', trans, unit, 0.7, A, copy(B), selected)
            @test isequal(IB.trsm!(side, 'U', trans, unit, 0.7, A, copy(B), policy), expected)
            @test isequal(IB.trsm!(side, 'U', trans, unit, 0.7, A, copy(B),
                                  zeros(UInt8, bytes), policy), expected)
        end
        if bytes > 0
            out = copy(B)
            @test_throws ArgumentError IB.trsm!(side, 'U', 'N', 'N', 1, A, out,
                                                zeros(UInt8, bytes - 1), policy)
            @test isequal(out, B)
        end
        @test IB.rounding_depth(IB.trsm!, policy, T, k) ==
              IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
    end
    policy = IB.Sided(IB.Fast(), IB.Fast())
    A = Float32[3 1; 0 4]
    B = ones(2, 2)
    @test isequal(IB.trsm!('L', 'U', 'N', 'N', 1, A, copy(B), policy),
                  IB.trsm!('L', 'U', 'N', 'N', 1, A, copy(B), IB.Reference()))
    for T in (Float64, ComplexF64)
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M, typeof(policy)))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M,
                                 Vector{UInt8}, typeof(policy)))
    end
end
