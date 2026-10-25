@testitem "Widened TRSM workspace bounds require dimensions" begin
    const IB = InnerBLAS
    p = IB.default_algorithm(IB.gemm!, Float64)
    ref = IB.Widened{Float64}(IB.Reference())
    @test IB.trsm_workspace_size(Float32, ref) == 0
    for inner in (p.unpacked, p.packed, p), T in (Float32, Float64)
        alg = IB.Widened{Float64}(inner)
        @test_throws ArgumentError IB.trsm_workspace_size(T, alg)
        for sided in (IB.Sided(alg, ref), IB.Sided(ref, alg),
                      IB.Widened{Float64}(IB.Sided(inner, IB.Reference())))
            @test_throws ArgumentError IB.trsm_workspace_size(T, sided)
        end
        for side in ('L', 'R')
            bytes = IB.trsm_workspace_size(T, side, 3, 3, alg)
            @test bytes >= 63 + 128 + 72
            A, B = T[3 1 2; 0 4 1; 0 0 5], ones(T, 3, 3)
            @test IB.trsm!(side, 'U', 'N', 'N', 1, A, copy(B), zeros(UInt8, bytes), alg) ==
                  IB.trsm!(side, 'U', 'N', 'N', 1, A, copy(B), ref)
        end
    end
end
