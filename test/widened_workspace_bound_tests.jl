@testitem "Widened TRSM workspace bounds require dimensions" tags = [:other] begin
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

@testitem "SYMM workspace minimum and widened bounds" tags = [:other] begin
    const IB = InnerBLAS
    never = IB.PackThreshold(typemax(Int), typemax(Int), typemax(Int), 0)
    custom = IB.BySize(IB.Unpacked{64,1,1,1}(),
                       IB.Packed{64,1,1,1}(64, 1, 1), never, never, never)
    for inner in (custom, IB.default_gemm(Float64)), side in ('L', 'R'),
        order in (0, 1, 32, 181, 256)
        m, n = side == 'L' ? (order, 1) : (1, order)
        alg = IB.Widened{Float64}(inner)
        bytes = IB.symm_workspace_size(Float32, side, m, n, alg)
        @test bytes <= IB.symm_workspace_size(Float32, alg)
        @test bytes == IB.gemm_workspace_size(Float64, m, n, order, inner.packed)
    end
    for f in (IB.symm!, IB.hemm!), side in ('L', 'R'), offset in (0, 1, 63)
        m, n = 32, 8
        order = side == 'L' ? m : n
        A, B = ones(order, order), ones(m, n)
        alg = IB.default_gemm(Float64)
        minimum = IB.symm_minimum_workspace(:symm!, Float64, side, m, n, alg)
        recommended = IB.symm_workspace_size(Float64, side, m, n, alg)
        for bytes in unique((minimum, recommended))
            backing = fill(0xa5, offset + bytes + 1)
            ws = view(backing, (offset + 1):(offset + bytes))
            C = fill(NaN, m, n)
            f(side, 'U', 1, A, B, 0, C, ws, IB.Fast())
            @test C == fill(Float64(order), m, n)
            @test all(==(0xa5), view(backing, 1:offset))
            @test backing[end] == 0xa5
        end
        @test_throws ArgumentError f(side, 'U', 1, A, B, 0, zeros(m, n),
                                    zeros(UInt8, minimum - 1), IB.Fast())
    end
end
