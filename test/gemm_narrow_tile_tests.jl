# The columns left after the groups of a one-vector tile take tiles of
# several vectors, at most the lanes of one iteration: a tile of many columns
# and wide vectors runs every shape that its constructor accepts.

@testitem "gemm!: one-vector tiles of many columns on the columns left over" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5)
    for (T, alg) in ((Float64, IB.Unpacked{16,1,17,1,16}()), (Float64, IB.Unpacked{32,1,9,1,32}()),
                     (Float32, IB.Unpacked{64,1,5,1,64}()), (Float64, IB.Unpacked{8,1,33,1,8}()))
        W, NR = typeof(alg).parameters[1], typeof(alg).parameters[3]
        for m in W * (IB.MAX_ITERATION_LANES ÷ W) .+ (-1, 0, 1, W), left in (1, 2)
            n, k = NR + left, 3
            A, B = randn(rng, T, m, k), randn(rng, T, k, n)
            ref = IB.gemm!('N', 'N', 1, A, B, 0, zeros(T, m, n), IB.Reference())
            @test bits_equal(IB.gemm!('N', 'N', 1, A, B, 0, zeros(T, m, n), alg), ref)
        end
    end
end
