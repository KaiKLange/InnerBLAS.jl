# Exact zeros of the complex transposed left products of trmm!. A sum that is
# exactly zero, by cancellation or of zero terms of mixed sign, has the sign
# that the reference order gives it: random data never produces such a sum,
# so these inputs hold small integers, and real data in complex arrays, whose
# imaginary parts are sums of zero products.

@testitem "trmm!: exact zeros of complex transposed left products have the reference signs" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(41)
    for T in (ComplexF32, ComplexF64), m in (1, 4, 5, 8, 9, 16, 17, 40, 70), n in (1, 5, 13)
        R = real(T)
        inputs = ((T.(rand(rng, -2:2, m, m), rand(rng, -2:2, m, m)),
                   T.(rand(rng, -2:2, m, n), rand(rng, -2:2, m, n))),
                  (T.(randn(rng, R, m, m)), T.(randn(rng, R, m, n))))
        for (A, B) in inputs, uplo in ('U', 'L'), trans in ('T', 'C'), diag in ('N', 'U')
            ref = IB.trmm!('L', uplo, trans, diag, 1, A, copy(B), IB.Reference())
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, 1, A, copy(B)), ref)
            ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', m, n))
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, 1, A, copy(B), ws), ref)
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, 1, A, copy(B), IB.default_gemm(T)),
                             ref)
        end
    end
end
