@testitem "trmm!: narrow packed diagonal boundaries" tags = [:structured, :allocation] setup = [TestUtils, TrmmCases, BlockRuleCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    t = IB.RegisterTile{16,1,6,1}()
    choose = IB.trmm_left_diagonal_tile
    @test choose(t, Float32, true, IB.NoTrans(), :aarch64) isa IB.RegisterTile{4,2,6,1}
    @test choose(t, Float32, true, IB.NoTrans(), :x86_64) === t
    @test choose(t, Float32, false, IB.NoTrans(), :aarch64) === t
    @test choose(t, Float32, true, IB.Trans(), :aarch64) === t
    @test choose(t, Float64, true, IB.NoTrans(), :aarch64) === t
    other = IB.RegisterTile{16,2,6,1}()
    @test choose(other, Float32, true, IB.NoTrans(), :aarch64) === other

    rng = StableRNG(752)
    alg = IB.default_gemm(Float32).packed
    @test alg isa IB.Packed{16,1,6,1}
    for (m, n) in ((63, 5), (64, 6), (65, 7), (127, 11), (128, 12), (129, 13)),
        diag in ('N', 'U')
        A, B = trmm_operands(rng, Float32, 'L', 'L', diag, m, n)
        ws = fill(0xff, IB.trmm_workspace_size(Float32, 'L', m, n, alg))
        args = ('L', 'L', 'N', diag, -0.7f0, A)
        ref = IB.trmm!(args..., copy(B), IB.Reference())
        dest = IB.trmm!(args..., copy(B), ws, alg)
        @test bits_equal(dest, ref)
        @test dest ≈ BLAS.trmm!(args..., copy(B)) rtol=m * eps(Float32)
        @test measured_bytes(IB.trmm!, args..., dest, ws, alg) == 0
    end
end

@testitem "trmm!: narrow packed diagonal remainders and padding" tags = [:sweep, :structured] setup = [TestUtils, TrmmCases] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(753)
    alg = IB.Packed{16,1,6,1}(33, 73, 13)
    for m in 1:153, n in (1, 6, 7, 13, 14), diag in ('U', 'N')
        A, B = trmm_operands(rng, Float32, 'L', 'L', diag, m, n)
        ws = fill(0xff, IB.trmm_workspace_size(Float32, 'L', m, n, alg))
        padded = fill(Float32(NaN), m + 3, n)
        dest = copyto!(view(padded, 1:m, :), B)
        args = ('L', 'L', 'N', diag, 0.75f0, A)
        @test bits_equal(IB.trmm!(args..., dest, ws, alg), IB.trmm!(args..., B, IB.Reference()))
        @test all(isnan, view(padded, (m + 1):(m + 3), :))
    end
end
