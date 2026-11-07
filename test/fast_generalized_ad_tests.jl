@testitem "Enzyme rules: Fast generalized reduction differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261111)
    reduction_fast(f, args...) = f(args..., zeros(UInt8, 1 << 14), IB.Fast())
    for (T, f) in ((Float64, IB.sygst!), (ComplexF64, IB.hegst!)), itype in 1:3, uplo in ('U', 'L')
        A, B = randn(rng, T, 2, 2), T[2 0.1; 0.2 3]
        args = ((f, Const), (itype, Const), (uplo, Const), (A, Duplicated), (B, Duplicated))
        test_forward(reduction_fast, Duplicated, args...; rng)
        test_reverse(reduction_fast, Duplicated, args...; rng)
    end
end
