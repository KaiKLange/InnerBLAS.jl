@testitem "Enzyme rules: Fast congruence differentiation" begin
    using Enzyme, EnzymeTestUtils, StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    # Scratch bytes are not part of the differentiated result.
    fast_congruence(f, args...) = f(args..., zeros(UInt8, 1 << 15), IB.Fast())
    for T in (Float64, ComplexF64)
        A, U, V = randn(rng, T, 2, 2), randn(rng, T, 2, 2), randn(rng, T, 2, 2)
        for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!)
            herm = f in (IB.hecong!, IB.he2cong!)
            paired = f in (IB.sy2cong!, IB.he2cong!)
            arrays = paired ? ((A, Duplicated), (U, Duplicated), (V, Duplicated)) :
                              ((A, Duplicated), (U, Duplicated))
            args = ((f, Const), ('L', Const), (herm ? 'C' : 'T', Const), ('U', Const),
                    (0.7, Const), arrays..., (0.2, Const), (zeros(T, 2, 2), Duplicated))
            test_forward(fast_congruence, Duplicated, args...; rng)
            test_reverse(fast_congruence, Duplicated, args...; rng)
        end
        F = Matrix{T}(2I, 2, 2)
        args = ((IB.pocong!, Const), ('U', Const), ('L', Const), (0.7, Const),
                (F, Duplicated), (U, Duplicated), (0.2, Const), (zeros(T, 2, 2), Duplicated))
        test_forward(fast_congruence, Duplicated, args...; rng)
        test_reverse(fast_congruence, Duplicated, args...; rng)
    end
end

@testitem "Enzyme rules: Split Fast congruence differentiation" begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    split_fast(f, args...) = f(args..., zeros(UInt8, 1 << 15), IB.Split(IB.Fast()))
    for T in (Float64, ComplexF64), f in (IB.sycong!, IB.hecong!)
        A, U = randn(rng, T, 2, 2), randn(rng, T, 2, 2)
        args = ((f, Const), ('L', Const), (f === IB.hecong! ? 'C' : 'T', Const),
                ('U', Const), (0.7, Const), (A, Duplicated), (U, Duplicated),
                (0.2, Const), (zeros(T, 2, 2), Duplicated))
        test_forward(split_fast, Duplicated, args...; rng)
        test_reverse(split_fast, Duplicated, args...; rng)
    end
end
