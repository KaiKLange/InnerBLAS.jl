@testitem "Enzyme rules: Fast factorization differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261110)
    potrf_fast(u, A) = (IB.potrf!(u, A, zeros(UInt8, 1 << 14), IB.Fast()); nothing)
    getrf_fast(A) = (IB.getrf!(A, zeros(Int, size(A, 1)), zeros(UInt8, 1 << 14), IB.Fast()); nothing)
    for T in (Float64, ComplexF64)
        A = T[4 1; 1 3]
        for u in ('U', 'L')
            test_forward(potrf_fast, Const, (u, Const), (A, Duplicated); rng)
            test_reverse(potrf_fast, Const, (u, Const), (A, Duplicated); rng)
        end
        G = T[1 3; 4 2]
        test_forward(getrf_fast, Const, (G, Duplicated); rng)
        test_reverse(getrf_fast, Const, (G, Duplicated); rng)
    end
end
