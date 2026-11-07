# Tests of `symm!` and `hemm!` with a strided `C` whose rows are not
# contiguous: with a workspace, the packed driver of `gemm!` stores its
# elements one at a time from the tiles, with the bits of the same call on a
# contiguous `C`; below the packing thresholds the reference loops do.

@testitem "symm!, hemm!: a C with strided rows has the bits of a contiguous C" tags = [:structured] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4201)
    for T in (Float64, ComplexF32), (m, n) in ((3, 5), (40, 33), (130, 70)), side in ('L', 'R'),
        uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!)

        k = side == 'L' ? m : n
        A, B = test_randn(rng, T, k, k), test_randn(rng, T, m, n)
        C0 = test_randn(rng, T, m, n)
        d = IB.default_algorithm(f, T)
        for alg in (d, typeof(d.packed)(16, 24, 12))
            ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
            expected = f(side, uplo, T(0.5), A, B, T(-0.25), copy(C0), ws, alg)
            Cs = copyto!(view(zeros(T, 2m, n), 1:2:(2m), :), C0)
            @test bits_equal(collect(f(side, uplo, T(0.5), A, B, T(-0.25), Cs, ws, alg)),
                             expected)
        end
    end
end
