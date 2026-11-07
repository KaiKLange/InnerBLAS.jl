@testitem "matrix kernels: concurrent outputs and workspaces" tags = [:contracts] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(906)
    for T in (Float64, ComplexF32)
        A = test_randn(rng, T, 13, 13) / 13
        for i in 1:13
            A[i, i] = T(2)
        end
        x = test_randn(rng, T, 13)
        for f in (IB.trsv!, IB.trmv!), uplo in ('L', 'U'), trans in ('N', 'T', 'C')
            call = out -> f(uplo, trans, 'N', A, copyto!(out, x))
            @test concurrent_results_match(call, () -> copy(x), (A, x); repeats=3)
        end
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        for alg in (IB.Reference(), packed), side in ('L', 'R')
            m, n = side == 'L' ? (13, 7) : (7, 13)
            B = test_randn(rng, T, m, n)
            bytes = IB.trsm_workspace_size(T, side, m, n, alg)
            call = state -> IB.trsm!(side, 'L', 'N', 'N', 0.5, A,
                                     copyto!(state[1], B), state[2], alg)
            @test concurrent_results_match(call, () -> (copy(B), zeros(UInt8, bytes)),
                                           (A, B); repeats=3)
        end
        C = test_randn(rng, T, 13, 13)
        for f in (IB.syrk!, IB.herk!), alg in (IB.Reference(), packed)
            bytes = IB.syrk_workspace_size(T, 13, 13, alg)
            call = state -> f('L', 'N', 0.5, A, -0.25, copyto!(state[1], C), state[2], alg)
            @test concurrent_results_match(call, () -> (copy(C), zeros(UInt8, bytes)),
                                           (A, C); repeats=3)
        end
    end
end
