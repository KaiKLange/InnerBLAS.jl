# Tests of `syr!` and `her!`: the bits of `ger!`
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

@testitem "syr!, her!: the bits of ger! on the triangle" tags = [:other] setup = [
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

@testitem "syr!, her!: accuracy" tags = [:other] setup = [TestUtils, SyrCases, TriangularCases] begin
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

@testitem "syr!, her!: quick paths, layouts and mixed element types" tags = [:other] setup = [
    TestUtils, SyrCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2203)
    for T in (Float64, ComplexF32), f in (IB.syr!, IB.her!), uplo in ('U', 'L')
        α = syr_scalar(f, T)
        # α == 0 and an empty A read nothing and write nothing: a NaN-filled
        # A keeps its bits, the diagonal of her! included, as the reference zher does.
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

@testitem "syr!, her!: errors before any write" tags = [:other] setup = [TestUtils] begin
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

@testitem "syr!, her!: allocation, concurrent calls and depth" tags = [:other, :allocation] setup = [TestUtils, SyrCases] begin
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

@testitem "syr2!, her2!: the bits of two rank-one updates on the triangle" tags = [:other] setup = [
    TestUtils, SyrCases, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2205)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        W = alg isa IB.Vectorized ? typeof(alg).parameters[1] : 4
        for n in [0:(2W + 1); random_sizes(rng, 2, 40, 120)], uplo in ('U', 'L'),
            f in (IB.syr2!, IB.her2!)
            α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            A0 = symmetric_matrix(rng, T, uplo, n)
            A = f(uplo, α, x, y, copy(A0), alg)
            # Two rank-one updates of ger! (gerc! with the conjugated scalar
            # for her2!) on a dense copy, one after the other.
            dense = replace(A0, T(NaN) => zero(T))
            G = f === IB.her2! ? IB.gerc!(conj(α), y, x, IB.gerc!(α, x, y, copy(dense), alg), alg) :
                IB.ger!(α, y, x, IB.ger!(α, x, y, copy(dense), alg), alg)
            for j in 1:n, i in 1:n
                if !stored_in(uplo, i, j)
                    @test isnan(A[i, j])
                elseif i == j && f === IB.her2! && T <: Complex
                    @test real(A[i, i]) === real(G[i, i]) && imag(A[i, i]) === zero(real(T)) &&
                          !signbit(imag(A[i, i]))
                else
                    @test bits_equal(A[i, j], G[i, j])
                end
            end
            @test bits_equal(f(uplo, α, x, y, copy(A0), alg), A)
        end
    end
end

@testitem "syr2!, her2!: accuracy, quick paths, layouts, errors and allocation" tags = [:other, :allocation] setup = [
    TestUtils, SyrCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2206)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        for n in [1:7; random_sizes(rng, 2, 20, 100)], uplo in ('U', 'L'), f in (IB.syr2!, IB.her2!)
            α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            A0 = test_randn(rng, T, n, n)
            A = f(uplo, α, x, y, copy(A0), alg)
            xr, yr, αr = to_reference(x), to_reference(y), to_reference(α)
            exact = f === IB.her2! ? αr .* xr .* transpose(conj.(yr)) .+ conj(αr) .* yr .* transpose(conj.(xr)) :
                    αr .* (xr .* transpose(yr) .+ yr .* transpose(xr))
            exact = exact .+ to_reference(A0)
            f === IB.her2! && T <: Complex && foreach(i -> (exact[i, i] = real(exact[i, i])), 1:n)
            S = abs(αr) .* (abs.(xr) .* transpose(abs.(yr)) .+ abs.(yr) .* transpose(abs.(xr))) .+
                abs.(to_reference(A0))
            D = IB.rounding_depth(f, alg, T, n)
            μ = IB.underflow_weight(f, alg, T, α, n)
            bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
            stored = [stored_in(uplo, i, j) for i in 1:n, j in 1:n]
            @test record!(worst, (T, f, alg), error_ratio(A[stored], exact[stored], bound[stored])) <= 1
            # The BLAS has no rank-two wrapper: two of its rank-one updates
            # stand in, each of depth 1 (ger! conjugates y for a complex type).
            library = f === IB.her2! && T <: Complex ?
                      BLAS.ger!(conj(T(α)), y, x, BLAS.ger!(T(α), x, y, copy(A0))) :
                      T <: Complex ? BLAS.geru!(T(α), y, x, BLAS.geru!(T(α), x, y, copy(A0))) :
                      BLAS.ger!(T(α), y, x, BLAS.ger!(T(α), x, y, copy(A0)))
            f === IB.her2! && T <: Complex && foreach(i -> (library[i, i] = real(library[i, i])), 1:n)
            ratio = error_ratio(A[stored], to_reference(library)[stored],
                                library_bound(S, D, 2, T)[stored])
            @test record!(worst, (T, f, alg, :BLAS), ratio) <= 1
        end
    end
    report(worst, "syr2!, her2!")
    for T in (Float64, ComplexF32), f in (IB.syr2!, IB.her2!), uplo in ('U', 'L')
        α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
        A = nan_filled(T, 3, 3)
        @test f(uplo, zero(α), nan_filled(T, 3), nan_filled(T, 3), A) === A
        @test all(isnan, A)
        @test f(uplo, α, T[], T[], nan_filled(T, 0, 0)) == zeros(T, 0, 0)
        n = 9
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        A0 = test_randn(rng, T, n, n)
        expected = f(uplo, α, x, y, copy(A0), IB.Reference())
        for (_, xv) in vector_variants(x), (_, yv) in vector_variants(y),
            (_, Av) in matrix_variants(A0)
            @test bits_equal(collect(f(uplo, α, xv, yv, Av)), expected)
        end
        A1 = copy(A0)
        @test_throws DimensionMismatch f(uplo, α, x, y[1:(n - 1)], A1)
        @test_throws DimensionMismatch f(uplo, α, x, y, randn(T, n, n + 1))
        @test_throws ArgumentError f('X', α, x, y, A1)
        @test bits_equal(A1, A0)
        @test isempty(allocations(f, Char, T, Vector{T}, Vector{T}, Matrix{T}))
        @test isempty(allocations(f, Char, T, Vector{T}, Vector{T}, Matrix{T}, IB.Reference))
        call(out) = f('U', α, x, y, copyto!(out, A0))
        @test concurrent_results_match(call, () -> copy(A0), (x, y))
        for alg in syr_algorithms(T)
            @test IB.rounding_depth(f, alg, T, n) == 2 * IB.rounding_depth(IB.ger!, alg, T, n, n)
        end
        @test IB.storage_roundings(f, IB.Widened{Float32}(IB.Reference()), n) == 1
    end
    @test IB.default_algorithm(IB.syr2!, zeros(Float32, 2), zeros(Float32, 2),
                               zeros(Float32, 2, 2)) ===
          IB.default_algorithm(IB.ger!, zeros(Float32, 2), zeros(Float32, 2), zeros(Float32, 2, 2))
    @test IB.default_algorithm(IB.her2!, zeros(Float16, 2), zeros(Float16, 2),
                               zeros(Float16, 2, 2)) === IB.Reference()
end

@testitem "syr!, her!, syr2!, her2!: strided vectors copied into the workspace" tags = [:other, :allocation] setup = [
    TestUtils, SyrCases, TriangularCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2207)
    # With a workspace, a strided x or y of a unit-stride A is copied into it:
    # the bits of the call without one for every size and layout, and the
    # bytes around the workspace are not written.
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        W = alg isa IB.Vectorized ? typeof(alg).parameters[1] : 4
        for n in [0:(3W + 1); 4W + 3], uplo in ('U', 'L')
            bytes = IB.syr_workspace_size(T, n, alg)
            @test bytes == (alg isa IB.Vectorized ? 2 * (n * sizeof(T) + 63) : 0)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            A0 = symmetric_matrix(rng, T, uplo, n)
            xvs = vector_variants(x)
            yvs = vector_variants(y)
            for f in (IB.syr!, IB.her!)
                α = syr_scalar(f, T)
                expected = f(uplo, α, x, copy(A0), alg)
                for (name, xv) in xvs
                    name in ("contiguous", "stride 2", "reversed") || continue
                    buffer = fill(0xa5, bytes + 128)
                    A = f(uplo, α, xv, copy(A0), view(buffer, 65:(64 + bytes)), alg)
                    @test bits_equal(A, expected)
                    @test all(==(0xa5), view(buffer, 1:64))
                    @test all(==(0xa5), view(buffer, (65 + bytes):(128 + bytes)))
                end
            end
            for f in (IB.syr2!, IB.her2!)
                α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
                expected = f(uplo, α, x, y, copy(A0), alg)
                for (nx, xv) in xvs, (ny, yv) in yvs
                    (nx in ("contiguous", "stride 2") && ny in ("contiguous", "reversed")) ||
                        continue
                    buffer = fill(0xa5, bytes + 128)
                    A = f(uplo, α, xv, yv, copy(A0), view(buffer, 65:(64 + bytes)), alg)
                    @test bits_equal(A, expected)
                    @test all(==(0xa5), view(buffer, 1:64))
                    @test all(==(0xa5), view(buffer, (65 + bytes):(128 + bytes)))
                end
            end
        end
    end
    # The copies are taken: a zero-filled workspace holds the elements.
    n = 9
    x = view(zeros(2n), 1:2:(2n - 1))
    copyto!(x, test_randn(rng, Float64, n))
    ws = zeros(UInt8, IB.syr_workspace_size(Float64, n))
    IB.syr!('U', 0.5, x, zeros(n, n), ws)
    @test any(!=(0), ws)
    ws = zeros(UInt8, IB.syr_workspace_size(Float64, n))
    IB.syr2!('U', 0.5, x, x, zeros(n, n), ws, IB.Fast())
    @test any(!=(0), view(ws, (length(ws) ÷ 2 + 1):length(ws)))
    # A workspace one byte short raises before any write; the queries.
    A = test_randn(rng, Float64, n, n)
    A0 = copy(A)
    short = zeros(UInt8, IB.syr_workspace_size(Float64, n) - 1)
    @test_throws ArgumentError IB.syr!('U', 0.5, x, A, short)
    @test_throws ArgumentError IB.her2!('L', 0.5, x, x, A, short)
    @test bits_equal(A, A0)
    @test IB.syr_workspace_size(ComplexF32, 5) == 2 * (5 * 8 + 63)
    @test IB.syr_workspace_size(Float64, 5, IB.Fast()) == IB.syr_workspace_size(Float64, 5)
    @test IB.syr_workspace_size(Float64, 5, IB.Reference()) == 0
    @test IB.syr_workspace_size(Float16, 5, IB.Widened{Float32}(IB.Fast())) == 0
    @test_throws ArgumentError IB.syr_workspace_size(Float64, -1)
    @test_throws ArgumentError IB.syr_workspace_size(Float64, typemax(Int) ÷ 8)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = typeof(view(zeros(T, 4), 1:2:3))
        S = real(T)
        @test isempty(allocations(IB.syr!, Char, T, V, Matrix{T}, Vector{UInt8}))
        @test isempty(allocations(IB.her!, Char, S, V, Matrix{T}, Vector{UInt8}))
        @test isempty(allocations(IB.syr2!, Char, T, V, V, Matrix{T}, Vector{UInt8}))
        @test isempty(allocations(IB.her2!, Char, T, V, Vector{T}, Matrix{T}, Vector{UInt8}))
    end
end

@testitem "syr!, her!, syr2!, her2!: operands whose components are not aligned" tags = [:other] setup = [
    TestUtils, SyrCases, TriangularCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(3109)
    # Arrays one byte into their bytes have the generic layout: the Hermitian
    # diagonal is made real without atomic stores, which need aligned
    # addresses, and a vector of that layout is not copied into the
    # workspace by address. The bits are those of the aligned arrays.
    unaligned(v::AbstractArray{T}) where {T} = begin
        bytes = zeros(UInt8, length(v) * sizeof(T) + 1)
        u = reinterpret(T, view(bytes, 2:length(bytes)))
        u = ndims(v) == 1 ? u : reshape(u, size(v))
        copyto!(u, v)
        u
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in syr_algorithms(T)
        for n in (1, 5, 17), uplo in ('U', 'L')
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            A0 = symmetric_matrix(rng, T, uplo, n)
            Au = unaligned(A0)
            @test IB.layout(Au) isa IB.GenericLayout
            for f in (IB.syr!, IB.her!)
                α = syr_scalar(f, T)
                expected = f(uplo, α, x, copy(A0), alg)
                @test bits_equal(f(uplo, α, x, copyto!(Au, A0), alg), expected)
            end
            bytes = IB.syr_workspace_size(T, n, alg)
            xs = view(repeat(x; inner=2), 1:2:(2n - 1))
            yu = unaligned(y)
            @test !IB.copies_vectors(alg, A0, xs, yu)
            for f in (IB.syr2!, IB.her2!)
                α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
                expected = f(uplo, α, x, y, copy(A0), alg)
                @test bits_equal(f(uplo, α, x, y, copyto!(Au, A0), alg), expected)
                @test bits_equal(f(uplo, α, xs, yu, copy(A0), zeros(UInt8, bytes), alg),
                                 expected)
            end
        end
    end
end

@testitem "Fast Hermitian rank-two updates with one vector pair" tags = [:other, :allocation] begin
    using Random
    const IB = InnerBLAS
    function check(rng, n, ul, α)
        T = ComplexF64
        A, B = randn(rng, T, n, 1), randn(rng, T, n, 1)
        x, y = vec(A), vec(B)
        x[1] = complex(-0.0, 0.0)
        y[2] = complex(floatmax(Float64), -floatmax(Float64))
        x[end] = complex(2.0, NaN)
        P = randn(rng, T, n+2, n)
        C = view(P, 2:(n+1), n:-1:1)
        C[3, 3] = complex(0.5, NaN)
        guard = P[[1, end], :]
        initial = copy(C)
        ws = zeros(UInt8, max(IB.gemmt_workspace_size(T, n, 1, IB.Fast()),
                              IB.syr_workspace_size(T, n, IB.Fast())))
        for gemm in (false, true)
            copyto!(C, initial)
            if gemm
                ref = IB.her2k!(ul, 'N', α, A, B, 1.0, copy(C), IB.Reference())
                IB.her2k!(ul, 'N', α, A, B, 1.0, C, ws, IB.Fast())
                @test isequal(C, ref)
                @test (@allocated IB.her2k!(ul, 'N', α, A, B, 1.0, C, ws, IB.Fast())) == 0
            else
                ref = IB.her2!(ul, α, x, y, copy(C), IB.Reference())
                IB.her2!(ul, α, x, y, C, ws, IB.Fast())
                @test isequal(C, ref)
                @test (@allocated IB.her2!(ul, α, x, y, C, ws, IB.Fast())) == 0
            end
            # Exercise both fused loops on architectures using the general path.
            copyto!(C, initial)
            GC.@preserve x y C begin
                IB.hermitian_pair!(IB.uplo_flag(ul), α, IB.address(IB.UnitStride(), x),
                                   IB.address(IB.UnitStride(), y), IB.ColumnAddress(C), n,
                                   Val(gemm))
            end
            IB.hermitian_diagonal!(C, n)
            @test isequal(C, ref)
            @test P[[1, end], :] == guard
        end
    end
    rng = Xoshiro(2125)
    for n in (31, 32, 33, 63, 64, 65, 127, 128), ul in ('L', 'U'), α in (-1.0, -0.75 + 0.25im)
        check(rng, n, ul, α)
    end
end
