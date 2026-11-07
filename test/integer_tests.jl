# Integer and rational element types: the
# products and updates run the reference kernels with the wrapping arithmetic
# of the promoted type, exactly as an Int128 or BigInt computation wrapped
# to that type; `asum` and `iamax` run the reference; `nrm2` returns the
# floating-point norm; the solves and the widened algorithm reject integers;
# a narrower integer output is rejected; and a `Rational` overflow raised by
# the arithmetic can follow partial writes, while the entry errors precede
# every write.

@testsetup module IntegerCases
using InnerBLAS, Random
export INTEGER_TYPES, wrap, int_rand, exact_wrapped

const INTEGER_TYPES = (Int8, UInt8, Int16, Int32, Int64, Complex{Int8}, Complex{Int32})
# The wrapping conversion of an exact integer to `T`, component by component.
wrap(::Type{T}, x::Integer) where {T<:Integer} = x % T
wrap(::Type{Complex{T}}, x::Complex) where {T<:Integer} = Complex{T}(real(x) % T, imag(x) % T)
wrap(::Type{T}, A::AbstractArray) where {T} = wrap.(T, A)
# Random elements over the whole range of the type, so that sums wrap.
int_rand(rng, ::Type{T}, dims...) where {T<:Integer} = rand(rng, T, dims...)
int_rand(rng, ::Type{Complex{T}}, dims...) where {T<:Integer} =
    Complex{T}.(rand(rng, T, dims...), rand(rng, T, dims...))
# `f` on the arguments converted to the exact reference type, wrapped to `T`.
exact_wrapped(f, ::Type{T}, to_reference, args...) where {T} =
    wrap(T, f(map(a -> a isa AbstractArray || a isa Number ? to_reference(a) : a, args)...))
end

@testitem "integers: products and updates wrap in the promoted type" tags = [:other] setup = [
    TestUtils, IntegerCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2001)
    R = IB.Reference()
    for T in INTEGER_TYPES, n in (1, 5, 17)
        m, k = n + 2, n + 1
        x, y = int_rand(rng, T, n), int_rand(rng, T, n)
        # The scalars wrapped to T: 254 for UInt8.
        α, β = wrap(T, T <: Complex ? 3 + 1im : 3), wrap(T, T <: Complex ? -2 - 1im : -2)
        # Reductions and updates: the default algorithm is the reference and
        # the result is the exact result wrapped to T.
        @test IB.default_algorithm(IB.dotc, x, y) === R
        @test IB.default_algorithm(IB.axpy!, x, y) === R
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test f(x, y) === exact_wrapped(f, T, to_reference, x, y)
        end
        @test IB.axpy!(α, x, copy(y)) == exact_wrapped((a, u, v) -> IB.axpy!(a, u, copy(v)), T,
                                                       to_reference, α, x, y)
        @test IB.axpby!(α, x, β, copy(y)) ==
              exact_wrapped((a, u, b, v) -> IB.axpby!(a, u, b, copy(v)), T, to_reference, α, x,
                            β, y)
        @test IB.scal!(α, copy(x)) == wrap(T, α) .* x
        # asum sums the absolute real components, in real(T).
        @test IB.asum(x) === wrap(real(T), sum(z -> abs(real(z)) + abs(imag(z)), to_reference(x)))
        # Level 2 and 3 products.
        A = int_rand(rng, T, m, n)
        B = int_rand(rng, T, n, k)
        C = int_rand(rng, T, m, k)
        v, w = int_rand(rng, T, m), int_rand(rng, T, m)
        @test IB.default_algorithm(IB.gemv!, A, x, v) === R
        @test IB.default_algorithm(IB.gemm!, A, B, C) === R
        for trans in ('N', 'T', 'C')
            At = trans == 'N' ? A : permutedims(A)
            @test IB.gemv!(trans, α, At, x, β, copy(v)) ==
                  exact_wrapped((a, M, u, b, z) -> IB.gemv!(trans, a, M, u, b, copy(z)), T,
                                to_reference, α, At, x, β, v)
        end
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            @test f(α, v, x, copy(A)) ==
                  exact_wrapped((a, u, z, M) -> f(a, u, z, copy(M)), T, to_reference, α, v, x, A)
        end
        @test IB.gemm!('N', 'N', α, A, B, β, copy(C)) ==
              exact_wrapped((a, M, N, b, P) -> IB.gemm!('N', 'N', a, M, N, b, copy(P)), T,
                            to_reference, α, A, B, β, C)
        S = int_rand(rng, T, n, n)
        @test IB.syrk!('U', 'N', α, A[1:n, :], β, copy(S)) ==
              exact_wrapped((a, M, b, P) -> IB.syrk!('U', 'N', a, M, b, copy(P)), T,
                            to_reference, α, A[1:n, :], β, S)
        # trmv! accepts integers; every layout gives the same bits.
        L = int_rand(rng, T, n, n)
        @test IB.trmv!('L', 'N', 'N', L, copy(x)) ==
              exact_wrapped((M, u) -> IB.trmv!('L', 'N', 'N', M, copy(u)), T, to_reference, L, x)
        for (_, xv) in vector_variants(x)
            @test IB.dot(xv, y) === IB.dot(x, y)
        end
    end
end

@testitem "integers: iamax, nrm2, rotg and the rejections" tags = [:other] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    # iamax runs the reference with the keys of the promoted type: the
    # absolute value of typemin wraps to a negative key, which is never the
    # largest.
    @test IB.default_algorithm(IB.iamax, Int8[1]) === IB.Reference()
    @test IB.iamax(Int8[typemin(Int8), 5, -5]) == 2
    @test IB.iamax([3, -7, 7]) == 2
    # nrm2 returns the floating-point norm of the exact integers.
    @test IB.default_algorithm(IB.nrm2, Int8[1]) === IB.Reference()
    @test IB.nrm2([3, 4]) === 5.0 && IB.nrm2(Int8[3, 4]) === 5.0
    @test IB.nrm2(Complex{Int}[3 + 4im]) === 5.0
    # rotg computes the rotation of the promoted floating-point values.
    @test IB.rotg(3, 4) === IB.rotg(3.0, 4.0)
    # The solves need floating-point components.
    @test_throws ArgumentError IB.trsv!('L', 'N', 'N', [2 0; 1 2], [2, 4])
    @test_throws ArgumentError IB.trsm!('L', 'L', 'N', 'N', 1, [2 0; 1 2], [2 4; 4 8])
    # The widening algorithm takes a floating-point type only.
    @test_throws TypeError IB.Widened{Int32}(IB.Reference())
    # A narrower integer output cannot hold the promoted result; the entry
    # rejects it before any write.
    y8 = Int8[1, 2]
    @test_throws ArgumentError IB.axpy!(1, [1, 2], y8)
    @test y8 == Int8[1, 2]
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, [1 2; 3 4], [1 2; 3 4], 0, zeros(Int8, 2, 2))
    # A wider integer output holds the promoted result exactly.
    @test IB.gemm!('N', 'N', 1, [1 2; 3 4], [1 2; 3 4], 0, zeros(Int128, 2, 2)) ==
          Int128[7 10; 15 22]
    # Floating-point data cannot be stored in an integer output.
    @test_throws ArgumentError IB.axpy!(1.5, [1.0, 2.0], [1, 2])
    # Vectorized algorithms reject integers.
    @test_throws ArgumentError IB.dot(Int32[1, 2], Int32[3, 4], IB.Vectorized{8,2}())
    @test_throws ArgumentError IB.axpy!(Int32(1), Int32[1, 2], Int32[3, 4], IB.Vectorized{8,2}())
end

@testitem "integers: rational arithmetic raises after partial writes" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    # Rational{Int} runs the reference with checked arithmetic: the errors of
    # the entry checks precede every write, and an OverflowError raised by
    # the arithmetic leaves the elements written before it.
    x = [1//1, typemax(Int)//1]
    y = [0//1, 0//1]
    @test_throws DimensionMismatch IB.axpy!(2//1, x, [0//1])
    @test y == [0//1, 0//1]
    @test_throws OverflowError IB.axpy!(2//1, x, y)
    @test y[1] == 2//1 && y[2] == 0//1
    # Without overflow the results are exact.
    @test IB.dot([1//2, 1//3], [1//4, 1//5]) === 1//8 + 1//15
    @test IB.gemv!('N', 1//1, [1//2 1//3; 1//4 1//5], [2//1, 3//1], 0//1, [0//1, 0//1]) ==
          [2//1, 11//10]
end
