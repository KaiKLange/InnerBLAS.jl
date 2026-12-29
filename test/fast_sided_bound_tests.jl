@testitem "Fast Sided workspace bounds include GEMM updates" tags = [:other] begin
    const IB = InnerBLAS
    T = Float32
    p = IB.gemm_profile(T, :default)
    g = p.bysize
    # A profile with small packed blocks for both solves and the default
    # blocks for the GEMM updates of the unsolved rows or columns.
    solve = IB.BySize(p.unpacked, IB.Packed{16,1,6,1}(16, 256, 6),
                      g.a_columns, g.a_rows, g.both)
    profile = IB.GemmProfile(:measured, p.unpacked, p.packed, g, IB.Sided(solve, solve))
    fast, ref = IB.Fast(profile), IB.Reference()
    left = IB.Sided(fast, ref)
    right = IB.Sided(ref, IB.Sided(ref, fast))
    # Both shapes take the blocks on every architecture. Each update
    # needs more space than the solve alone.
    for (alg, side, m, n) in ((left, 'L', 4096, 1024), (right, 'R', 896, 896))
        bytes = IB.trsm_workspace_size(T, side, m, n, alg)
        @test bytes == IB.trsm_workspace_size(T, side, m, n, fast)
        @test bytes > IB.trsm_workspace_size(T, solve)
        @test bytes <= IB.trsm_workspace_size(T, alg)
    end
    # The left solve at this order also takes the blocks on x86-64.
    @test IB.trsm_workspace_size(T, 'L', 896, 896, left) <= IB.trsm_workspace_size(T, left)
    @test IB.trsm_workspace_size(T, IB.Sided(right, left)) == 0
end
