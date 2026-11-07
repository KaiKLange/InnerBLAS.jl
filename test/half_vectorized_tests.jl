# Float16, BFloat16 and ComplexF16 storage computed in Float32 by the vectorized bodies
# under the widening algorithm `Widened{Float32}(Vectorized{W,U}())`
#: the loads convert the elements exactly, the
# lanes and the scalar tails compute in Float32, and the store rounds once.
# The items are named `arithmetic: ...` so that the generic-x86 CI job runs
# them.

@testsetup module HalfVectorized
using InnerBLAS, BFloat16s
export TYPES, wide, widened_of, PARAMS

const TYPES = (Float16, BFloat16, ComplexF16)
wide(::Type{Float16}) = Float32
wide(::Type{BFloat16}) = Float32
wide(::Type{ComplexF16}) = ComplexF32
wide(::Type{Float32}) = Float32
wide(::Type{ComplexF32}) = ComplexF32
wide(x::AbstractArray{T}) where {T} = wide(T).(x)
wide(a::Number) = wide(typeof(a))(a)
# The parameters under test: the width of the policy, `default_width(Float32)`
# lanes of the compute type, and narrower and unbalanced ones.
PARAMS(::Type{<:Union{Float16,BFloat16}}) = ((16, 4), (8, 1), (4, 3))
PARAMS(::Type{ComplexF16}) = ((8, 2), (4, 1), (2, 3))
widened_of(W, U) = InnerBLAS.Widened{Float32}(InnerBLAS.Vectorized{W,U}())
end

@testitem "arithmetic: Float16 storage with Float32 computation in dot" tags = [:other] setup = [
    TestUtils, HalfVectorized,
] begin
    using LinearAlgebra, Random, StableRNGs, BFloat16s
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1901)
    worst = WorstRatios()
    for T in TYPES, (W, U) in PARAMS(T)
        alg = widened_of(W, U)
        inner = IB.Vectorized{W,U}()
        sizes = [collect(sizes_upto(U, W)); random_sizes(rng, 2, 100, 2000)]
        for n in unique(sizes)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            xw, yw = wide(x), wide(y)
            for f in (IB.dot, IB.dotc, IB.dotu)
                # The bits of the vectorized algorithm on Float32 copies, in
                # every layout, and the result type of the compute type.
                r = f(x, y, alg)
                @test r isa wide(T) && bits_equal(r, f(xw, yw, inner))
                for ((_, xv), (_, yv)) in zip(vector_variants(x), reverse(vector_variants(y)))
                    @test bits_equal(f(xv, yv, alg), r)
                end
                # The bound of the compute type with the depth of the inner
                # algorithm; no storage rounding for a reduction.
                D = IB.rounding_depth(f, alg, wide(T), n)
                @test D == IB.rounding_depth(f, inner, wide(T), n)
                @test IB.storage_roundings(f, alg, n) == 0
                μ = IB.underflow_weight(f, alg, wide(T), n)
                bound = product_bound(abs_dot(x, y), D, complex_factor(T, 1, 0), μ, wide(T))
                exact = f(to_reference(x), to_reference(y))
                @test record!(worst, (nameof(f), T, W, U), error_ratio(r, exact, bound)) <= 1
            end
        end
    end
    report(worst, "widened vectorized dot")
    # Exceptional values pass through the conversion: an infinity and a NaN
    # of the storage type give the result of the compute type (the imaginary
    # part of a complex product with an infinite part is NaN).
    for T in TYPES
        x = T[1, 2, 3, 4, 5, 6, 7, 8, 9]
        y = copy(x)
        y[5] = T(Inf)
        @test real(IB.dot(x, y, widened_of(4, 2))) == Inf32
        y[5] = T(NaN)
        @test isnan(IB.dot(x, y, widened_of(4, 2)))
    end
    # Empty vectors return the zero of the compute type without reading.
    @test IB.dot(Float16[], Float16[], widened_of(16, 4)) === 0.0f0
end

@testitem "arithmetic: Float16 storage with Float32 computation in gemv!" tags = [:other] setup = [
    TestUtils, HalfVectorized,
] begin
    using LinearAlgebra, Random, StableRNGs, BFloat16s
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1902)
    worst = WorstRatios()
    for T in TYPES, (W, U) in PARAMS(T)
        alg = widened_of(W, U)
        inner = IB.Vectorized{W,U}()
        F = wide(T)
        for (m, n) in [(1, 1), (W - 1, 3), (W + 1, U + 1), (3W + 2, 2U + 3), (40, 37),
                       (2W * U + 5, 50)]
            A = test_randn(rng, T, m, n)
            Aw = wide(A)
            for trans in ('N', 'T', 'C'), α in (F(0.75), T(-1.25)), β in (zero(F), F(-0.5))
                At = trans == 'N' ? A : permutedims(A)
                x = test_randn(rng, T, n)
                y = iszero(β) ? nan_filled(T, m) : test_randn(rng, T, m)
                # The bits of the vectorized algorithm on Float32 copies,
                # rounded once into y, for every layout of x and y.
                expected = T.(IB.gemv!(trans, wide(α), wide(At), wide(x), β,
                                       iszero(β) ? nan_filled(F, m) : wide(y), inner))
                computed = IB.gemv!(trans, α, At, x, β, copy(y), alg)
                @test bits_equal(computed, expected)
                # The output variants are stored into directly: each call of
                # `vector_variants` gives fresh storage.
                for (_, xv) in vector_variants(x), (_, yv) in vector_variants(y)
                    @test bits_equal(collect(IB.gemv!(trans, α, At, xv, β, yv, alg)), expected)
                end
                # The bound: the depth of the inner algorithm in the compute
                # type and one storage rounding.
                exact = IB.gemv!(trans, to_reference(α), to_reference(At), to_reference(x),
                                 to_reference(β), to_reference(iszero(β) ? zeros(T, m) : y))
                absop = abs.(to_reference(trans == 'N' ? At : permutedims(At)))
                S = abs(to_reference(α)) .* (absop * abs.(to_reference(x))) .+
                    abs(to_reference(β)) .* abs.(to_reference(iszero(β) ? zeros(T, m) : y))
                D = IB.rounding_depth(IB.gemv!, alg, F, m, n)
                μ = IB.underflow_weight(IB.gemv!, alg, F, α, m, n)
                @test IB.storage_roundings(IB.gemv!, alg, m, n) == 1
                bound = storage_bound(S, D, complex_factor(T, α, β), μ, F, T; roundings=1)
                @test record!(worst, (:gemv, T, W, U, trans),
                              error_ratio(computed, exact, bound)) <= 1
            end
        end
        # The column form with its workspace of the compute type: the
        # workspace query with the storage type counts Float32 elements.
        m, n = 4096, 64
        A = test_randn(rng, T, m, n)
        x, y = test_randn(rng, T, n), test_randn(rng, T, m)
        ws = zeros(UInt8, IB.gemv_workspace_size(T, m, n, alg))
        @test IB.gemv_workspace_size(T, m, n, alg) == IB.gemv_workspace_size(F, m, n, inner)
        expected = T.(IB.gemv!('N', F(0.5), wide(A), wide(x), F(0.25), wide(y), inner))
        @test bits_equal(IB.gemv!('N', F(0.5), A, x, F(0.25), copy(y), ws, alg), expected)
        streaming = IB.Widened{Float32}(IB.Streaming{W,U}(0))
        @test bits_equal(IB.gemv!('N', F(0.5), A, x, F(0.25), copy(y), ws, streaming), expected)
        # The quick paths scale the output in the compute type.
        @test bits_equal(IB.gemv!('N', zero(F), A, x, F(0.25), copy(y), alg),
                         T.(IB.scale.(F(0.25), wide(y))))
    end
    report(worst, "widened vectorized gemv")
end

@testitem "arithmetic: the widened vectorized algorithm's checks and allocation" tags = [:other, :allocation] setup = [
    TestUtils, HalfVectorized,
] begin
    using LinearAlgebra, BFloat16s
    const IB = InnerBLAS
    alg = widened_of(16, 4)
    h = Float16.(randn(8))
    # Only the kernels whose bodies take the compute type and store once;
    # the dot products have no streaming form, with or without elements.
    @test_throws ArgumentError IB.axpy!(Float16(1), h, copy(h), alg)
    streaming = IB.Widened{Float32}(IB.Streaming{4,1}(0))
    for f in (IB.dot, IB.dotc, IB.dotu)
        @test_throws ArgumentError f(Float16[], Float16[], streaming)
        @test_throws ArgumentError f(h, h, streaming)
    end
    @test_throws ArgumentError IB.trsv!('L', 'N', 'N', Float16.(randn(3, 3) + 3I), h[1:3], alg)
    @test_throws ArgumentError IB.gemm!('N', 'N', Float16(1), Float16.(randn(2, 2)),
                                        Float16.(randn(2, 2)), Float16(0), Float16.(randn(2, 2)),
                                        alg)
    @test_throws ArgumentError IB.asum(h, alg)
    # Storage types: Float16, ComplexF16 and the BLAS types; no integers,
    # no mixed types, and the same structure as the compute type.
    @test_throws ArgumentError IB.dot([1, 2], [3, 4], alg)
    @test_throws ArgumentError IB.dot(h, Float32.(h), alg)
    # A complex storage type takes the complex compute type of the policy.
    c = ComplexF16.(h, h)
    @test IB.dot(c, c, alg) === IB.dot(ComplexF32.(c), ComplexF32.(c), IB.Vectorized{16,4}())
    @test IB.dot(Float32.(h), Float32.(h), alg) === IB.dot(Float32.(h), Float32.(h),
                                                            IB.Vectorized{16,4}())
    @test IB.dot(Float64.(h), Float64.(h), IB.Widened{Float32}(IB.Vectorized{8,4}())) ===
          IB.dot(Float64.(h), Float64.(h), IB.Vectorized{8,4}())
    @test IB.dot(h, h, IB.Widened{Float64}(IB.Vectorized{8,4}())) isa Float64
    # The empty case still validates the algorithm.
    @test_throws ArgumentError IB.dot(Int[], Int[], alg)
    # The storage layout selects the vector paths for Float16 arrays.
    @test IB.kernel_layout(alg, h, h) === IB.UnitStride()
    @test IB.kernel_layout(alg, view(h, 1:2:8), h) === IB.NonUnitStride()
    @test IB.kernel_layout(IB.Vectorized{16,4}(), h, h) === IB.GenericLayout()
    # No default algorithm widens.
    @test IB.default_algorithm(IB.dotc, h, h) === IB.Reference()
    @test IB.default_algorithm(IB.gemv!, Float16.(randn(2, 2)), h[1:2], h[1:2]) === IB.Reference()
    # The widened calls allocate nothing.
    @test isempty(allocations(IB.dot, Vector{Float16}, Vector{Float16}, typeof(alg)))
    @test isempty(allocations(IB.gemv!, Char, Float32, Matrix{Float16}, Vector{Float16}, Float32,
                              Vector{Float16}, typeof(alg)))
    @test isempty(allocations(IB.gemv!, Char, Float32, Matrix{Float16}, Vector{Float16}, Float32,
                              Vector{Float16}, Vector{UInt8}, typeof(alg)))
    # BFloat16 storage takes the compute type Float32 only, whose stores
    # round once; its lanes load and store through their bits.
    b = BFloat16.(randn(8))
    @test IB.kernel_layout(alg, b, b) === IB.UnitStride()
    @test_throws ArgumentError IB.dot(b, b, IB.Widened{Float64}(IB.Vectorized{8,4}()))
    @test_throws ArgumentError IB.dot(b, h, alg)
    @test isempty(allocations(IB.dot, Vector{BFloat16}, Vector{BFloat16}, typeof(alg)))
    @test isempty(allocations(IB.gemv!, Char, Float32, Matrix{BFloat16}, Vector{BFloat16},
                              Float32, Vector{BFloat16}, typeof(alg)))
end
