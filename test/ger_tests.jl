# Tests of `ger!`, `geru!` and `gerc!` with Reference and explicit
# Vectorized algorithms: accuracy in higher precision, comparison with
# LinearAlgebra.BLAS, the evaluation written out, layouts, quick paths,
# mixed element types, allocation and concurrent calls.

@testsetup module GerCases
using InnerBLAS
export ger_algorithms, ger_scalars, ger_parameter_algorithms
ger_algorithms(::Type{T}) where {T} =
    (InnerBLAS.Reference(), InnerBLAS.default_algorithm(InnerBLAS.ger!, zeros(T, 0),
                                                        zeros(T, 0), zeros(T, 0, 0)))
ger_parameter_algorithms(::Type{T}) where {T} =
    unique((ger_algorithms(T)[2], InnerBLAS.Vectorized{1,1}(),
            InnerBLAS.Vectorized{2,3}(), InnerBLAS.Vectorized{32,2}()))
ger_scalars(::Type{T}) where {T} =
    T <: Complex ? (real(T)(0.7), T(0.3 - 1.1im)) : (T(0.7), T(-2.5))
end

@testitem "ger!: accuracy" tags = [:other] setup = [TestUtils, GerCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(80)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in ger_algorithms(T)
        W, U = alg isa IB.Vectorized ? typeof(alg).parameters : (1, 3)
        shapes = [[(m, n) for m in 0:(3U * W + 1) for n in (1, 3)];
                  [(m, n) for n in 0:9 for m in (1, 3)]; [(0, 0)];
                  collect(zip(random_sizes(rng, 3, 4, 200), random_sizes(rng, 3, 4, 60)))]
        for (m, n) in shapes, α in ger_scalars(T), (f, conj) in ((IB.ger!, false),
                                                              (IB.gerc!, true))
            x = test_randn(rng, T, m)
            y = test_randn(rng, T, n)
            A0 = test_randn(rng, T, m, n)
            A = f(α, x, y, copy(A0), alg)
            exact = f(to_reference(α), to_reference(x), to_reference(y), to_reference(A0))
            S = abs(to_reference(α)) .* abs.(to_reference(x)) .*
                transpose(abs.(to_reference(y))) .+ abs.(to_reference(A0))
            D = IB.rounding_depth(f, alg, T, m, n)
            μ = IB.underflow_weight(f, alg, T, α, m, n)
            bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
            @test record!(worst, (T, f, alg), error_ratio(A, exact, bound)) <= 1
            # LinearAlgebra's `ger!` conjugates y for complex types, as gerc
            # does, and `geru!` does not.
            if m > 0 && n > 0
                library = conj || T <: Real ? BLAS.ger!(T(α), x, y, copy(A0)) :
                          BLAS.geru!(T(α), x, y, copy(A0))
                ratio = error_ratio(A, to_reference(library), library_bound(S, D, 1, T))
                @test record!(worst, (T, f, alg, :BLAS), ratio) <= 1
            end
        end
    end
    report(worst, "ger!")
end

@testitem "ger!: evaluation, layouts and quick paths" tags = [:other] setup = [TestUtils, GerCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(81)
    for T in (Float32, Float64, ComplexF32, ComplexF64), α in ger_scalars(T)
        m, n = 7, 5
        x = test_randn(rng, T, m)
        y = test_randn(rng, T, n)
        A0 = test_randn(rng, T, m, n)
        for (f, conj) in ((IB.ger!, false), (IB.gerc!, true))
            A = f(α, x, y, copy(A0), IB.Reference())
            # The documented evaluation of one element, written out.
            t = conj ? Base.conj(y[2]) : y[2]
            @test bits_equal(A[3, 2], fma_axpy_written(α, scale_written(t, x[3]), A0[3, 2]))
            # Vectorized gives the same bits, for every layout, as does geru!.
            @test bits_equal(f(α, x, y, copy(A0)), A)
            @test bits_equal(IB.geru!(α, x, y, copy(A0)), IB.ger!(α, x, y, copy(A0)))
            # The update is in place, so each call takes a fresh copy of its
            # matrix variant.
            matrices = matrix_variants(A0)
            for (i, (_, xv)) in enumerate(vector_variants(x))
                Av = deepcopy(matrices[mod1(i, length(matrices))][2])
                yv = vector_variants(y)[end + 1 - i][2]
                f(α, xv, yv, Av)
                @test bits_equal(collect(Av), A)
            end
        end
        # A long column takes the aligned head and the remainder vectors.
        xl = test_randn(rng, T, 1000)
        P = test_randn(rng, T, 1001, 3)
        Av = view(P, 2:1001, :)
        expected = IB.ger!(α, xl, y[1:3], collect(Av), IB.Reference())
        @test bits_equal(collect(IB.ger!(α, xl, y[1:3], Av)), expected)
    end
    # Quick paths: α == 0 or an empty A leaves A unchanged and reads nothing.
    for T in (Float64, ComplexF32)
        A = T[1 2; 3 4]
        @test IB.ger!(zero(T), nan_filled(T, 2), nan_filled(T, 2), A) === A
        @test A == T[1 2; 3 4]
        @test IB.gerc!(0, nan_filled(T, 2), nan_filled(T, 2), A) == T[1 2; 3 4]
        @test IB.ger!(one(T), T[], nan_filled(T, 3), zeros(T, 0, 3)) == zeros(T, 0, 3)
        @test IB.ger!(one(T), nan_filled(T, 3), T[], zeros(T, 3, 0)) == zeros(T, 3, 0)
    end
    # For real data gerc! is ger!.
    x, y, A = test_randn(rng, Float64, 4), test_randn(rng, Float64, 3), test_randn(rng, Float64, 4, 3)
    @test bits_equal(IB.gerc!(1.5, x, y, copy(A)), IB.ger!(1.5, x, y, copy(A)))
end

@testitem "ger!: groups of columns" tags = [:other] setup = [TestUtils, GerCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(84)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        G = IB.ger_group(T)
        for alg in ger_parameter_algorithms(T)
            W, U = typeof(alg).parameters
            # Every number of rows up to three times U W, and every number of
            # columns up to three groups and the remainders after them.
            for m in 0:(3U * W + 1), n in 0:(3G + 1), α in ger_scalars(T),
                f in (IB.ger!, IB.gerc!)
                x = test_randn(rng, T, m)
                y = test_randn(rng, T, n)
                A0 = test_randn(rng, T, m, n)
                @test bits_equal(f(α, x, y, copy(A0), alg), f(α, x, y, copy(A0), IB.Reference()))
            end
        end
        # Long columns, of ALIGN_HEAD_BYTES and more, that start one element
        # after a multiple of 64 bytes, so that the vectors take a head. With
        # a column stride of 2k elements, 8 KiB, every column has the same
        # offset and the same low address bits, and the group shares one
        # head; with k + 128 ÷ sizeof(T) elements, a multiple of 64 bytes but
        # not of 4 KiB, the group shares one head too; with k + 5 elements
        # the offsets differ, and each column takes its own head in one
        # column per pass.
        alg = ger_algorithms(T)[2]
        k = IB.ALIGN_HEAD_BYTES ÷ sizeof(T)
        m = k + 3
        x = test_randn(rng, T, m)
        y = test_randn(rng, T, 2G + 1)
        α = ger_scalars(T)[2]
        for stride in (2k, k + 128 ÷ sizeof(T), k + 5)
            P = test_randn(rng, T, stride, 2G + 1)
            Av = view(P, 2:(m + 1), :)
            @test GC.@preserve(P, IB.align_head(alg, IB.UnitStride(),
                                                IB.Contiguous(view(Av, :, 1)), m)) > 0
            expected = IB.ger!(α, x, y, collect(Av), IB.Reference())
            @test bits_equal(collect(IB.ger!(α, x, y, Av)), expected)
        end
    end
end

@testitem "ger!: errors and mixed element types" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(82)
    A = test_randn(rng, Float64, 3, 2)
    @test_throws DimensionMismatch IB.ger!(1.0, test_randn(rng, Float64, 2),
                                                  test_randn(rng, Float64, 2), A)
    @test_throws DimensionMismatch IB.ger!(1.0, test_randn(rng, Float64, 3),
                                                  test_randn(rng, Float64, 3), A)
    @test_throws ArgumentError IB.ger!(1.0im, test_randn(rng, Float64, 3),
                                              test_randn(rng, Float64, 2), A)
    @test_throws ArgumentError IB.ger!(1.0, test_randn(rng, ComplexF64, 3),
                                              test_randn(rng, Float64, 2), A)
    @test_throws ArgumentError IB.ger!(1.0, test_randn(rng, Float64, 3),
                                              test_randn(rng, Float64, 2), A, IB.Streaming{8,2}(0))
    @test_throws ArgumentError IB.ger!(1.0, test_randn(rng, Float32, 3), test_randn(rng, Float64, 2), A,
                                       IB.Vectorized{8,2}())
    # Mixed types compute in the promotion and store into A.
    x = test_randn(rng, Float32, 3)
    y = test_randn(rng, ComplexF64, 2)
    C = zeros(ComplexF64, 3, 2)
    IB.ger!(2, x, y, C)
    @test C ≈ 2 .* Float64.(x) * transpose(y)
    @test IB.ger!(1, [1, 2], [3], zeros(Int, 2, 1)) == [3; 6;;]
    B = big.(zeros(2, 2))
    @test IB.gerc!(1.0, big.([1.0, 2.0]), big.([1.0, 1.0]), B) == [1 1; 2 2]
    # Elements are promoted before conjugation.
    @test IB.gerc!(1.0, [1.0 + 0im], [Complex{Int8}(0, -128)], zeros(ComplexF64, 1, 1)) ==
          [128.0im;;]
end

@testitem "ger!: allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils, GerCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        M = Matrix{T}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        S = typeof(view(zeros(T, 4), 1:2:3))
        R = real(T)
        @test isempty(allocations(IB.ger!, T, V, V, M))
        @test isempty(allocations(IB.gerc!, R, V, V, M))
        @test isempty(allocations(IB.geru!, T, V, V, M))
        Vr = typeof(view(zeros(T, 4), 4:-1:1))
        Mr = typeof(view(zeros(T, 4, 4), 4:-1:1, :))
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            @test isempty(allocations(f, T, Vr, Vr, Mr))
        end
        @test isempty(allocations(IB.ger!, R, S, V, Ms))
        # A generic y keeps the layouts of x and A.
        @test isempty(allocations(IB.gerc!, T, V, GenericVector{T}, M))
        @test isempty(allocations(IB.ger!, Int, V, V, M, IB.Reference))
    end
    rng = StableRNG(83)
    x = test_randn(rng, ComplexF64, 40)
    y = test_randn(rng, ComplexF64, 30)
    A0 = test_randn(rng, ComplexF64, 40, 30)
    # The update is in place: each call starts from A0 again.
    call(out) = IB.gerc!(0.5 - 1im, x, y, copyto!(out, A0))
    @test concurrent_results_match(call, () -> copy(A0), (x, y))
end

@testitem "ger!: depth, underflow weight and defaults" tags = [:other] begin
    const IB = InnerBLAS
    for f in (IB.ger!, IB.geru!, IB.gerc!), alg in (IB.Reference(), IB.Vectorized{8,2}())
        @test IB.rounding_depth(f, alg, Float64, 0, 5) == 0
        @test IB.rounding_depth(f, alg, Float64, 3, 5) == 2
        @test IB.rounding_depth(f, alg, ComplexF32, 3, 5) == 4
        μ = IB.underflow_weight(f, alg, Float64, -0.5, 3, 5)
        @test 1.5 <= μ <= 1.5 * (1 + 1e-14)
        μ = IB.underflow_weight(f, alg, ComplexF64, 1 - 2im, 3, 5)
        @test sqrt(big(2)) * 8 <= μ <= sqrt(big(2)) * 8 * (1 + 1e-14)
        @test_throws ArgumentError IB.underflow_weight(f, alg, Float64, 1im, 3, 5)
    end
    @test IB.default_algorithm(IB.ger!, zeros(4), zeros(4), zeros(4, 4)) ===
          IB.Vectorized{8,2}()
    @test IB.default_algorithm(IB.ger!, zeros(ComplexF64, 4), zeros(ComplexF64, 4),
                               zeros(ComplexF64, 4, 4)) === IB.Vectorized{4,2}()
    @test IB.default_algorithm(IB.ger!, zeros(4), zeros(Float32, 4), zeros(4, 4)) ===
          IB.Reference()
end

@testitem "ger!: explicit parameters and layouts through three tiles" tags = [:other] setup = [TestUtils, GerCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(85)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in ger_parameter_algorithms(T)
        W, U = typeof(alg).parameters
        sizes = unique([0:(3U * W + 1); IB.ALIGN_HEAD_BYTES ÷ sizeof(T) + W + 1])
        for m in sizes, alpha in ger_scalars(T), f in (IB.ger!, IB.gerc!)
            n = 2IB.ger_group(T) + 1
            x, y, A = test_randn(rng, T, m), test_randn(rng, T, n), test_randn(rng, T, m, n)
            expected = f(alpha, x, y, copy(A), IB.Reference())
            matrices = matrix_variants(A)
            # Rotate matrix layouts across the vector layout pairs so each
            # layout reaches full tiles, aligned heads and every remainder.
            for (i, (_, xv)) in enumerate(vector_variants(x))
                yv = vector_variants(y)[end + 1 - i][2]
                Av = deepcopy(matrices[mod1(i, length(matrices))][2])
                @test bits_equal(f(alpha, xv, yv, Av, alg), expected)
            end
        end
    end
end

@testitem "ger!: independent matrix and vector layouts" tags = [:other] setup = [TestUtils, GerCases] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(86)
    # Step 0 gives a generic vector.
    function stepped(v, step)
        step == 1 && return copy(v)
        step == 0 && return GenericVector(copy(v))
        owner = fill(eltype(v)(123), 2length(v) + 2)
        indices = isempty(v) ? (1:2:0) : step == 2 ? (2:2:(2length(v))) : ((2length(v)):-2:2)
        out = view(owner, indices)
        copyto!(out, v)
        return out
    end
    # A unit-stride matrix with strided, reversed or generic x and y keeps
    # the bits of the reference kernel through the groups, the single
    # columns, the aligned heads and every remainder.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        G = IB.ger_group(T)
        k = IB.ALIGN_HEAD_BYTES ÷ sizeof(T)
        for alg in ger_parameter_algorithms(T)
            W, U = typeof(alg).parameters
            rows = unique([0:(3U * W + 1); k + W + 1])
            for m in rows, n in (1, 2G + 1), f in (IB.ger!, IB.gerc!)
                α = ger_scalars(T)[2]
                x0, y0 = test_randn(rng, T, m), test_randn(rng, T, n)
                A0 = test_randn(rng, T, m, n)
                expected = f(α, x0, y0, copy(A0), IB.Reference())
                # A column stride that is a multiple of 64 bytes takes the
                # groups; one that is not takes one column per pass.
                for ld in (m, m + 64 ÷ sizeof(T) + 1), sx in (1, 2, -2, 0),
                    sy in (1, 2, -2, 0)

                    P = zeros(T, ld + 1, n)
                    A = view(P, 2:(m + 1), :)
                    copyto!(A, A0)
                    f(α, stepped(x0, sx), stepped(y0, sy), A, alg)
                    @test bits_equal(collect(A), expected)
                end
            end
        end
    end
end

@testitem "Fast GERC on tall complex panels" tags = [:other, :allocation] begin
    using Random
    const IB = InnerBLAS
    function check(rng, n, α)
        m = 8193
        x = randn(rng, ComplexF64, m)
        y = randn(rng, ComplexF64, n)
        x[1] = complex(floatmax(Float64), -0.0)
        x[end] = complex(-0.0, Inf)
        y[1] = 2 + 1im
        P = randn(rng, ComplexF64, m + 2, n)
        guard = P[[1, end], :]
        C = view(P, 2:(m + 1), n:-1:1)
        ref = IB.gerc!(α, x, y, copy(C), IB.Reference())
        @test IB.gerc!(α, x, y, C, IB.Fast()) === C
        @test isequal(C, ref)
        @test (@allocated IB.gerc!(α, x, y, C, IB.Fast())) == 0
        @test P[[1, end], :] == guard
    end
    rng = Xoshiro(2155)
    for n in (7, 8, 9, 10, 11, 32, 33), α in (-1.0, -one(ComplexF64))
        check(rng, n, α)
    end
end
