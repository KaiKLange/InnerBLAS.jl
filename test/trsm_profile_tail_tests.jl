@testitem "trsm!: profiled left tiles with a partial column group" tags = [:structured, :allocation] setup = [TestUtils, TrsmCases, BlockRuleCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(755)
    for w in 1:6
        t = IB.RegisterTile{8,4,w,2}()
        @test IB.trsm_left_tail(t, Val(6), Float64) ===
              (w == 6 ? t : IB.RegisterTile{8,1,w,2}())
        @test IB.trsm_left_tail(t, Val(6), Float32) === t
        @test IB.trsm_left_tail(t, Val(8), Float64) === t
    end
    function check(T, m, n, uplo, diag, fa, trans)
        A, B = trsm_operands(rng, T, 'L', uplo, diag, m, n)
        B[end, :] .= -zero(T)
        p = IB.gemm_profile(T, :avx512).packed
        α = T(-0.75)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, p))
        C = copy(B)
        args = (Val(true), uplo == 'U', fa, diag == 'U', α, A, C, ws, p)
        @test IB.trsm_checked!(args...) === C
        @test bits_equal(C, IB.trsm!('L', uplo, trans, diag, α, A, copy(B), IB.Reference()))
        @test C ≈ BLAS.trsm('L', uplo, trans, diag, α, A, B) rtol=16m * eps(T)
        @test measured_bytes(IB.trsm_checked!, args...) == 0
    end
    for n in 1:49
        widths = Int[]
        IB.trsm_left_groups(IB.RegisterTile{8,1,16,1}(), n) do tile, j
            @test j == sum(widths) + 1
            push!(widths, typeof(tile).parameters[3])
        end
        @test all(w -> w <= 8 || w == 16, widths)
        @test sum(widths) == n
    end
    for n in 6:11
        check(Float64, 257, n, 'L', 'N', IB.NoTrans(), 'N')
        check(Float64, 95, n, 'L', 'U', IB.Trans(), 'T')
    end
end

@testitem "trsm!: profiled left row and column remainders" tags = [:structured, :sweep] setup = [TestUtils, TrsmCases] begin
    using StableRNGs
    const IB = InnerBLAS
    function check(T)
        rng = StableRNG(756)
        p = IB.gemm_profile(T, :avx512).packed
        W = IB.lanes_of(T, 64)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', 12W + 1, 18, p))
        u = IB.gemm_profile(T, :avx512).trsm.left.unpacked
        for n in 1:49, uplo in ('L', 'U')
            A, B = trsm_operands(rng, T, 'L', uplo, 'N', 63, n)
            ref = IB.trsm!('L', uplo, 'N', 'N', T(0.75), A, copy(B), IB.Reference())
            IB.trsm_checked!(Val(true), uplo == 'U', IB.NoTrans(), false, T(0.75), A, B,
                             nothing, u)
            @test bits_equal(B, ref)
        end
        for m in 0:(12W + 1), n in 1:18
            uplo = isodd(n + m) ? 'L' : 'U'
            diag = isodd(m) ? 'U' : 'N'
            A, B = trsm_operands(rng, T, 'L', uplo, diag, m, n)
            α = T(0.75)
            ref = IB.trsm!('L', uplo, 'N', diag, α, A, copy(B), IB.Reference())
            IB.trsm_checked!(Val(true), uplo == 'U', IB.NoTrans(), diag == 'U', α, A, B, ws, p)
            @test bits_equal(B, ref)
        end
    end
    check(Float32)
    check(Float64)
end
