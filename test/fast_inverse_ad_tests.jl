@testitem "Enzyme rules: Fast inverse differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    trtri_fast(u, d, A) = (IB.trtri!(u, d, A, zeros(UInt8, 1 << 14), IB.Fast()); nothing)
    potri_fast(u, A) = (IB.potri!(u, A, zeros(UInt8, 1 << 14), IB.Fast()); nothing)
    for T in (Float64, ComplexF64), u in ('U', 'L')
        A = T[2 0.2; 0.3 3]
        for d in ('N', 'U')
            test_forward(trtri_fast, Const, (u, Const), (d, Const), (A, Duplicated); rng)
            test_reverse(trtri_fast, Const, (u, Const), (d, Const), (A, Duplicated); rng)
        end
        test_forward(potri_fast, Const, (u, Const), (A, Duplicated); rng)
        test_reverse(potri_fast, Const, (u, Const), (A, Duplicated); rng)
    end
end
