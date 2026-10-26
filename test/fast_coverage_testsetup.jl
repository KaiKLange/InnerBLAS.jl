@testsetup module FastCoverageAD
using Enzyme, EnzymeTestUtils, InnerBLAS
export check_fast_composition
    @noinline function check_fast_composition(f::F, q::Q, dims::D, args::A, ::Type{T},
                                         alg::P, rng) where {F,Q,D,A,T,P}
        # Give the finite-difference checker fresh scratch for each invocation.
        call=(xs...)->f(xs...,zeros(UInt8,q(T,dims...,alg)),alg)
        fargs=map(a->(a isa AbstractArray ? copy(a) : a,a isa AbstractChar ? Const : Duplicated),args)
        rargs=map(a->(a isa AbstractArray ? copy(a) : a,a isa AbstractChar ? Const : a isa Number ? Active : Duplicated),args)
        test_forward(call,Duplicated,fargs...;rng)
        test_reverse(call,Duplicated,rargs...;rng)
        return nothing
    end
end
