@testitem "Enzyme rules: Fast factor solve differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261109)
    solve_fast(f, args...) = f(args..., zeros(UInt8, 1 << 14), IB.Fast())
    for T in (Float64, ComplexF64)
        F, B = T[2 0.2; 0.1 3], randn(rng, T, 2, 2)
        for uplo in ('U', 'L')
            args = ((IB.potrs!, Const), (uplo, Const), (F, Duplicated), (B, Duplicated))
            test_forward(solve_fast, Duplicated, args...; rng)
            test_reverse(solve_fast, Duplicated, args...; rng)
        end
        for trans in ('N', 'T', 'C')
            args = ((IB.getrs!, Const), (trans, Const), (F, Duplicated), ([2, 2], Const),
                    (B, Duplicated))
            test_forward(solve_fast, Duplicated, args...; rng)
            test_reverse(solve_fast, Duplicated, args...; rng)
        end
    end
end
