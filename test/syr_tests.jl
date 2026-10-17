# Tests of `syr!` and `her!` (refactoring plan, step E2): the bits of `ger!`
# on the stored triangle with the Hermitian diagonal rule, the other triangle
# not read or written, accuracy in higher precision and against
# LinearAlgebra.BLAS, the quick paths, layouts, errors, allocation and
# concurrent calls, and the depth functions.

@testsetup module SyrCases
using InnerBLAS
export syr_algorithms, syr_scalar, stored_in
syr_algorithms(::Type{T}) where {T} =
    unique((InnerBLAS.Reference(),
            InnerBLAS.default_algorithm(InnerBLAS.syr!, zeros(T, 0), zeros(T, 0, 0)),
            InnerBLAS.Vectorized{2,3}(), InnerBLAS.Vectorized{16,1}()))
# A complex α for syr!, a real one for her!.
syr_scalar(f, ::Type{T}) where {T} =
    f === InnerBLAS.her! || T <: Real ? real(T)(0.7) : T(0.3 - 1.1im)
stored_in(uplo, i, j) = i == j || (uplo == 'U') == (i < j)
end

@testitem "syr!, her!: the bits of ger! on the triangle" setup = [
    TestUtils, SyrCases, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2201)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        W = alg isa IB.Vectorized ? typeof(alg).parameters[1] : 4
        for n in [0:(3W + 1); random_sizes(rng, 2, 40, 150)], uplo in ('U', 'L'),
            f in (IB.syr!, IB.her!)
            α = syr_scalar(f, T)
            x = test_randn(rng, T, n)
            # The other triangle holds NaN and the diagonal has a nonzero
            # imaginary part for a complex type, which her! must not read.
            A0 = symmetric_matrix(rng, T, uplo, n)
            A = f(uplo, α, x, copy(A0), alg)
            # The rank-one update of ger! or gerc! on a dense copy.
            dense = replace(A0, T(NaN) => zero(T))
            G = f === IB.her! ? IB.gerc!(α, x, x, copy(dense), alg) : IB.ger!(α, x, x, copy(dense), alg)
            for j in 1:n, i in 1:n
                if !stored_in(uplo, i, j)
                    @test isnan(A[i, j])
                elseif i == j && f === IB.her! && T <: Complex
                    @test real(A[i, i]) === real(G[i, i]) && imag(A[i, i]) === zero(real(T)) &&
                          !signbit(imag(A[i, i]))
                else
                    @test bits_equal(A[i, j], G[i, j])
                end
            end
            # A repeated call gives the same bits.
            @test bits_equal(f(uplo, α, x, copy(A0), alg), A)
        end
    end
end

@testitem "syr!, her!: accuracy" setup = [TestUtils, SyrCases, TriangularCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2202)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        for n in [1:9; random_sizes(rng, 2, 20, 120)], uplo in ('U', 'L'), f in (IB.syr!, IB.her!)
            α = syr_scalar(f, T)
            x = test_randn(rng, T, n)
            A0 = test_randn(rng, T, n, n)
            A = f(uplo, α, x, copy(A0), alg)
            xr = to_reference(x)
            op = f === IB.her! ? conj.(xr) : xr
            exact = to_reference(α) .* xr .* transpose(op) .+ to_reference(A0)
            f === IB.her! && T <: Complex && foreach(i -> (exact[i, i] = real(exact[i, i])), 1:n)
            S = abs(to_reference(α)) .* abs.(xr) .* transpose(abs.(xr)) .+ abs.(to_reference(A0))
            D = IB.rounding_depth(f, alg, T, n)
            μ = IB.underflow_weight(f, alg, T, α, n)
            bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
            stored = [stored_in(uplo, i, j) for i in 1:n, j in 1:n]
            @test record!(worst, (T, f, alg), error_ratio(A[stored], exact[stored], bound[stored])) <= 1
            # The BLAS: syr! for every type and her! for the complex ones.
            library = f === IB.her! && T <: Complex ? BLAS.her!(uplo, real(T)(α), x, copy(A0)) :
                      BLAS.syr!(uplo, T(α), x, copy(A0))
            ratio = error_ratio(A[stored], to_reference(library)[stored],
                                library_bound(S, D, 1, T)[stored])
            @test record!(worst, (T, f, alg, :BLAS), ratio) <= 1
        end
    end
    report(worst, "syr!, her!")
end

@testitem "syr!, her!: quick paths, layouts and mixed element types" setup = [
    TestUtils, SyrCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2203)
    for T in (Float64, ComplexF32), f in (IB.syr!, IB.her!), uplo in ('U', 'L')
        α = syr_scalar(f, T)
        # α == 0 and an empty A read nothing and write nothing: a NaN-filled
        # A keeps its bits, the diagonal of her! included (decision 11).
        A = nan_filled(T, 3, 3)
        @test f(uplo, zero(α), nan_filled(T, 3), A) === A
        @test all(isnan, A)
        @test f(uplo, α, T[], nan_filled(T, 0, 0)) == zeros(T, 0, 0)
        # Every layout of x and A gives the bits of the reference.
        n = 11
        x = test_randn(rng, T, n)
        A0 = test_randn(rng, T, n, n)
        expected = f(uplo, α, x, copy(A0), IB.Reference())
        for (_, xv) in vector_variants(x), (name, Av) in matrix_variants(A0)
            r = f(uplo, α, xv, Av)
            @test bits_equal(collect(r), expected)
        end
        # Mixed element types take the reference in the promoted type.
        xm = Float32.(real.(x))
        r = f(uplo, α, xm, copy(A0))
        @test bits_equal(r, f(uplo, α, T.(xm), copy(A0), IB.Reference()))
        @test IB.default_algorithm(f, xm, A0) === IB.Reference()
    end
end

@testitem "syr!, her!: errors before any write" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    x = randn(3)
    A = randn(3, 3)
    for f in (IB.syr!, IB.her!)
        A1 = copy(A)
        @test_throws DimensionMismatch f('U', 1.0, x, randn(3, 4))
        @test_throws DimensionMismatch f('U', 1.0, randn(4), A1)
        @test_throws ArgumentError f('X', 1.0, x, A1)
        @test_throws ArgumentError f('U', 1.0, x, rand(Int, 3, 3))
        @test_throws ArgumentError f('U', 1.0 + 1.0im, x, A1)
        @test_throws ArgumentError f('U', 1.0, x, A1, IB.Widened{Float32}(IB.Vectorized{8,2}()))
        @test bits_equal(A1, A)
    end
    # her! takes a real α for complex data; syr! takes a complex one.
    z = randn(ComplexF64, 3)
    Z = randn(ComplexF64, 3, 3)
    @test_throws ArgumentError IB.her!('L', 1.0 + 1.0im, z, copy(Z))
    @test IB.syr!('L', 1.0 + 1.0im, z, copy(Z)) isa Matrix{ComplexF64}
    @test IB.her!('L', 2.0 + 0.0im, z, copy(Z)) == IB.her!('L', 2.0, z, copy(Z))
    # The widened reference computes Float16 data in Float32.
    h = Float16[1, 2]
    H = Float16[1 2; 3 4]
    @test IB.syr!('L', 0.5, h, copy(H), IB.Widened{Float32}(IB.Reference())) ==
          Float16.(IB.syr!('L', 0.5f0, Float32.(h), Float32.(H), IB.Reference()))
end

@testitem "syr!, her!: allocation, concurrent calls and depth" setup = [TestUtils, SyrCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2204)
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.syr!, IB.her!)
        S = f === IB.her! ? real(T) : T
        @test isempty(allocations(f, Char, S, Vector{T}, Matrix{T}))
        @test isempty(allocations(f, Char, S, Vector{T}, Matrix{T}, IB.Reference))
        @test isempty(allocations(f, Char, S, typeof(view(zeros(T, 4), 1:2:3)), Matrix{T}))
        n = 24
        x = test_randn(rng, T, n)
        A0 = test_randn(rng, T, n, n)
        α = syr_scalar(f, T)
        # The update is in place: each call starts from A0 again.
        call(out) = f('U', α, x, copyto!(out, A0))
        @test concurrent_results_match(call, () -> copy(A0), (x,))
        for alg in syr_algorithms(T)
            @test IB.rounding_depth(f, alg, T, n) == IB.rounding_depth(IB.ger!, alg, T, n, n)
            @test IB.underflow_weight(f, alg, T, α, n) == IB.underflow_weight(IB.ger!, alg, T, α, n, n)
        end
        @test IB.rounding_depth(f, IB.Reference(), T, 0) == 0
        @test IB.storage_roundings(f, IB.Widened{Float32}(IB.Reference()), n) == 1
    end
    @test IB.default_algorithm(IB.syr!, zeros(Float32, 2), zeros(Float32, 2, 2)) ===
          IB.default_algorithm(IB.ger!, zeros(Float32, 2), zeros(Float32, 2), zeros(Float32, 2, 2))
end
