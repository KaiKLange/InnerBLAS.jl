# The items split the element types and, for ComplexF64, the kernels: each
# compiles the rules of the Fast congruence routes it calls, and together
# they took longer than the item timeout.
@testsetup module FastCongruenceRules
using Enzyme, EnzymeTestUtils, LinearAlgebra
using InnerBLAS
const IB = InnerBLAS
export check_fast_congruence_rules
# Scratch bytes are not part of the differentiated result.
fast_congruence(f, args...) = f(args..., zeros(UInt8, 1 << 15), IB.Fast())
function check_fast_congruence_rules(rng, ::Type{T}, kernels) where {T}
    A, U, V = randn(rng, T, 2, 2), randn(rng, T, 2, 2), randn(rng, T, 2, 2)
    for f in kernels
        if f === IB.pocong!
            F = Matrix{T}(2I, 2, 2)
            args = ((f, Const), ('U', Const), ('L', Const), (0.7, Const), (F, Duplicated),
                    (U, Duplicated), (0.2, Const), (zeros(T, 2, 2), Duplicated))
        else
            herm = f in (IB.hecong!, IB.he2cong!)
            paired = f in (IB.sy2cong!, IB.he2cong!)
            arrays = paired ? ((A, Duplicated), (U, Duplicated), (V, Duplicated)) :
                              ((A, Duplicated), (U, Duplicated))
            args = ((f, Const), ('L', Const), (herm ? 'C' : 'T', Const), ('U', Const),
                    (0.7, Const), arrays..., (0.2, Const), (zeros(T, 2, 2), Duplicated))
        end
        test_forward(fast_congruence, Duplicated, args...; rng)
        test_reverse(fast_congruence, Duplicated, args...; rng)
    end
end
end

@testitem "Enzyme rules: Fast congruence differentiation of Float64" tags = [:enzyme, :ad] setup = [FastCongruenceRules] begin
    using StableRNGs
    const IB = InnerBLAS
    check_fast_congruence_rules(StableRNG(20261108), Float64,
                                (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!,
                                 IB.pocong!))
end

@testitem "Enzyme rules: Fast congruence differentiation of ComplexF64, sycong!" tags = [:enzyme, :ad] setup = [FastCongruenceRules] begin
    using StableRNGs
    const IB = InnerBLAS
    check_fast_congruence_rules(StableRNG(20261109), ComplexF64, (IB.sycong!,))
end

@testitem "Enzyme rules: Fast congruence differentiation of ComplexF64, hecong!" tags = [:enzyme, :ad] setup = [FastCongruenceRules] begin
    using StableRNGs
    const IB = InnerBLAS
    check_fast_congruence_rules(StableRNG(20261111), ComplexF64, (IB.hecong!,))
end

@testitem "Enzyme rules: Fast congruence differentiation of ComplexF64, sy2cong!, he2cong! and pocong!" tags = [:enzyme, :ad] setup = [FastCongruenceRules] begin
    using StableRNGs
    const IB = InnerBLAS
    check_fast_congruence_rules(StableRNG(20261110), ComplexF64,
                                (IB.sy2cong!, IB.he2cong!, IB.pocong!))
end

@testitem "Enzyme rules: Split Fast congruence differentiation" tags = [:enzyme, :ad] begin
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
