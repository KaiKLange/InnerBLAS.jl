# Tests of `gemv!` with the Reference and the default Vectorized algorithm and
# explicit Vectorized and Streaming parameters:
# accuracy in higher precision for every transpose flag and both scalar
# forms, comparison with LinearAlgebra.BLAS, β == 0 with a NaN-filled output,
# large sizes, exceptional values, layouts, the wrapper form,
# reproducibility, allocation and concurrent calls.

@testsetup module GemvCases
using InnerBLAS, LinearAlgebra
export test_scalars, algorithms
# Pairs (α, β) with β in {0, 1, other}, and a complex α and β for complex T.
function test_scalars(::Type{T}) where {T}
    R = real(T)
    pairs = Any[(R(0.7), zero(R)), (R(-1.3), one(R)), (R(0.4), R(-2.1))]
    if T <: Complex
        push!(pairs, (T(0.3 - 1.1im), zero(T)), (R(0.8), T(-0.5 + 0.9im)),
              (T(-1.2 + 0.4im), T(0.6 - 0.2im)))
    end
    return pairs
end
# The reference algorithm and the default of the four BLAS types.
algorithms(::Type{T}) where {T} =
    (InnerBLAS.Reference(), InnerBLAS.default_algorithm(InnerBLAS.gemv!, zeros(T, 0, 0),
                                                        zeros(T, 0), zeros(T, 0)))
end

@testitem "gemv!: accuracy" tags = [:other] setup = [TestUtils, GemvCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(60)
    worst = WorstRatios()
    # Every size up to three times the unroll width in each dimension would
    # be too many pairs: each dimension takes every size up to that bound
    # with the other dimension 1 and 3, and both dimensions take random sizes.
    function shapes(alg)
        W, U = alg isa IB.Vectorized ? typeof(alg).parameters : (1, 3)
        return [[(m, n) for m in 0:(3U * W + 1) for n in (1, 3)];
                [(m, n) for n in 0:(3U * W + 1) for m in (1, 3)]; [(0, 0)];
                collect(zip(random_sizes(rng, 3, 4, 200), random_sizes(rng, 3, 4, 200)))]
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in algorithms(T)
        for (m, n) in shapes(alg), trans in ('N', 'T', 'C'), (α, β) in test_scalars(T)
            A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
            x = test_randn(rng, T, n)
            y0 = iszero(β) ? nan_filled(T, m) : test_randn(rng, T, m)
            y = IB.gemv!(trans, α, A, x, β, copy(y0), alg)
            yref = iszero(β) ? zeros(reference_type(T), m) : to_reference(y0)
            exact = IB.gemv!(trans, to_reference(α), to_reference(A), to_reference(x),
                             to_reference(β), yref)
            S = abs(to_reference(α)) .* abs_matvec(op_matrix(trans, A), x)
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(y0)))
            D = IB.rounding_depth(IB.gemv!, alg, T, m, n)
            μ = IB.underflow_weight(IB.gemv!, alg, T, α, m, n)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, trans, alg), error_ratio(y, exact, bound)) <= 1
            # The reference BLAS leaves y unscaled when op(A) has no columns;
            # the quick path is tested separately.
            if m > 0 && n > 0
                ylib = iszero(β) ? zeros(T, m) : copy(y0)
                library = BLAS.gemv!(trans, T(α), A, x, T(β), ylib)
                ratio = error_ratio(y, to_reference(library), library_bound(S, D, n, T))
                @test record!(worst, (T, trans, alg, :BLAS), ratio) <= 1
            end
        end
    end
    report(worst, "gemv!")
end

@testitem "gemv!: large sizes" tags = [:other] setup = [TestUtils, GemvCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(65)
    worst = WorstRatios()
    for (T, m, n) in ((Float32, 40, 50_000), (ComplexF32, 20, 20_000), (Float64, 20, 5_000),
                      (ComplexF64, 10, 2_000))
        for trans in ('N', 'C'), alg in algorithms(T)
            α, β = last(test_scalars(T))
            A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
            x = test_randn(rng, T, n)
            y0 = test_randn(rng, T, m)
            D = IB.rounding_depth(IB.gemv!, alg, T, m, n)
            @test D * unit_roundoff(T) <= 1 / 10
            y = IB.gemv!(trans, α, A, x, β, copy(y0), alg)
            exact = IB.gemv!(trans, to_reference(α), to_reference(A), to_reference(x),
                             to_reference(β), to_reference(y0))
            S = abs(to_reference(α)) .* abs_matvec(op_matrix(trans, A), x) .+
                abs(to_reference(β)) .* abs.(to_reference(y0))
            μ = IB.underflow_weight(IB.gemv!, alg, T, α, m, n)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, trans, m, n, alg), error_ratio(y, exact, bound)) <= 1
        end
    end
    report(worst, "gemv!, large sizes")
end

@testitem "gemv!: exceptional values" tags = [:other] setup = [TestUtils, GemvCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(66)
    # Compared with the reference kernel in higher precision and with the plain
    # expression α*(op(A)*x) + β*y, summed term by term, which forms the same
    # real products. With β == 0 the output holds NaN and is not read.
    function plain(trans, α, A, x, β, y)
        opA = op_matrix(trans, to_reference(A))
        xr = to_reference(x)
        s = [sum(opA[i, j] * xr[j] for j in eachindex(xr); init=zero(eltype(opA)))
             for i in axes(opA, 1)]
        return iszero(β) ? to_reference(α) .* s :
               to_reference(α) .* s .+ to_reference(β) .* to_reference(y)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), trans in ('N', 'T', 'C')
        A0 = trans == 'N' ? test_randn(rng, T, 4, 3) : test_randn(rng, T, 3, 4)
        x0 = test_randn(rng, T, 3)
        y0 = test_randn(rng, T, 4)
        excA = exceptional_copies(A0)
        excx = exceptional_copies(x0)
        cases = [[(A0, x0, y0)]; [(A, x0, y0) for A in excA]; [(A0, x, y0) for x in excx];
                 [(A0, x0, y) for y in exceptional_copies(y0)];
                 [(A, x, y0) for (A, x) in zip(excA, Iterators.cycle(reverse(excx)))]]
        for (α, β) in test_scalars(T), (A, x, y) in cases, alg in algorithms(T)
            iszero(β) && (y = nan_filled(T, 4))
            computed = IB.gemv!(trans, α, A, x, β, copy(y), alg)
            yref = iszero(β) ? zeros(reference_type(T), 4) : to_reference(y)
            reference = IB.gemv!(trans, to_reference(α), to_reference(A), to_reference(x),
                                 to_reference(β), yref)
            @test classes_match(computed, reference)
            @test classes_match(computed, plain(trans, α, A, x, β, y))
        end
    end
end

@testitem "gemv!: subnormal products" tags = [:other] setup = [TestUtils, GemvCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(61)
    # Products and y0 of about s² lie in the subnormal range: 2^-140 for
    # Float32 and 2^-1064 for Float64.
    for (T, s) in ((Float32, 2.0f0^-70), (Float64, 2.0^-532), (ComplexF32, 2.0f0^-70),
                   (ComplexF64, 2.0^-532))
        for trans in ('N', 'C'), (α, β) in test_scalars(T), alg in algorithms(T)
            A = s .* test_randn(rng, T, 6, 6)
            x = s .* test_randn(rng, T, 6)
            y0 = s^2 .* test_randn(rng, T, 6)
            y = IB.gemv!(trans, α, A, x, β, copy(y0), alg)
            exact = IB.gemv!(trans, to_reference(α), to_reference(A), to_reference(x),
                             to_reference(β), to_reference(y0))
            S = abs(to_reference(α)) .* abs_matvec(op_matrix(trans, A), x) .+
                abs(to_reference(β)) .* abs.(to_reference(y0))
            D = IB.rounding_depth(IB.gemv!, alg, T, 6, 6)
            μ = IB.underflow_weight(IB.gemv!, alg, T, α, 6, 6)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test error_ratio(y, exact, bound) <= 1
        end
    end
end

@testitem "gemv!: evaluation, layouts and wrapper form" tags = [:other] setup = [TestUtils, GemvCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(62)
    for T in (Float32, Float64, ComplexF32, ComplexF64), trans in ('N', 'T', 'C')
        for (α, β) in test_scalars(T), alg in algorithms(T)
            m, n = 7, 5
            A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
            x = test_randn(rng, T, n)
            y0 = iszero(β) ? nan_filled(T, m) : test_randn(rng, T, m)
            y = IB.gemv!(trans, α, A, x, β, copy(y0), alg)
            opA = op_matrix(trans, A)
            if alg isa IB.Reference
                # The documented evaluation of one element, written out.
                s = zero(T)
                for j in 1:n
                    s = fma_dot_written(s, opA[3, j], x[j])
                end
                t = iszero(β) ? -zero(T) : scale_written(β, y0[3])
                @test bits_equal(y[3], fma_axpy_written(α, s, T(t)))
            end
            # The wrapper form gives the same bits.
            @test bits_equal(IB.gemv!(α, opA, x, β, copy(y0), alg), y)
            # So does every layout of A, x and y, with β == 0 and with β == 1,
            # which reads y, for one real and one complex type. Each of the
            # vector layouts of x is paired with a matrix layout and with a
            # different vector layout of y.
            T in (Float64, ComplexF32) && (α, β) in test_scalars(T)[1:2] || continue
            matrices = matrix_variants(A)
            for (i, (_, xv)) in enumerate(vector_variants(x))
                Av = matrices[mod1(i, length(matrices))][2]
                yv = vector_variants(y0)[end + 1 - i][2]
                IB.gemv!(trans, α, Av, xv, β, yv, alg)
                @test bits_equal(collect(yv), y)
            end
        end
    end
    # For a real matrix, 'C' and adjoint are the same operation as 'T'.
    A = test_randn(rng, Float64, 4, 6)
    x = test_randn(rng, Float64, 4)
    yt = IB.gemv!('T', 1.5, A, x, 0.0, zeros(6))
    @test bits_equal(IB.gemv!('C', 1.5, A, x, 0.0, zeros(6)), yt)
    @test bits_equal(IB.gemv!(1.5, A', x, 0.0, zeros(6)), yt)
    # β == 0 writes the rounded product α*s, including a negative zero.
    for alg in algorithms(Float64)
        @test bits_equal(IB.gemv!('N', -1.0, [0.0;;], [1.0], 0.0, [NaN], alg), [-0.0])
    end
end

@testitem "gemv!: Vectorized follows its documented order, and allocation" tags = [:other, :allocation] setup = [
    TestUtils, GemvCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(67)
    # 'N' gives the reference kernel's bits for every size, and 'T' and 'C'
    # give for each y[j] the Vectorized{W,1} dot of column j and x, then the
    # store of the reference kernel; the sizes cover the blocks of U
    # vectors, the whole and masked vectors of the pass after them, the
    # groups of U columns and the single columns.
    # Besides the default, unroll counts that are not powers of two, whose
    # remainder blocks repeat: with U = 3 a block of one vector runs twice.
    function orders(::Type{T}) where {T}
        W = typeof(algorithms(T)[2]).parameters[1]
        return (algorithms(T)[2], IB.Vectorized{W,3}(), IB.Vectorized{1,3}(),
                IB.Vectorized{2,5}())
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), (α, β) in test_scalars(T)[2:end]
        for alg in orders(T)
        W, U = typeof(alg).parameters
        sizes = unique([0:(3U * W + 1); 100])
        for (m, n) in [[(m, 5) for m in sizes]; [(6, n) for n in sizes]; [(37, 37)]]
            for trans in ('N', 'T', 'C')
                A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
                x = test_randn(rng, T, n)
                y0 = iszero(β) ? nan_filled(T, m) : test_randn(rng, T, m)
                y = IB.gemv!(trans, α, A, x, β, copy(y0), alg)
                if trans == 'N'
                    expected = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Reference())
                    @test bits_equal(y, expected)
                else
                    expected = copy(y0)
                    for j in 1:m
                        col = view(A, :, j)
                        s = trans == 'C' ? IB.dotc(col, x, IB.Vectorized{W,1}()) :
                            IB.dotu(col, x, IB.Vectorized{W,1}())
                        t = iszero(β) ? -zero(T) : scale_written(β, y0[j])
                        expected[j] = fma_axpy_written(α, s, T(t))
                    end
                    @test bits_equal(y, expected)
                end
            end
        end
        end
    end
    # Streaming{W,U}(min_bytes) takes the column form from min_bytes of
    # matrix with any number of columns, with β == 0 or a workspace, and the
    # blocks otherwise, with the bits of Vectorized{W,U} in every case; the
    # quick paths run its loop.
    for T in (Float32, Float64, ComplexF32, ComplexF64), (α, β) in test_scalars(T)[1:3]
        W, U = typeof(algorithms(T)[2]).parameters
        stream = IB.Streaming{W,U}(0)
        for (m, n) in ((1, 1), (3, 5), (W + 1, 2), (2U * W + 3, 7), (37, 40)),
            trans in ('N', 'T')

            A = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
            x = test_randn(rng, T, n)
            y0 = iszero(β) ? nan_filled(T, m) : test_randn(rng, T, m)
            expected = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Vectorized{W,U}())
            ws = Vector{UInt8}(undef, IB.gemv_workspace_size(T, m, n, stream))
            @test IB.gemv_workspace_size(T, m, n, stream) == m * sizeof(T) + 63
            @test bits_equal(IB.gemv!(trans, α, A, x, β, copy(y0), stream), expected)
            @test bits_equal(IB.gemv!(trans, α, A, x, β, copy(y0), ws, stream), expected)
            trans == 'T' &&
                @test bits_equal(IB.gemv!(α, transpose(A), x, β, copy(y0), ws, stream),
                                 IB.gemv!('T', α, A, x, β, copy(y0), IB.default_algorithm(IB.gemv!, T)))
        end
        @test IB.rounding_depth(IB.gemv!, stream, T, 3, 5) ==
              IB.rounding_depth(IB.gemv!, IB.Vectorized{W,U}(), T, 3, 5)
        y = T[1, 2, 3]
        @test IB.gemv!('N', zero(T), nan_filled(T, 3, 2), nan_filled(T, 2), β, y, stream) ==
              β .* T[1, 2, 3]
        @test isempty(allocations(IB.gemv!, Char, typeof(α), Matrix{T}, Vector{T},
                                  typeof(β), Vector{T}, Vector{UInt8}, typeof(stream)))
    end
    # The column form of 'N', from GEMV_COLUMNS_BYTES on with β == 0, gives
    # the same bits as the blocks, through the entry point and directly.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(algorithms(T)[2]).parameters
        n = IB.GEMV_COLUMNS_MIN + 3U + 2
        m = cld(IB.GEMV_COLUMNS_BYTES, n * sizeof(T)) + W + 3
        A = test_randn(rng, T, m, n)
        x = test_randn(rng, T, n)
        expected = IB.gemv!('N', T(0.7), A, x, zero(real(T)), nan_filled(T, m),
                            IB.Reference())
        @test bits_equal(IB.gemv!('N', T(0.7), A, x, zero(real(T)), nan_filled(T, m)),
                         expected)
        for mc in (1, W - 1, 2W + 1, 5W + 3), nc in (1, U - 1, 2U + 1)
            Ac, xc = A[1:mc, 1:nc], x[1:nc]
            y = nan_filled(T, mc)
            GC.@preserve Ac xc y IB.gemv_n_columns!(Val(W), Val(U), IB.UnitStride(), T,
                                                    T(0.7), IB.ColumnAddress(Ac),
                                                    IB.Contiguous(xc), IB.Contiguous(y), mc,
                                                    nc)
            @test bits_equal(y, IB.gemv!('N', T(0.7), Ac, xc, zero(real(T)),
                                         nan_filled(T, mc), IB.Reference()))
        end
    end
end

@testitem "gemv!: workspace, and allocation" tags = [:other, :allocation] setup = [TestUtils, GemvCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(68)
    # With a workspace, a large matrix with β != 0 takes the column form,
    # whose accumulators are the workspace, with the bits of the reference
    # kernel; the workspace may be a range view, and any address works.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        n = 70
        m = cld(IB.GEMV_COLUMNS_BYTES, n * sizeof(T)) + 11
        A = test_randn(rng, T, m, n)
        x = test_randn(rng, T, n)
        y0 = test_randn(rng, T, m)
        α, β = T(0.3 - 1.1im * (T <: Complex)), T(-0.4)
        expected = IB.gemv!('N', α, A, x, β, copy(y0), IB.Reference())
        alg = algorithms(T)[2]
        bytes = IB.gemv_workspace_size(T, m, n, alg)
        @test bytes == m * sizeof(T) + 63
        @test IB.gemv_workspace_size(T, m, n, IB.Reference()) == 0
        @test IB.gemv_workspace_size(T, 0, 0, alg) == 63
        for (mb, nb) in ((-1, 3), (3, -1), (typemax(Int) ÷ 4 + 1, 3), (typemax(Int), 1))
            @test_throws ArgumentError IB.gemv_workspace_size(T, mb, nb, alg)
        end
        ws = Vector{UInt8}(undef, bytes)
        @test bits_equal(IB.gemv!('N', α, A, x, β, copy(y0), ws), expected)
        @test bits_equal(IB.gemv!(α, A, x, β, copy(y0), ws, alg), expected)
        big = Vector{UInt8}(undef, bytes + 70)
        for offset in (1, 2, 64, 71)
            v = view(big, offset:length(big))
            @test bits_equal(IB.gemv!('N', α, A, x, β, copy(y0), v), expected)
        end
        # The other forms ignore the workspace and give their usual bits.
        @test bits_equal(IB.gemv!('N', α, A, x, zero(T), copy(y0), ws),
                         IB.gemv!('N', α, A, x, zero(T), copy(y0)))
        At = collect(transpose(A))
        @test bits_equal(IB.gemv!('T', α, At, x, β, copy(y0), ws),
                         IB.gemv!('T', α, At, x, β, copy(y0)))
        # A workspace that is too small or not unit-stride raises before
        # anything is written, also for the reference kernel's size of 0.
        y = copy(y0)
        @test_throws ArgumentError IB.gemv!('N', α, A, x, β, y, ws[1:(end - 1)])
        @test_throws ArgumentError IB.gemv!('N', α, A, x, β, y, view(big, 1:2:length(big)))
        @test y == y0
        @test bits_equal(IB.gemv!('N', α, A, x, β, copy(y0), UInt8[], IB.Reference()),
                         expected)
    end
    # The column form with separate accumulators at small sizes, directly.
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (7, 3), (17, 5), (64, 9))
        W, U = typeof(algorithms(T)[2]).parameters
        A = test_randn(rng, T, m, n)
        x = test_randn(rng, T, n)
        y0 = test_randn(rng, T, m)
        β = T(-0.4)
        acc = zeros(T, m)
        y = copy(y0)
        GC.@preserve A x acc y IB.gemv_n_columns!(Val(W), Val(U), IB.UnitStride(), T, T(0.3),
                                                  IB.ColumnAddress(A), IB.Contiguous(x),
                                                  IB.Contiguous(acc), m, n, β,
                                                  IB.Contiguous(y))
        @test bits_equal(y, IB.gemv!('N', T(0.3), A, x, β, copy(y0), IB.Reference()))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V, M, Ws = Vector{T}, Matrix{T}, Vector{UInt8}
        Wv = SubArray{UInt8,1,Vector{UInt8},Tuple{UnitRange{Int}},true}
        @test isempty(allocations(IB.gemv!, Char, T, M, V, T, V, Ws))
        @test isempty(allocations(IB.gemv!, T, Transpose{T,M}, V, T, V, Wv))
    end
end

@testitem "gemv!: mixed element types" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(63)
    A = test_randn(rng, Float32, 5, 4)
    x = test_randn(rng, ComplexF64, 4)
    y = zeros(ComplexF64, 5)
    IB.gemv!('N', 2, A, x, 0, y)
    @test y ≈ 2 .* (Float64.(A) * x)
    # A real matrix and vector with a complex output and a complex β.
    y0 = test_randn(rng, ComplexF64, 5)
    y = IB.gemv!('N', 1.0, test_randn(rng, Float64, 5, 4), test_randn(rng, Float64, 4), 0.5im, copy(y0))
    @test y isa Vector{ComplexF64}
    # The accumulator has the precision of the output: in Float32, 1e8 + 1
    # rounds to 1e8 and the sum would be 0.
    y = IB.gemv!('N', 1.0, Float32[1e8 1 -1e8], ones(Float32, 3), 0.0, zeros(1))
    @test y == [1.0]
    y = IB.gemv!('T', 1.0, Float32[1e8; 1; -1e8;;], ones(Float32, 3), 0.0,
                 zeros(ComplexF64, 1))
    @test y == [1.0 + 0.0im]
    @test IB.accumulator_type(Float32, Float32, Float64) === Float64
    @test IB.accumulator_type(Float32, Float32, ComplexF64) === Float64
    @test IB.accumulator_type(ComplexF32, Float32, Float64) === ComplexF64
    # Elements are promoted before conjugation and negation.
    A8 = [Complex{Int8}(0, -128);;]
    @test IB.gemv!('C', 1.0, A8, [1.0 + 0im], 0.0, zeros(ComplexF64, 1)) == [128.0im]
    @test IB.gemv!('T', 1.0, A8, [1.0im], 0.0, zeros(ComplexF64, 1)) == [128.0 + 0im]
    B = big.([1.0 2.0; 3.0 4.0])
    @test IB.gemv!('T', 1.0, B, big.([1.0, 1.0]), 0.0, zeros(BigFloat, 2)) == [4, 6]
    # A real factor multiplies each component once: treated as a complex
    # number with a zero imaginary part, 2 (Inf + 0im) would give Inf + NaN im.
    for trans in ('N', 'T', 'C')
        y = IB.gemv!(trans, 1.0, [2.0;;], [complex(Inf, 0.0)], 0.0, zeros(ComplexF64, 1))
        @test classes_match(y, [complex(Inf, 0.0)])
        y = IB.gemv!(trans, 1.0, [complex(Inf, 0.0);;], [2.0], 0.0, zeros(ComplexF64, 1))
        @test classes_match(y, [complex(Inf, 0.0)])
        y = IB.gemv!(trans, 2.0, [complex(0.0, Inf);;], [1.0], 0.0, zeros(ComplexF64, 1))
        @test classes_match(y, [complex(0.0, trans == 'C' ? -Inf : Inf)])
    end
end

@testitem "gemv!: allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        M = Matrix{T}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        W = typeof(view(zeros(T, 4), 1:2:3))
        R = real(T)
        @test isempty(allocations(IB.gemv!, Char, T, M, V, T, V))
        @test isempty(allocations(IB.gemv!, Char, R, Ms, W, R, V))
        @test isempty(allocations(IB.gemv!, Char, Int, M, V, Float64, W, IB.Reference))
        @test isempty(allocations(IB.gemv!, T, Transpose{T,M}, V, T, V))
        @test isempty(allocations(IB.gemv!, R, Adjoint{T,M}, W, R, V))
    end
    rng = StableRNG(64)
    A = test_randn(rng, ComplexF64, 40, 30)
    x = test_randn(rng, ComplexF64, 40)
    call(out) = IB.gemv!('C', 0.5 - 1im, A, x, 0.0, out)
    @test concurrent_results_match(call, () -> fill(complex(NaN, NaN), 30), (A, x))
end

@testitem "gemv!: depth and underflow weight" tags = [:other] begin
    const IB = InnerBLAS
    alg = IB.Reference()
    @test IB.rounding_depth(IB.gemv!, alg, Float64, 0, 5) == 0
    @test IB.rounding_depth(IB.gemv!, alg, Float64, 3, 0) == 1
    @test IB.rounding_depth(IB.gemv!, alg, Float64, 3, 5) == 6
    @test IB.rounding_depth(IB.gemv!, alg, ComplexF32, 3, 0) == 2
    @test IB.rounding_depth(IB.gemv!, alg, ComplexF32, 3, 5) == 12
    μ = IB.underflow_weight(IB.gemv!, alg, Float64, -0.5, 3, 5)
    @test 4.5 <= μ <= 4.5 * (1 + 1e-14)
    μ = IB.underflow_weight(IB.gemv!, alg, ComplexF64, 1 - 2im, 3, 5)
    @test sqrt(big(2)) * 34 <= μ <= sqrt(big(2)) * 34 * (1 + 1e-14)
    @test_throws ArgumentError IB.underflow_weight(IB.gemv!, alg, Float64, 1im, 3, 5)
    # Vectorized: the larger of the reference depth and the depth of the
    # Vectorized{W,1} dot of k elements plus the store.
    v = IB.Vectorized{8,4}()
    @test IB.rounding_depth(IB.gemv!, v, Float64, 0, 5) == 0
    @test IB.rounding_depth(IB.gemv!, v, Float64, 3, 0) == 1
    @test IB.rounding_depth(IB.gemv!, v, Float64, 3, 5) == 9
    @test IB.rounding_depth(IB.gemv!, v, Float64, 3, 1000) == 1001
    @test IB.rounding_depth(IB.gemv!, v, ComplexF64, 3, 5) == 17
    @test IB.rounding_depth(IB.gemv!, v, ComplexF64, 3, 1000) == 2002
    @test IB.underflow_weight(IB.gemv!, v, Float64, -0.5, 3, 5) ==
          IB.underflow_weight(IB.gemv!, alg, Float64, -0.5, 3, 5)
end

@testitem "gemv!: beta == 0 stores a real result in a complex y as a conversion" tags = [:other] begin
    const IB = InnerBLAS
    # Real α, A and x with a complex y: the imaginary parts receive no
    # product and are +0.0, and the real parts are those of a real y, including
    # the sign of a zero product, so the result is the conversion of the real
    # result.
    A0 = [1.0 -1.0; 0.0 0.0; -2.0 0.5; 0.0 -0.0]
    for trans in ('N', 'T', 'C'), x in ([3.0, 3.0], [-0.0, 0.0], [1.0, -2.0])
        A = trans == 'N' ? A0 : collect(transpose(A0))
        r = IB.gemv!(trans, 2.0, A, x, 0.0, fill(NaN, 4))
        y = IB.gemv!(trans, 2.0, A, x, 0.0, fill(complex(NaN, NaN), 4))
        @test isequal(y, ComplexF64.(r))
        @test !any(v -> signbit(imag(v)), y)
    end
end

@testitem "gemv!: independent matrix and vector layouts, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(929)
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
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_algorithm(IB.gemv!, zeros(T, 0, 0), T[], T[])
        W, U = typeof(default).parameters
        for rows in 0:(3W * U + 1), flag in ('N', 'T', 'C')
            A = test_randn(rng, T, rows, 5)
            nx, ny = flag == 'N' ? (5, rows) : (rows, 5)
            x0 = test_randn(rng, T, nx)
            for beta in (zero(T), T(0.3)), alg in (default, IB.Streaming{W,U}(0))
                alpha = T <: Real ? T(-0.7) : T(-0.7 + 0.2im)
                y0 = iszero(beta) ? nan_filled(T, ny) : test_randn(rng, T, ny)
                expected = IB.gemv!(flag, alpha, A, x0, beta, copy(y0), default)
                ws = zeros(UInt8, IB.gemv_workspace_size(T, ny, nx, alg))
                for sx in (1, 2, -2, 0), sy in (1, 2, -2, 0)
                    x, y = stepped(x0, sx), stepped(y0, sy)
                    IB.gemv!(flag, alpha, A, x, beta, y, ws, alg)
                    @test bits_equal(collect(y), expected)
                    if abs(sy) == 2
                        @test all(==(T(123)), parent(y)[1:2:end])
                        @test parent(y)[end] == T(123)
                    end
                end
            end
        end
        # A generic x with contiguous A/y can use N column streaming.
        A, x = test_randn(rng, T, W + 3, 7), test_randn(rng, T, 7)
        alg = IB.Streaming{W,U}(0)
        expected = IB.gemv!('N', one(T), A, x, zero(T), zeros(T, W + 3), default)
        @test bits_equal(IB.gemv!('N', one(T), A, GenericVector(x), zero(T),
                                 zeros(T, W + 3), alg), expected)
        V = typeof(view(zeros(T, 20), 2:2:20))
        @test isempty(allocations(IB.gemv!, Char, T, Matrix{T}, V, T, V, typeof(default)))
        @test isempty(allocations(IB.gemv!, Char, T, Matrix{T}, V, T, Vector{T},
                                  Vector{UInt8}, typeof(alg)))
        @test isempty(allocations(IB.gemv!, Char, T, Matrix{T}, Vector{T}, T,
                                  GenericVector{T}, typeof(default)))
    end
end
