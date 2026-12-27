# Tests of `potrs!`: the bits of the composition of the two solves for every
# algorithm of `trsm!`, with and without a workspace and for every layout;
# the residual bound of the theory against the factors and against the
# factored matrix, and LAPACK; the quick paths, errors, allocation,
# concurrent calls and the depth.

@testsetup module PotrsCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export spd_matrix, triangular_normal, potrs_composed!, potrs_algorithms, potrs_ws
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))

# The two solves with the reference trsm!.
function potrs_composed!(F::AbstractMatrix{T}, uplo, B) where {T}
    t = T <: Complex ? 'C' : 'T'
    first, second = uplo == 'U' ? (t, 'N') : ('N', t)
    IB.trsm!('L', uplo, first, 'N', 1, F, B, IB.Reference())
    IB.trsm!('L', uplo, second, 'N', 1, F, B, IB.Reference())
    return B
end
function potrs_algorithms(::Type{T}) where {T}
    d = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    return (IB.Reference(), d, d.left.unpacked, d.left.packed,
            IB.Sided(d.left.packed, d.right.unpacked), IB.Packed{4,2,3,1}(12, 9, 10))
end
potrs_ws(::Type{T}, n, m, alg) where {T} = fill(0xff, IB.potrs_workspace_size(T, n, m, alg))
end

@testitem "potrs!: the bits of the composition" tags = [:structured] setup = [TestUtils, PotrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2701)
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        n in [0:13; random_sizes(rng, 2, 20, 90)], m in (0, 1, 3, 17)

        F = spd_matrix(rng, T, uplo, n)
        IB.potrf!(uplo, F, IB.Reference())
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        expected = potrs_composed!(F, uplo, copy(B))
        for alg in potrs_algorithms(T)
            @test bits_equal(IB.potrs!(uplo, F, copy(B), potrs_ws(T, n, m, alg), alg), expected)
            IB.needs_workspace(alg) || @test bits_equal(IB.potrs!(uplo, F, copy(B), alg), expected)
        end
        @test bits_equal(IB.potrs!(uplo, F, copy(B)), expected)
        for (_, Fv) in matrix_variants(F), (_, Bv) in matrix_variants(B)
            @test bits_equal(collect(IB.potrs!(uplo, Fv, Bv)), expected)
        end
    end
end

# The drivers of the profile are not in the package image, so the item runs
# with the sweeps.
@testitem "potrs!: the bits of the composition with the row form of the :avx512 profile" tags = [:structured, :sweep] setup = [TestUtils, PotrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2702)
    # Solves of an order and a count that run on the rows of `B`
    # (`TRSM_LEFT_ROWS`), with the tile of the `:avx512` profile on x86-64.
    for T in (Float32, Float64), uplo in ('U', 'L')
        n, m = 128, 64
        F = spd_matrix(rng, T, uplo, n)
        IB.potrf!(uplo, F, IB.Reference())
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        expected = potrs_composed!(F, uplo, copy(B))
        p = IB.gemm_profile(T, :avx512)
        for alg in (p.trsm, IB.Fast(p))
            @test bits_equal(IB.potrs!(uplo, F, copy(B), potrs_ws(T, n, m, alg), alg), expected)
        end
    end
end

@testitem "potrs!: accuracy" tags = [:structured] setup = [TestUtils, PotrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2702)
    worst = WorstRatios()
    triangle(A, uplo) = uplo == 'U' ? Matrix(UpperTriangular(to_reference(A))) :
                        Matrix(LowerTriangular(to_reference(A)))
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), uplo in ('U', 'L'),
        n in [1:6; random_sizes(rng, 3, 20, 150)], m in (1, 7)

        A = spd_matrix(rng, T, uplo, n)
        F = copy(A)
        IB.potrf!(uplo, F)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        X = IB.potrs!(uplo, F, copy(B))
        # The residual against the factors, with the result of the first
        # solve, which the composition gives bit for bit; the allowance of the
        # second solve for underflow reaches the residual through the first
        # factor.
        U = triangle(F, uplo)
        M1, M2 = uplo == 'U' ? (U', U) : (U, U')
        t = T <: Complex ? 'C' : 'T'
        Y = IB.trsm!('L', uplo, uplo == 'U' ? t : 'N', 'N', 1, F, copy(B))
        Br, Yr, Xr = to_reference(B), to_reference(Y), to_reference(X)
        S = abs.(Br) .+ abs.(M1) * abs.(Yr) .+ abs.(M1) * abs.(M2) * abs.(Xr)
        D = IB.rounding_depth(IB.potrs!, IB.default_algorithm(IB.potrs!, F, B), T, n)
        # The allowance of each solve for underflow, with the division term of
        # trsm!; that of the second reaches the residual through the first
        # factor, per row.
        w = IB.underflow_weight(IB.potrs!, IB.Reference(), T, n) +
            maximum(i -> abs(U[i, i]), 1:n)
        μ = w .* (1 .+ vec(sum(abs.(M1); dims=2)))
        K = complex_factor(T, 1, 0)
        η = smallest_subnormal(T)
        γ = gamma_bound(D, T)
        bound = product_bound(S, D, K, 0, T) .+ (1 + γ) / 2 .* μ .* η
        @test record!(worst, (T, :factors), residual_ratio(Br - M1 * M2 * Xr, bound)) <= 1
        # Against the factored matrix, with the residual of the factor, whose
        # allowance reaches the residual through the columns of X.
        Mh = Matrix(Hermitian(replace(to_reference(A), NaN => 0), Symbol(uplo)))
        for i in 1:n
            Mh[i, i] = real(Mh[i, i])
        end
        fa = IB.default_algorithm(IB.potrf!, A)
        Df = IB.rounding_depth(IB.potrf!, fa, T, n)
        μf = IB.underflow_weight(IB.potrf!, fa, T, n) .* sum(abs.(Xr); dims=1)
        γf = gamma_bound(D + Df, T)
        bound = product_bound(S, D + Df, K, 0, T) .+ (1 + γf) / 2 .* (μ .+ μf) .* η
        @test record!(worst, (T, :matrix), residual_ratio(Br - Mh * Xr, bound)) <= 1
        # LAPACK, in Float32 for Float16 data, to a tolerance of the order
        # and the precision, since the fixture is well conditioned.
        Fz = replace(F, T(NaN) => zero(T))
        lapack = LinearAlgebra.LAPACK.potrs!(uplo, lapack_copy(Fz), lapack_copy(B))
        @test maximum(abs.(X .- lapack)) <= 32 * n * eps(real(T)) * maximum(abs, X)
    end
    report(worst, "potrs!")
end

@testitem "potrs!: quick paths, workspace and errors" tags = [:structured] setup = [TestUtils, PotrsCases] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2703)
    for T in (Float64, ComplexF32), uplo in ('U', 'L')
        n, m = 130, 40
        F = spd_matrix(rng, T, uplo, n)
        IB.potrf!(uplo, F)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        E = zeros(T, n, 0)
        @test IB.potrs!(uplo, F, E) === E
        @test IB.potrs!(uplo, zeros(T, 0, 0), zeros(T, 0, 3)) == zeros(T, 0, 3)
        d = IB.default_algorithm(IB.potrs!, F, B)
        @test d === IB.default_algorithm(IB.trsm!, F, B)
        @test IB.potrs_workspace_size(T, n, m) == IB.trsm_workspace_size(T, 'L', n, m)
        @test IB.potrs_workspace_size(T, n, m, IB.Reference()) == 0
        @test_throws ArgumentError IB.potrs_workspace_size(T, -1, 2)
        packed = d.left.packed
        bytes = IB.potrs_workspace_size(T, n, m, packed)
        C = copy(B)
        @test_throws ArgumentError IB.potrs!(uplo, F, C, zeros(UInt8, bytes - 1), packed)
        @test_throws ArgumentError IB.potrs!(uplo, F, C, packed)
        # One check of the workspace covers both solves: a workspace of the
        # query suffices, and a short or strided one raises the error.
        for alg in (d, IB.Fast(), packed)
            bytes = IB.potrs_workspace_size(T, n, m, alg)
            @test bits_equal(IB.potrs!(uplo, F, copy(B), fill(0xff, bytes), alg),
                             IB.potrs!(uplo, F, copy(B), IB.Reference()))
            bytes > 0 &&
                @test_throws ArgumentError IB.potrs!(uplo, F, C, zeros(UInt8, bytes - 1), alg)
            strided = view(zeros(UInt8, 2 * bytes + 2), 1:2:(2 * bytes + 1))
            @test_throws ArgumentError IB.potrs!(uplo, F, C, strided, alg)
        end
        # The solves run the left side: a packed right side needs no
        # workspace, and its query is zero.
        sided = IB.Sided(IB.Reference(), packed)
        @test IB.potrs_workspace_size(T, n, m, sided) == 0
        @test bits_equal(IB.potrs!(uplo, F, copy(B), sided),
                         IB.potrs!(uplo, F, copy(B), IB.Reference()))
        @test_throws DimensionMismatch IB.potrs!(uplo, zeros(T, 3, 4), zeros(T, 3, 2))
        @test_throws DimensionMismatch IB.potrs!(uplo, F, zeros(T, n + 1, 2))
        @test_throws ArgumentError IB.potrs!('X', F, C)
        @test_throws ArgumentError IB.potrs!(uplo, F, Matrix{ComplexF64}(C))
        for alg in (IB.Vectorized{4,2}(), IB.Widened{Float64}(IB.Reference()),
                    IB.Sided(IB.Widened{Float64}(IB.Reference()), IB.Reference()),
                    IB.Blocked(8, d, d))
            @test_throws ArgumentError IB.potrs!(uplo, F, C, alg)
        end
        @test bits_equal(C, B)
        for E in (Int, BigFloat)
            W, V = Matrix{E}(I(4)), ones(E, 4, 2)
            before = copy(V)
            @test_throws ArgumentError IB.potrs!(uplo, W, V)
            @test V == before
        end
        # The tuned algorithm of trsm! gives the bits of every algorithm.
        ws = zeros(UInt8, IB.potrs_workspace_size(T, n, m, IB.Tuned()))
        @test bits_equal(IB.potrs!(uplo, F, copy(B), ws, IB.Tuned()), IB.potrs!(uplo, F, copy(B)))
    end
end

@testitem "potrs!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, PotrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2704)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        d = IB.default_algorithm(IB.potrs!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test isempty(allocations(IB.potrs!, Char, M, M,
                                  typeof(IB.default_algorithm(IB.potrs!, T))))
        @test isempty(allocations(IB.potrs!, Char, M, M, Ws))
        @test isempty(allocations(IB.potrs!, Char, M, M, IB.Reference))
        @test isempty(allocations(IB.potrs!, Char, M, M, Ws, typeof(d)))
        @test isempty(allocations(IB.potrs!, Char, M, typeof(view(zeros(T, 4, 4), 1:2:3, :)), Ws))
        n = 100
        F = spd_matrix(rng, T, 'U', n)
        IB.potrf!('U', F)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:5]
        ws = zeros(UInt8, IB.potrs_workspace_size(T, n, 5))
        call(out) = IB.potrs!('U', F, copyto!(out.B, B), out.ws)
        @test concurrent_results_match(call, () -> (; B=copy(B), ws=copy(ws)), (F, B))
        for k in (0, 1, 5, 64, 200)
            trsm = IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
            @test IB.rounding_depth(IB.potrs!, d, T, k) == 2trsm
            @test IB.underflow_weight(IB.potrs!, d, T, k) ==
                  IB.underflow_weight(IB.trsm!, IB.Reference(), T, 1, k)
        end
        @test_throws ArgumentError IB.rounding_depth(IB.potrs!, d, T, -1)
    end
    @test IB.default_algorithm(IB.potrs!, zeros(Float16, 2, 2), zeros(Float16, 2, 1)) ===
          IB.Reference()
end
