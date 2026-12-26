# Tests of `trmm!`: the bits of `trmv!` on each column or row
# for every algorithm, side, flag and scalar, the reference order against an
# elementwise form written in the test, the other triangle and a unit
# diagonal not read; accuracy in higher precision and against
# LinearAlgebra.BLAS; the quick paths, layouts, errors, allocation,
# concurrent calls and the depths.

@testsetup module TrmmCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export trmm_operands, trmm_expected, trmm_reference, trmm_scalars, op_triangle,
       triangular_algorithms
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))
function trmm_operands(rng, ::Type{T}, side, uplo, diag, m, n) where {T}
    A = triangular_matrix(rng, T, uplo, diag, side == 'L' ? m : n)
    return A, [triangular_normal(rng, T) for _ in 1:m, _ in 1:n]
end
# The product of trmv! with the algorithm on each column for the left
# side, as the docstring states it, then the scaling; the right side is
# the reference order for every algorithm.
function trmm_expected(side, uplo, trans, diag, α, A, B, alg)
    side == 'R' && return trmm_reference(side, uplo, trans, diag, α, A, B)
    # A complex type takes the reference order on the left for every flag.
    eltype(B) <: Complex && return trmm_reference(side, uplo, trans, diag, α, A, B)
    m, n = size(B)
    # A real vectorized product with op(A) transposed takes the reference
    # order at the sizes of TRMM_TRANSPOSED_TILES.
    lower = (uplo == 'L') == (trans == 'N')
    if alg isa IB.Vectorized && trans != 'N' && IB.trmm_real_tiles(eltype(B), lower, m, n)
        return trmm_reference(side, uplo, trans, diag, α, A, B)
    end
    R = copy(B)
    for j in 1:n
        x = IB.trmv!(uplo, trans, diag, A, R[:, j], alg)
        R[:, j] = IB.scale.(α, x)
    end
    return R
end
# The reference order written out: each element the inner product of its
# row of op(A) for the left side, or its column for the right side, with
# the vector, from the diagonal outward, a real one on a unit diagonal,
# then the scaling.
function trmm_reference(side, uplo, trans, diag, α, A, B)
    T = promote_type(eltype(A), eltype(B))
    M = op_triangle(T, A, uplo, trans, diag)
    m, n = size(B)
    k = side == 'L' ? m : n
    lower = (uplo == 'L') == (trans == 'N')
    R = similar(B, T)
    for j in 1:n, i in 1:m
        s = zero(T)
        # The index of the vector element on the diagonal and the direction
        # of the traversal of the triangle in the vector's index.
        d = side == 'L' ? i : j
        outward = (side == 'L') == lower ? (d:-1:1) : (d:k)
        for p in outward
            a = p == d && diag == 'U' ? one(real(T)) :
                side == 'L' ? M[i, p] : M[p, j]
            b = side == 'L' ? B[p, j] : B[i, p]
            s = IB.fma_dot(s, a, T(b))
        end
        R[i, j] = IB.scale(α, s)
    end
    return R
end
trmm_scalars(::Type{T}) where {T} =
    T <: Complex ? (one(real(T)), real(T)(0.7), T(0.3, -1.1)) : (one(T), T(0.7), T(-2.5))
triangular_algorithms(::Type{T}) where {T} =
    (IB.default_algorithm(IB.trmv!, zeros(T, 0, 0), zeros(T, 0)), IB.Vectorized{4,2}(),
     IB.Vectorized{2,3}(), IB.Reference())
end

@testitem "trmm!: the bits of trmv! on each column or row" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2701)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in triangular_algorithms(T)
        W = alg isa IB.Reference ? 4 : typeof(alg).parameters[1]
        shapes = [(k, 3) for k in 0:(3W + 1)]
        append!(shapes, [(3, k) for k in 0:(3W + 1)])
        append!(shapes, [(m, n) for (m, n) in zip(random_sizes(rng, 3, 20, 90),
                                                  random_sizes(rng, 3, 20, 90))])
        for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
            diag in ('U', 'N'), α in trmm_scalars(T)
            A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
            expected = trmm_expected(side, uplo, trans, diag, α, A, B, alg)
            @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), alg), expected)
            if alg isa IB.Reference || side == 'R' || T <: Complex
                @test bits_equal(expected, trmm_reference(side, uplo, trans, diag, α, A, B))
            end
            # Every layout of each operand, the other dense, at the shapes
            # around one vector and the last scalar.
            (m in (1, W - 1, W, W + 1, 2W + 1) && n == 3 && α == last(trmm_scalars(T))) ||
                continue
            for (_, Av) in matrix_variants(A)
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, Av, copy(B), alg), expected)
            end
            for (_, Bv) in matrix_variants(B)
                @test bits_equal(collect(IB.trmm!(side, uplo, trans, diag, α, A, Bv, alg)),
                                 expected)
            end
        end
    end
end

@testitem "trmm!: accuracy" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2702)
    worst = WorstRatios()
    # The default and the reference: the other algorithms give the bits of
    # one of them, which the item above checks.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        alg in (first(triangular_algorithms(T)), IB.Reference())
        for (m, n) in [(5, 7), (7, 5), (40, 33), (33, 40), (150, 20), (20, 150)],
            side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
            α in trmm_scalars(T)[2:end]
            A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
            r = IB.trmm!(side, uplo, trans, diag, α, A, copy(B), alg)
            Mr = op_triangle(reference_type(T), A, uplo, trans, diag)
            Br = to_reference(B)
            exact = to_reference(α) .* (side == 'L' ? Mr * Br : Br * Mr)
            S = abs(to_reference(α)) .* (side == 'L' ? abs.(Mr) * abs.(Br) : abs.(Br) * abs.(Mr))
            k = side == 'L' ? m : n
            D = IB.rounding_depth(IB.trmm!, alg, T, k)
            μ = IB.underflow_weight(IB.trmm!, alg, T, α, k)
            bound = product_bound(S, D, complex_factor(T, α, 0), μ, T)
            @test record!(worst, (T, alg), error_ratio(r, exact, bound)) <= 1
            # The BLAS on the stored triangle with zeros elsewhere.
            Az = replace(A, T(NaN) => zero(T))
            library = BLAS.trmm!(side, uplo, trans, diag, T(α), Az, copy(B))
            @test record!(worst, (T, alg, :BLAS),
                          error_ratio(r, to_reference(library), library_bound(S, D, k, T))) <= 1
        end
    end
    report(worst, "trmm!")
end

@testitem "trmm!: quick paths, mixed types and errors" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2703)
    for T in (Float64, ComplexF32), side in ('L', 'R')
        m, n = 6, 5
        A, B = trmm_operands(rng, T, side, 'U', 'N', m, n)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        # An empty B returns B; α == 0 writes zeros without reading A or B.
        E = zeros(T, 0, 3)
        @test IB.trmm!(side, 'U', 'N', 'N', α, zeros(T, side == 'L' ? 0 : 3,
                                                      side == 'L' ? 0 : 3), E) === E
        Z = IB.trmm!(side, 'U', 'N', 'N', zero(T), nan_filled(T, size(A)...), nan_filled(T, m, n))
        @test all(iszero, Z) && all(z -> !signbit(real(z)), Z)
        # A unit diagonal and the other triangle are not read: the fixture
        # holds NaN there, and the result is finite.
        Au, Bu = trmm_operands(rng, T, side, 'L', 'U', m, n)
        @test all(isfinite, IB.trmm!(side, 'L', 'T', 'U', α, Au, copy(Bu)))
        # Errors before any write.
        B1 = copy(B)
        wrong = zeros(T, side == 'L' ? m : n, side == 'L' ? m + 1 : n + 1)
        @test_throws DimensionMismatch IB.trmm!(side, 'U', 'N', 'N', α, wrong, B1)
        @test_throws DimensionMismatch IB.trmm!(side, 'U', 'N', 'N', α, A[1:end-1, 1:end-1], B1)
        @test_throws ArgumentError IB.trmm!('X', 'U', 'N', 'N', α, A, B1)
        @test_throws ArgumentError IB.trmm!(side, 'X', 'N', 'N', α, A, B1)
        @test_throws ArgumentError IB.trmm!(side, 'U', 'X', 'N', α, A, B1)
        @test_throws ArgumentError IB.trmm!(side, 'U', 'N', 'X', α, A, B1)
        @test_throws ArgumentError IB.trmm!(side, 'U', 'N', 'N', α, A, B1, IB.Unpacked{8,1,6,1}())
        @test_throws ArgumentError IB.trmm!(side, 'U', 'N', 'N', α, A, B1,
                                            IB.Widened{Float64}(IB.Vectorized{4,2}()))
        @test bits_equal(B1, B)
        T <: Real && @test_throws ArgumentError IB.trmm!(side, 'U', 'N', 'N', 1.0 + 1.0im, A, B1)
        # Mixed element types take the reference in the promoted type, and
        # the widened reference computes in the wider type.
        Am = Float32.(real.(A))
        @test IB.default_algorithm(IB.trmm!, Am, B) === IB.Reference()
        @test bits_equal(IB.trmm!(side, 'U', 'N', 'N', α, Am, copy(B)),
                         IB.trmm!(side, 'U', 'N', 'N', α, T.(Am), copy(B), IB.Reference()))
        if T <: Real
            h = Float16.(A)
            hB = Float16.(B)
            @test IB.trmm!(side, 'U', 'N', 'N', 0.5, h, copy(hB), IB.Widened{Float32}(IB.Reference())) ==
                  Float16.(IB.trmm!(side, 'U', 'N', 'N', 0.5f0, Float32.(h), Float32.(hB),
                                    IB.Reference()))
        end
    end
    # A scalar beyond the range of the output type whose product fits: the
    # scaling runs in the compute type, Float64 here, and the one store
    # rounds the scaled sum, on both sides and for every flag.
    A64 = reshape([1.0], 1, 1)
    for side in ('L', 'R'), trans in ('N', 'T', 'C')
        B32 = reshape(Float32[1e-10], 1, 1)
        @test IB.trmm!(side, 'U', trans, 'N', 1e40, A64, B32) == reshape([Float32(1e40 * Float64(1.0f-10))], 1, 1)
    end
    A64 = [2.0 0.5; 0.0 3.0]
    for side in ('L', 'R')
        B32 = Float32[1e-10 2e-10; 3e-10 4e-10]
        expected = Float32.(trmm_reference(side, 'U', 'N', 'N', 1e40, A64, Float64.(B32)))
        @test bits_equal(IB.trmm!(side, 'U', 'N', 'N', 1e40, A64, copy(B32)), expected)
    end
    # A zero element of A times an infinity of B gives NaN in every
    # algorithm, as in the reference order: no product is omitted.
    for T in (Float32, Float64, ComplexF64), alg in triangular_algorithms(T)
        Az = T[1 0; NaN 1]
        for (side, Bz) in (('R', T[Inf 1]), ('L', reshape(T[1, Inf], 2, 1)))
            expected = trmm_reference(side, 'U', 'N', 'N', 1, Az, Bz)
            @test isnan(expected[side == 'R' ? 2 : 1])
            @test bits_equal(IB.trmm!(side, 'U', 'N', 'N', 1, Az, copy(Bz), alg),
                             trmm_expected(side, 'U', 'N', 'N', 1, Az, Bz, alg))
            side == 'R' && @test bits_equal(IB.trmm!(side, 'U', 'N', 'N', 1, Az, copy(Bz), alg),
                                            expected)
        end
    end
    # The conjugate transpose on the right takes the direct products in
    # every algorithm, with the same signed zeros.
    for alg in triangular_algorithms(ComplexF64)
        Ac = reshape(ComplexF64[1 + 0im], 1, 1)
        r = only(IB.trmm!('R', 'U', 'C', 'N', 1, Ac, copy(Ac), alg))
        @test bits_equal(r, complex(1.0, 0.0))
    end
    # Integer components, as trmv! accepts them: exact against BigInt.
    A = [2 1 -1; 0 3 2; 0 0 -2]
    B = [1 2; -3 4; 5 -6]
    @test IB.trmm!('L', 'U', 'N', 'N', 2, A, copy(B)) == 2 * (A * B)
    @test IB.trmm!('R', 'U', 'T', 'U', 1, A, Matrix(B')) ==
          Matrix(B') * transpose(UnitUpperTriangular(A))
end

@testitem "trmm!: complex scaling rounds twice" tags = [:structured] begin
    const IB = InnerBLAS
    x, y = nextfloat(1.0), nextfloat(0.25)
    z = complex(x, y)
    # Trace the real component of α*(A*B) for α = A[1,1] = B[1,1] = z.
    r1 = x * x
    r2 = fma(-y, y, r1)
    s = fma(y, x, x * y)
    r3 = x * r2
    r4 = fma(-y, s, r3)
    @test BigFloat(r1) != BigFloat(x)^2
    @test BigFloat(r2) != BigFloat(r1) - BigFloat(y)^2
    @test BigFloat(r3) != BigFloat(x) * BigFloat(r2)
    @test BigFloat(r4) != BigFloat(r3) - BigFloat(y) * BigFloat(s)
    B = IB.trmm!('L', 'U', 'N', 'N', z, fill(z, 1, 1), fill(z, 1, 1), IB.Reference())
    @test real(only(B)) == r4
    @test IB.rounding_depth(IB.trmm!, IB.Reference(), ComplexF64, 1) == 4
    @test IB.rounding_depth(IB.trmm!, IB.Reference(), Float64, 1) == 2
end

@testitem "trmm!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, Level3AllocationCases, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2704)
    check_trmm_allocations(DEFAULT_ALLOCATION_TYPES)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n = 40, 30
        A, B = trmm_operands(rng, T, 'R', 'L', 'N', m, n)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        call(out) = IB.trmm!('R', 'L', 'C', 'N', α, A, copyto!(out, B))
        @test concurrent_results_match(call, () -> copy(B), (A, B))
        # The depth: that of trmv! for the order plus the scaling.
        for alg in triangular_algorithms(T), k in (0, 1, 5, 64, 200)
            @test IB.rounding_depth(IB.trmm!, alg, T, k) ==
                  IB.rounding_depth(IB.trmv!, alg, T, k) +
                  IB.rounding_depth(IB.scal!, IB.Reference(), T, k)
            @test IB.underflow_weight(IB.trmm!, alg, T, α, k) >=
                  (k == 0 ? 0 : abs(α) * IB.underflow_weight(IB.trmv!, alg, T, k))
        end
        @test_throws ArgumentError IB.rounding_depth(IB.trmm!, IB.Reference(), T, -1)
    end
    @test IB.default_algorithm(IB.trmm!, zeros(Float64, 2, 2), zeros(Float64, 2, 2)) ===
          IB.default_algorithm(IB.trmv!, zeros(Float64, 2, 2), zeros(Float64, 2))
    @test IB.default_algorithm(IB.trmm!, zeros(Float16, 2, 2), zeros(Float16, 2, 2)) ===
          IB.Reference()
end

@testitem "trmm!: Float64 and ComplexF32 allocation checks" tags = [:sweep, :structured, :allocation] setup = [Level3AllocationCases] begin
    check_trmm_allocations(SWEEP_ALLOCATION_TYPES)
end

@testitem "trmm!: BySize gives the bits of the default, and allocation" tags = [:structured, :allocation] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2707)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        # The default tile and that of the AVX-512 profile, whose products
        # differ in their tiles and packed blocks.
        algs = (IB.default_gemm(T), IB.gemm_profile(T, :avx512).bysize)
        shapes = [(1, 1), (7, 13), (64, 9), (65, 9), (97, 70), (9, 257), (130, 257)]
        for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
            diag in ('U', 'N')
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
            expected = IB.trmm!(side, uplo, trans, diag, α, A, copy(B))
            wd = zeros(UInt8, IB.trmm_workspace_size(T, side, m, n))
            @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), wd), expected)
            for alg in algs
                ws = fill(0xff, IB.trmm_workspace_size(T, side, m, n, alg))
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), alg), expected)
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), ws, alg),
                                 expected)
            end
        end
        p = last(algs)
        # The left side packs above order 64 for a real type and from
        # TRMM_LEFT_PACK_ORDER for a complex one.
        k = T <: Real ? 65 : IB.TRMM_LEFT_PACK_ORDER
        @test IB.trmm_workspace_size(T, 'L', k, 9, p) > 0
        @test IB.trmm_workspace_size(T, 'L', k - 1, 9, p) == 0
        T <: Real && @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', one(T),
                                                         zeros(T, 65, 65), zeros(T, 65, 9),
                                                         UInt8[], p)
        @test IB.rounding_depth(IB.trmm!, p, T, 70) ==
              IB.rounding_depth(IB.trmm!, IB.default_triangular(T), T, 70)
        @test IB.underflow_weight(IB.trmm!, p, T, 2, 70) ==
              IB.underflow_weight(IB.trmm!, IB.default_triangular(T), T, 2, 70)
        M = Matrix{T}
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, typeof(p)))
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, Vector{UInt8},
                                  typeof(p)))
        # Only trmm! takes it among the triangular kernels.
        @test_throws ArgumentError IB.trmv!('U', 'N', 'N', zeros(T, 2, 2), zeros(T, 2), p)
        @test_throws ArgumentError IB.trsv!('U', 'N', 'N', zeros(T, 2, 2), zeros(T, 2), p)
    end
    @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, zeros(Float16, 2, 2),
                                        zeros(Float16, 2, 2), IB.default_gemm(Float64))
end

@testitem "trmm!: packed and with a workspace, and allocation" tags = [:structured, :allocation] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2705)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.lanes_of(T, 64)
        # The default blocks, and small blocks that split every operand.
        packed = (IB.default_gemm(T).packed, IB.Packed{W,2,3,1}(2W + 1, 24, 7))
        shapes = [(k, 5) for k in (1, 63, 64, 65, 97, 130)]
        append!(shapes, [(5, k) for k in (1, 63, 64, 65, 130, 257, 300)])
        append!(shapes, [(m, n) for (m, n) in zip(random_sizes(rng, 3, 20, 300),
                                                  random_sizes(rng, 3, 20, 300))])
        push!(shapes, (300, 140), (140, 300))
        for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
            diag in ('U', 'N')
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
            reference = IB.trmm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
            # Every packed algorithm gives the bits of the reference, with a
            # workspace of any contents.
            for alg in packed
                ws = fill(0xff, IB.trmm_workspace_size(T, side, m, n, alg))
                @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), ws, alg),
                                 reference)
            end
            # The vectorized algorithm with its workspace gives its own bits.
            alg = first(triangular_algorithms(T))
            ws = fill(0xff, IB.trmm_workspace_size(T, side, m, n, alg))
            @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), ws, alg),
                             IB.trmm!(side, uplo, trans, diag, α, A, copy(B), alg))
        end
        # A right product of the order and the rows from which every flag
        # packs (`TRMM_RIGHT_PACK`) gives the bits of the unpacked groups.
        th = IB.trmm_right_pack(T)
        o = max(th.order, th.transposed_order)
        m = max(th.rows, th.transposed_rows,
                cld(max(th.bytes, th.transposed_bytes), o * sizeof(T)))
        alg = first(triangular_algorithms(T))
        ws = fill(0xff, IB.trmm_workspace_size(T, 'R', m, o, alg))
        for uplo in ('U', 'L'), trans in (T <: Complex ? ('N', 'C') : ('N', 'T'))
            @test IB.trmm_packs(T, false, IB.op_flag(trans, T), m, o)
            A, B = trmm_operands(rng, T, 'R', uplo, 'N', m, o)
            @test bits_equal(IB.trmm!('R', uplo, trans, 'N', 2, A, copy(B), ws, alg),
                             IB.trmm!('R', uplo, trans, 'N', 2, A, copy(B), alg))
        end
        # Without a workspace or with a short one, before any write.
        A, B = trmm_operands(rng, T, 'L', 'U', 'N', 70, 3)
        B1 = copy(B)
        alg = last(packed)
        @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, B1, alg)
        short = zeros(UInt8, IB.trmm_workspace_size(T, 'L', 70, 3, alg) - 1)
        @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', 1, A, B1, short, alg)
        @test bits_equal(B1, B)
        # Workspace sizes: none for the vectorized algorithm on small orders
        # and the packed blocks otherwise.
        d = IB.default_algorithm(IB.trmm!, T)
        @test IB.trmm_workspace_size(T, 'L', 64, 1000, d) == 0
        @test (IB.trmm_workspace_size(T, 'L', 65, 1, d) > 0) == (T <: Real)
        @test IB.trmm_workspace_size(T, 'R', 127, 256, d) == 0
        # A real right product packs a `B` with columns nearly a multiple of
        # 4 KiB apart from 192 rows and order 192 for Float64 or 320 for
        # Float32, with the bits of the unpacked groups; the query, which
        # does not know the stride, needs a workspace from these sizes.
        order = T === Float64 ? 192 : 320
        for fa in (IB.NoTrans(), IB.Trans()), (r, n) in ((192, order), (191, order),
                                                         (192, order - 1))
            near = T <: Real && r == 192 && n == order
            @test IB.trmm_packs(T, false, fa, r, n, 4088) == near
            @test IB.trmm_packs(T, false, fa, r, n, 4096) == IB.trmm_page_packs(T, r, n)
            @test !IB.trmm_packs(T, false, fa, r, n)
            @test (IB.trmm_workspace_size(T, 'R', r, n, d) > 0) ==
                  (near || IB.trmm_page_packs(T, r, n))
        end
        if T <: Real
            ld = 4096 ÷ sizeof(T) - 1
            An, _ = trmm_operands(rng, T, 'R', 'L', 'N', 192, order)
            P = test_randn(rng, T, ld, order)
            wsn = fill(0xff, IB.trmm_workspace_size(T, 'R', 192, order, d))
            for trans in ('N', 'T')
                X = IB.trmm!('R', 'L', trans, 'N', 2, An, copy(P)[1:192, :], d)
                Q = copy(P)
                IB.trmm!('R', 'L', trans, 'N', 2, An, view(Q, 1:192, :), wsn, d)
                @test bits_equal(Q[1:192, :], X)
                @test bits_equal(Q[193:end, :], P[193:end, :])
            end
        end
        # The right side packs from the order, the rows and the bytes of B
        # of TRMM_RIGHT_PACK for each flag of op(A); the query needs a
        # workspace where some flag packs.
        th = IB.trmm_right_pack(T)
        for (fa, o, r, b) in ((IB.NoTrans(), th.order, th.rows, th.bytes),
                              (IB.Trans(), th.transposed_order, th.transposed_rows,
                               th.transposed_bytes))
            n = max(o, cld(b, r * sizeof(T)))
            @test IB.trmm_packs(T, false, fa, r, n)
            @test IB.trmm_workspace_size(T, 'R', r, n) > 0
            @test !IB.trmm_packs(T, false, fa, r - 1, n)
            @test !IB.trmm_packs(T, false, fa, cld(b, (o - 1) * sizeof(T)), o - 1)
            short = cld(b, r * sizeof(T)) - 1
            short >= o && @test !IB.trmm_packs(T, false, fa, r, short)
        end
        @test IB.trmm_workspace_size(T, 'R', 63, 4096) == 0
        # A real right product packs a `B` whose columns do not all start at
        # a multiple of 64 bytes from order 200 with 300 rows or order 320
        # with 200 rows with op(A) transposed, and from order 320 with 520
        # rows with op(A) = A
        # (`trmm_unaligned_packs`), with the bits of the unpacked groups.
        for (fa, r, n) in ((IB.Trans(), 300, 200), (IB.Trans(), 200, 320),
                           (IB.NoTrans(), 520, 320))
            @test IB.trmm_packs(T, false, fa, r, n, 0, 0, false) == (T <: Real)
            @test !IB.trmm_packs(T, false, fa, r, n, 0, 0, true)
            @test !IB.trmm_packs(T, false, fa, r - 1, n, 0, 0, false)
            @test !IB.trmm_packs(T, false, fa, r, n - 1, 0, 0, false)
        end
        @test !IB.trmm_packs(T, false, IB.NoTrans(), 519, 319, 0, 0, false)
        @test (IB.trmm_workspace_size(T, 'R', 300, 200, d) > 0) == (T <: Real)
        @test (IB.trmm_workspace_size(T, 'R', 299, 200, d) > 0) ==
              IB.trmm_near_packs(T, 299, 200)
        if T <: Real
            Au, _ = trmm_operands(rng, T, 'R', 'L', 'N', 520, 320)
            Pu = test_randn(rng, T, 523, 320)
            wsu = fill(0xff, IB.trmm_workspace_size(T, 'R', 520, 320, d))
            @test !IB.columns_aligned(IB.UnitStride(), view(Pu, 1:520, :))
            for trans in ('N', 'T')
                X = IB.trmm!('R', 'L', trans, 'N', 2, Au, copy(Pu)[1:520, :], d)
                Q = copy(Pu)
                IB.trmm!('R', 'L', trans, 'N', 2, Au, view(Q, 1:520, :), wsu, d)
                @test bits_equal(Q[1:520, :], X)
                @test bits_equal(Q[521:end, :], Pu[521:end, :])
            end
        end
        @test IB.trmm_workspace_size(T, 'R', 32, 257) == 0
        # A right product packs a `B` whose columns are a multiple of 4 KiB
        # apart (`trmm_page_packs`) and, with op(A) transposed, an `A` whose
        # columns are (`trmm_a_page_packs`), from smaller sizes, with the
        # bits of the unpacked groups.
        r, n = T <: Complex ? (128, 400) : (64, 320)
        for fa in (IB.NoTrans(), IB.Trans())
            @test IB.trmm_packs(T, false, fa, r, n, 8192)
            @test !IB.trmm_packs(T, false, fa, r - 1, n, 8192)
            @test !IB.trmm_packs(T, false, fa, r, n - 1, 8192)
            @test !IB.trmm_packs(T, false, fa, r, n, 8200)
        end
        ra, na = T === ComplexF64 ? (96, 640) : (64, 320)
        @test IB.trmm_packs(T, false, IB.Trans(), ra, na, 8200, 4096) == (T !== ComplexF32)
        @test !IB.trmm_packs(T, false, IB.NoTrans(), ra, na, 8200, 4096)
        @test !IB.trmm_packs(T, false, IB.Trans(), ra - 1, na, 8200, 4096)
        @test !IB.trmm_packs(T, false, IB.Trans(), ra, na, 8200, 4104)
        @test IB.trmm_workspace_size(T, 'R', r, n, d) > 0
        ldp = 4096 ÷ sizeof(T)
        Ap = test_randn(rng, T, 2ldp, n)
        Bp = test_randn(rng, T, ldp, n)
        wsp = fill(0xff, IB.trmm_workspace_size(T, 'R', r, n, d))
        for trans in ('N', T <: Complex ? 'C' : 'T'), (Av, ld) in ((Ap[1:n, :], ldp),
                                                                   (view(Ap, 1:n, :), ldp + 1))
            P = ld == ldp ? copy(Bp) : test_randn(rng, T, ld, n)
            X = IB.trmm!('R', 'L', trans, 'N', 2, Av, P[1:r, :], d)
            Q = copy(P)
            IB.trmm!('R', 'L', trans, 'N', 2, Av, view(Q, 1:r, :), wsp, d)
            @test bits_equal(Q[1:r, :], X)
            @test bits_equal(Q[(r + 1):end, :], P[(r + 1):end, :])
        end
        @test IB.trmm_workspace_size(T, 'L', 0, 0, alg) > 0
        # A byte count beyond Int128 is rejected, not wrapped.
        huge = IB.Packed{2,1,2,1}(1 << 62, 1 << 62, 1 << 62)
        for side in ('L', 'R')
            @test_throws ArgumentError IB.trmm_workspace_size(T, side, 1 << 62, 1 << 62, huge)
        end
        @test IB.rounding_depth(IB.trmm!, alg, T, 70) ==
              IB.rounding_depth(IB.trmm!, IB.Reference(), T, 70)
        # Strided operands take the reference loops.
        Av = view(zeros(T, 140, 140), 1:2:140, 1:2:140)
        Av .= A
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', 70, 3, alg))
        @test bits_equal(IB.trmm!('L', 'U', 'N', 'N', 1, Av, copy(B), ws, alg),
                         IB.trmm!('L', 'U', 'N', 'N', 1, A, copy(B), IB.Reference()))
        M = Matrix{T}
        V = Vector{UInt8}
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, V, typeof(alg)))
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, V))
    end
end

@testitem "trmm!: packed partial row blocks take the tile of fewer vectors" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3301)
    # A last block of at most W rows of a tile of two vectors is computed by
    # the tile of one vector; every number of rows up to three blocks, on the
    # diagonal blocks of the left side and in the products of both sides,
    # gives the bits of the reference.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.lanes_of(T, 64)
        alg = IB.Packed{W,2,3,1}(2W + 1, 24, 7)
        for m in 1:(6W + 1), side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C')
            n = side == 'L' ? 5 : rand(rng, (9, 30))
            diag = rand(rng, ('U', 'N'))
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
            reference = IB.trmm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
            ws = fill(0xff, IB.trmm_workspace_size(T, side, m, n, alg))
            @test bits_equal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), ws, alg),
                             reference)
        end
    end
end

@testitem "trmm!: right groups take the full vectors left in one block" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3302)
    # The groups of output columns of the right side solve the full vectors
    # after the blocks of four (two for a complex type) in one block of
    # fewer vectors; every number of rows up to four blocks, in groups and
    # in the columns after them, gives the bits of the reference.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        alg = IB.default_algorithm(IB.trmv!, zeros(T, 0, 0), zeros(T, 0))
        W = typeof(alg).parameters[1]
        for m in 1:(4W + 1), uplo in ('U', 'L'), trans in ('N', 'T', 'C')
            n = rand(rng, (9, 14))
            diag = rand(rng, ('U', 'N'))
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, 'R', uplo, diag, m, n)
            reference = trmm_reference('R', uplo, trans, diag, α, A, B)
            @test bits_equal(IB.trmm!('R', uplo, trans, diag, α, A, copy(B)), reference)
            # The groups read A by its address and strides; an A of the
            # generic layout leaves every column to the column form.
            m in (1, W, 2W + 1, 4W + 1) || continue
            for (_, Av) in matrix_variants(A)
                @test bits_equal(IB.trmm!('R', uplo, trans, diag, α, Av, copy(B)), reference)
            end
        end
    end
end

@testitem "trmm!: complex left tiles of 64-byte vectors give the bits of the reference" tags = [:structured] setup = [TestUtils, TrmmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3303)
    # The complex left products without the packed driver take tiles of
    # 64-byte vectors: 2 vectors by 4 columns in blocks for op(A) = A from
    # order 2W, and groups of 1 vector by NR columns with all their steps for
    # op(A) transposed from order 4W; the tile of the default gemm! below.
    # Every order up to four vectors and larger ones, columns in full groups
    # and after them, an infinite and a negative zero in B, every flag, with
    # and without a workspace, give the bits of the reference order.
    for T in (ComplexF32, ComplexF64)
        W = IB.default_width(T)
        @test IB.trmm_left_tile(T, IB.NoTrans()) === IB.RegisterTile{W,2,4,1}()
        @test !IB.trmm_wide_tile(T, IB.NoTrans(), 2W - 1)
        @test IB.trmm_wide_tile(T, IB.NoTrans(), 2W)
        NR = typeof(IB.trmm_left_tile(T, IB.Trans())).parameters[3]
        @test IB.trmm_left_tile(T, IB.ConjTrans()) === IB.RegisterTile{W,1,NR,1}()
        @test !IB.trmm_wide_tile(T, IB.Trans(), 4W - 1)
        @test IB.trmm_wide_tile(T, IB.ConjTrans(), 4W)
        orders = vcat(0:(4W + 1), [100, 129, 200])
        for m in orders, uplo in ('U', 'L'), trans in ('N', 'T', 'C')
            n = m <= 4W + 1 ? rand(rng, (1, 4, NR, NR + 1, 13, 17)) : rand(rng, (8, 21))
            diag = rand(rng, ('U', 'N'))
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, 'L', uplo, diag, m, n)
            if m * n > 2
                B[rand(rng, eachindex(B))] = T(Inf, 0)
                B[rand(rng, eachindex(B))] = -zero(T)
            end
            reference = trmm_reference('L', uplo, trans, diag, α, A, B)
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, α, A, copy(B)), reference)
            ws = fill(0xff, IB.trmm_workspace_size(T, 'L', m, n))
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, α, A, copy(B), ws), reference)
            # Strided operands: A by its address and strides or the reference
            # loops, B as a view of a larger matrix.
            m in (1, W, 2W + 1, 4W + 1, 100) || continue
            for (_, Av) in matrix_variants(A)
                @test bits_equal(IB.trmm!('L', uplo, trans, diag, α, Av, copy(B)), reference)
            end
            for (_, Bv) in matrix_variants(B)
                @test bits_equal(collect(IB.trmm!('L', uplo, trans, diag, α, A, Bv)), reference)
            end
        end
        # From TRMM_LEFT_PACK_ORDER, op(A) = A packs with a workspace; op(A)
        # transposed does not.
        k = IB.TRMM_LEFT_PACK_ORDER
        @test IB.trmm_packs(T, true, IB.NoTrans(), k, 1)
        @test !IB.trmm_packs(T, true, IB.NoTrans(), k - 1, 1000)
        @test !IB.trmm_packs(T, true, IB.ConjTrans(), 4k, 4k)
        @test IB.trmm_workspace_size(T, 'L', k, 1) > 0
        @test IB.trmm_workspace_size(T, 'L', k - 1, 1000) == 0
    end
end

@testitem "trmm!: complex left products pack by the tile of the profile" tags = [:structured, :allocation] setup = [TestUtils, TrmmCases] begin
    using Random, StableRNGs
    include("support/check_trmm_tile_routes.jl")
    rng = StableRNG(4104)
    # On x86-64 a complex left product packs from the orders of
    # TRMM_LEFT_TILE_PACK when the packed tile is the first of `:avx512`:
    # with op(A) = A from `stored` with at least a quarter as many columns
    # as rows; with op(A) transposed or conjugated from `transposed` with at
    # least as many columns as rows and from `thin` with a quarter. Both
    # architectures are taken by argument.
    for T in (ComplexF32, ComplexF64)
        p = IB.gemm_profile(T, :avx512)
        q = p.packed
        th = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T)
        @test IB.first_avx512_tile(q, T)
        tt, tn, ts = th.transposed, th.thin, th.stored
        @test 64 < tt <= tn <= ts < IB.TRMM_LEFT_PACK_ORDER
        packs_stored(m, n) = m >= ts && 4n >= m
        packs_transposed(m, n) = m >= tt && (m >= tn ? 4n >= m : n >= m)
        packs_flag(fa, m, n) = fa isa IB.NoTrans ? packs_stored(m, n) : packs_transposed(m, n)
        others = Any[IB.gemm_profile(T, file).packed for file in (:default, :avx2, :neon)]
        for tile in IB.gemm_tiles(T, :avx512)[2:end]
            push!(others, IB.profile_algorithms(T, tile)[2])
        end
        rp = IB.gemm_profile(real(T), :avx512).packed
        for arch in (:x86_64, :aarch64), fa in (IB.NoTrans(), IB.Trans(), IB.ConjTrans()),
            m in (tt - 1, tt, tt + 1, tn - 1, tn, tn + 1, ts - 1, ts, ts + 1,
                  2 * IB.TRMM_LEFT_PACK_ORDER),
            n in (cld(m, 4) - 1, cld(m, 4), m - 1, m)

            shape = arch === :x86_64 && (packs_stored(m, n) || packs_transposed(m, n))
            want = arch === :x86_64 && packs_flag(fa, m, n)
            @test IB.trmm_tile_packs(q, T, true, fa, m, n, arch) == want
            @test !IB.trmm_tile_packs(q, T, false, fa, m, n, arch)
            @test IB.trmm_packs(q, T, true, fa, m, n, 0, 0, true, arch) ==
                  (want || IB.trmm_packs(T, true, fa, m, n))
            @test IB.trmm_packs(q, T, false, fa, m, n, 0, 0, true, arch) ==
                  IB.trmm_packs(T, false, fa, m, n)
            @test IB.trmm_packs_some(q, T, true, m, n, arch) ==
                  (shape || IB.trmm_packs_some(T, true, m, n))
            @test IB.trmm_packs_some(q, T, false, m, n, arch) ==
                  IB.trmm_packs_some(T, false, m, n)
            for other in others
                @test !IB.trmm_tile_packs(other, T, true, fa, m, n, arch)
                @test IB.trmm_packs_some(other, T, true, m, n, arch) ==
                      IB.trmm_packs_some(T, true, m, n)
            end
            @test !IB.trmm_tile_packs(rp, real(T), true, fa, m, n, arch)
        end
        # The public query is that of the host.
        for (m, n) in ((tt, tt), (tn, cld(tn, 4) - 1), (tt - 1, tt), (ts, ts))
            for alg in (p.bysize, IB.Fast(p), IB.default_triangular(T), IB.Fast())
                @test IB.trmm_workspace_size(T, 'L', m, n, alg) ==
                      IB.trmm_workspace_bytes(T, 'L', m, n, alg, Sys.ARCH)
            end
            @test IB.trmm_workspace_bytes(T, 'L', m, n, IB.Fast(), :x86_64) == 0
            @test IB.trmm_workspace_bytes(T, 'L', m, n, p.bysize, :aarch64) == 0
            @test IB.trmm_workspace_bytes(T, 'L', m, n, IB.Fast(p), :aarch64) == 0
        end
        # The routes and their bits, which are those of the reference order,
        # at the orders of the transposed rule; the sweep item below takes
        # those of the stored rule.
        shapes = [(tt - 1, tt, "NTC"), (tt, tt - 1, "NTC"), (tt, tt, "NTC"),
                  (tt + 1, tt + 3, "NTC"), (tn, cld(tn, 4) - 1, "NTC"),
                  (tn, cld(tn, 4), "NTC"), (tn + 23, cld(tn, 2), "NTC")]
        check_trmm_tile_routes(rng, T, shapes)
        # A product of fewer rows packs where one of more rows and as many
        # columns does not; the bound over the smaller shapes holds it.
        m, n = IB.TRMM_LEFT_PACK_ORDER - 1, cld(tn, 4)
        @test IB.trmm_workspace_bytes(T, 'L', m, n, p.bysize, :x86_64) == 0
        smaller = IB.trmm_workspace_size(T, 'L', tn, n, p.bysize)
        @test (smaller > 0) == (Sys.ARCH === :x86_64)
        @test IB.trmm_shapes_bound(T, 'L', m, n, p.bysize) >= smaller
        @test IB.trmm_shapes_bound(T, 'L', m, n, p.bysize) ==
              (smaller > 0 ? IB.trmm_workspace_size(T, 'L', m, n, q) : 0)
        @test IB.trmm_shapes_bound(T, 'L', m, n, IB.default_triangular(T)) == 0
        # The bound of the callers without dimensions holds the packed
        # blocks of every size.
        m = 2 * IB.TRMM_LEFT_PACK_ORDER
        @test IB.trmm_left_bound(T, p.bysize) >=
              IB.trmm_workspace_bytes(T, 'L', m, m, p.bysize, :x86_64)
        # The public call; the sweep item below checks the entry for each
        # flag and architecture.
        M = Matrix{T}
        for alg in (p.bysize, IB.Fast(p))
            @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, Vector{UInt8},
                                      typeof(alg)))
        end
    end
end

@testitem "trmm!: complex left products of the orders of the stored rule pack by the tile of the profile" tags = [:sweep, :structured, :allocation] setup = [TestUtils, TrmmCases] begin
    using Random, StableRNGs
    include("support/check_trmm_tile_routes.jl")
    rng = StableRNG(4106)
    # The shapes around the order from which a product with op(A) = A packs,
    # and the entry for each flag of op(A) on both architectures.
    for T in (ComplexF32, ComplexF64)
        p = IB.gemm_profile(T, :avx512)
        ts = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T).stored
        shapes = [(ts - 1, cld(ts, 4), "NT"), (ts, cld(ts, 4) - 1, "N"),
                  (ts, cld(ts, 4), "NC"), (ts + 1, cld(ts, 3), "N")]
        check_trmm_tile_routes(rng, T, shapes)
        M = Matrix{T}
        for alg in (p.bysize, IB.Fast(p)), fa in (IB.NoTrans(), IB.Trans(), IB.ConjTrans()),
            arch in (:x86_64, :aarch64)

            @test isempty(allocations(IB.trmm_checked!, Bool, Bool, typeof(fa), Bool, T, M, M,
                                      Vector{UInt8}, typeof(alg), Val{arch}))
        end
    end
end

@testsetup module TrmmFlagCallers
using InnerBLAS, LinearAlgebra, Random, Test
const IB = InnerBLAS
export flagged_query_cases, trtri_query, check_trtri_workspace, check_split_workspace
# The query of a left product with a flag of op(A) under the `:avx512`
# profile of `T`, against the rules written out: 0 where no product with the
# flag packs, and the query without the flag otherwise, on the right and for
# the algorithms that do not select a route by the flag.
function flagged_query_cases(::Type{T}) where {T}
    p = IB.gemm_profile(T, :avx512)
    th = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T)
    tt, tn, ts, top = th.transposed, th.thin, th.stored, IB.TRMM_LEFT_PACK_ORDER
    stored(m, n) = m >= ts && 4n >= m
    transposed(m, n) = m >= tt && (m >= tn ? 4n >= m : n >= m)
    for arch in (:x86_64, :aarch64),
        (m, n) in ((0, 0), (64, 64), (tt, tt), (tn, cld(tn, 4)), (ts - 1, ts), (ts, cld(ts, 4)),
                   (ts, cld(ts, 4) - 1), (top, 8), (top, top)),
        fa in (IB.NoTrans(), IB.Trans(), IB.ConjTrans())

        tile = arch === :x86_64 && (fa isa IB.NoTrans ? stored(m, n) : transposed(m, n))
        for alg in (p.bysize, IB.default_triangular(T))
            bound = IB.trmm_workspace_bytes(T, 'L', m, n, alg, arch)
            packs = (fa isa IB.NoTrans && m >= top) || (alg === p.bysize && tile)
            @test packs <= (bound > 0)
            @test IB.trmm_workspace_bytes(T, 'L', m, n, alg, arch, fa) == (packs ? bound : 0)
            @test IB.trmm_workspace_bytes(T, 'R', n, m, alg, arch, fa) ==
                  IB.trmm_workspace_bytes(T, 'R', n, m, alg, arch)
            arch === Sys.ARCH && @test IB.trmm_takes_workspace(T, m, n, alg, fa) == packs
        end
        for alg in (p.packed, IB.Fast(p), IB.Fast(), IB.Reference())
            @test IB.trmm_workspace_bytes(T, 'L', m, n, alg, arch, fa) ==
                  IB.trmm_workspace_bytes(T, 'L', m, n, alg, arch)
            @test IB.trmm_takes_workspace(T, m, n, alg, fa)
        end
    end
    return nothing
end
# The query of `trtri!` of order `n` with `alg`, whose blocked algorithm is
# `blk`: it holds the solves and the products with op(A) = A that pack, and
# no bytes of a product that packs with a transposed op(A) alone.
function trtri_query(::Type{T}, n, alg, blk::IB.Blocked) where {T}
    bytes = IB.trtri_workspace_size(T, n, alg)
    @test bytes == IB.trtri_workspace_size(T, n, blk)
    expected = 0
    for j0 in 1:blk.nb:n
        j1 = min(j0 + blk.nb - 1, n)
        b = j1 - j0 + 1
        for rows in (j0 - 1, n - j1)
            rows > 0 || continue
            expected = max(expected, IB.trsm_workspace_size(T, 'R', rows, b, blk.solve))
            IB.trmm_packs(IB.trmm_gemm(blk.panel, T).packed, T, true, IB.NoTrans(), rows, b) &&
                (expected = max(expected, IB.trmm_workspace_size(T, 'L', rows, b, blk.panel)))
        end
    end
    @test bytes == expected
    @test IB.potri_workspace_size(T, n, alg) >= bytes
    return bytes
end
# `trtri!` with that query: the call takes the workspace of the query with
# the bits of a larger one, and raises with one byte less. Returns the bytes
# of the query.
function check_trtri_workspace(rng, ::Type{T}, n, alg, blk::IB.Blocked) where {T}
    bytes = trtri_query(T, n, alg, blk)
    for uplo in ('U', 'L')
        A = triu(randn(rng, T, n, n)) + n * I
        uplo == 'L' && (A = copy(transpose(A)))
        large, _ = IB.trtri!(uplo, 'N', copy(A), zeros(UInt8, 4 * bytes + 2^22), alg)
        X, info = IB.trtri!(uplo, 'N', copy(A), zeros(UInt8, bytes), alg)
        @test info == 0
        @test isequal(X, large)
        @test opnorm(X * A - I, 1) <= 64 * n * eps(real(T)) * cond(A, 1)
        if bytes > 0
            Ac = copy(A)
            @test_throws ArgumentError IB.trtri!(uplo, 'N', Ac, zeros(UInt8, bytes - 1), alg)
            @test isequal(Ac, A)
        end
    end
    return bytes
end
# `hecong!` with `trans = 'C'` on the split route of `Fast` with the
# `:avx512` profile of `T`, for `A` of order `m` and `C` of order `n`: the
# call takes the workspace of the query with the bits of a larger one, and
# raises with one byte less. Returns the bytes of the query.
function check_split_workspace(rng, ::Type{T}, m, n) where {T}
    alg = IB.Fast(IB.gemm_profile(T, :avx512))
    @test IB.congruence_fast_route(T, true, m, n, true) === :split
    bytes = IB.hecong_workspace_size(T, 'C', m, n, alg)
    A = randn(rng, T, m, m)
    A = A + A'
    U, C = randn(rng, T, m, n), randn(rng, T, n, n)
    C = C + C'
    α, β = real(T)(0.7), real(T)(-1.3)
    for uploC in ('U', 'L'), uploA in ('U', 'L')
        large = IB.hecong!(uploC, 'C', uploA, α, A, U, β, copy(C), zeros(UInt8, 2 * bytes + 2^22),
                           alg)
        R = IB.hecong!(uploC, 'C', uploA, α, A, U, β, copy(C), zeros(UInt8, bytes), alg)
        @test isequal(R, large)
        tri = uploC == 'U' ? triu : tril
        @test opnorm(tri(R - (α * U' * A * U + β * C)), 1) <=
              64 * (m + n) * eps(real(T)) * (opnorm(U, 1)^2 * opnorm(A, 1) + opnorm(C, 1))
        Cc = copy(C)
        @test_throws ArgumentError IB.hecong!(uploC, 'C', uploA, α, A, U, β, Cc,
                                              zeros(UInt8, bytes - 1), alg)
        @test isequal(Cc, C)
    end
    return bytes
end
end

@testitem "trmm!: the callers of one flag of op(A) size their left products by it" tags = [:structured] setup = [TrmmFlagCallers] begin
    const IB = InnerBLAS
    for T in (ComplexF32, ComplexF64)
        flagged_query_cases(T)
        p = IB.gemm_profile(T, :avx512)
        th = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T)
        # `trtri!` under `Fast` with the profile, at the default blocks: a
        # block column beside `th.transposed` rows would pack with op(A)
        # transposed for ComplexF32, and no product with op(A) = A packs.
        fast = IB.Fast(p)
        blk = IB.fast_inversion(fast, IB.default_trtri(T), T)
        @test blk.panel === p.bysize
        n = 256
        @test !IB.fast_unblocked_inverse(blk, T, n)
        bytes = trtri_query(T, n, fast, blk)
        tall = IB.trmm_workspace_bytes(T, 'L', n - blk.nb, blk.nb, p.bysize, :x86_64)
        @test (tall > 0) == (n - blk.nb >= th.transposed && 4 * blk.nb >= n - blk.nb)
        tall > 0 && @test bytes < tall
        # The split congruence multiplies from the left with op(A) = A. At
        # an order from which only a transposed product packs, its query
        # under the profile is that of `Fast()`.
        m = 520
        @test th.thin <= m < th.stored
        @test IB.congruence_fast_route(T, true, m, m ÷ 2, true) === :split
        @test IB.trmm_workspace_bytes(T, 'L', m, m ÷ 2, p.bysize, :x86_64) > 0
        @test IB.trmm_workspace_bytes(T, 'L', m, m ÷ 2, p.bysize, :x86_64, IB.NoTrans()) == 0
        @test IB.hecong_workspace_size(T, 'C', m, m ÷ 2, fast) ==
              IB.hecong_workspace_size(T, 'C', m, m ÷ 2, IB.Fast())
    end
end

@testitem "trmm!: the callers of one flag of op(A) at the orders at which their products pack" tags = [:sweep, :structured] setup = [TrmmFlagCallers] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4108)
    for T in (ComplexF32, ComplexF64)
        p = IB.gemm_profile(T, :avx512)
        ts = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T).stored
        d = IB.default_trtri(T)
        # The calls of the sizes of the item above, at which no product
        # with op(A) = A packs.
        fast = IB.Fast(p)
        check_trtri_workspace(rng, T, 256, fast, IB.fast_inversion(fast, d, T))
        check_split_workspace(rng, T, 520, 260)
        # Blocks of a quarter of the order of the stored rule: the block
        # column beside `ts` rows packs on x86-64, and the query grows by it.
        nb = cld(ts, 4)
        blk = IB.Blocked(nb, d.update, d.solve, p.bysize; crossover=d.crossover)
        plain = IB.Blocked(nb, d.update, d.solve, d.panel; crossover=d.crossover)
        n = ts + nb
        bytes = check_trtri_workspace(rng, T, n, blk, blk)
        packed = IB.trmm_workspace_size(T, 'L', ts, nb, p.bysize)
        @test (packed > 0) == (Sys.ARCH === :x86_64)
        @test bytes >= packed
        @test bytes >= IB.trtri_workspace_size(T, n, plain)
        # Smaller blocks pack no product with op(A) = A.
        small = IB.Blocked(nb ÷ 2, d.update, d.solve, p.bysize; crossover=d.crossover)
        check_trtri_workspace(rng, T, n, small, small)
        # The split congruence from the order of the stored rule.
        check_split_workspace(rng, T, ts + 40, (ts + 40) ÷ 2)
    end
end
