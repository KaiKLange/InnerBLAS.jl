# Tests of `getrs!`: the bits of the interchanges and the two solves for
# every flag and every algorithm of `trsm!`, with and without a workspace and
# for every layout; the residual bound of the theory against the factors and
# against the factored matrix, and LAPACK; the quick paths, errors,
# allocation, concurrent calls and the depth.

@testsetup module GetrsCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export triangular_normal, lu_fixture, getrs_composed!, getrs_algorithms, getrs_ws
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))

# A normal matrix plus a multiple of the identity, which keeps the factors
# well conditioned, and its LU factorization.
function lu_fixture(rng, ::Type{T}, n) where {T}
    A = [triangular_normal(rng, T) for _ in 1:n, _ in 1:n] ./ max(n, 1) + 2I
    F, ipiv, info = IB.getrf!(copy(A), zeros(Int, n))
    info == 0 || error("the fixture is singular")
    return A, F, ipiv
end

# The interchanges and the two solves with the reference trsm!.
function getrs_composed!(trans, F::AbstractMatrix{T}, ipiv, B) where {T}
    n = size(F, 1)
    swap(j) = (B[j, :], B[ipiv[j], :]) = (B[ipiv[j], :], B[j, :])
    if trans == 'N'
        foreach(swap, 1:n)
        IB.trsm!('L', 'L', 'N', 'U', 1, F, B, IB.Reference())
        IB.trsm!('L', 'U', 'N', 'N', 1, F, B, IB.Reference())
    else
        IB.trsm!('L', 'U', trans, 'N', 1, F, B, IB.Reference())
        IB.trsm!('L', 'L', trans, 'U', 1, F, B, IB.Reference())
        foreach(swap, n:-1:1)
    end
    return B
end
function getrs_algorithms(::Type{T}) where {T}
    d = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    return (IB.Reference(), d, d.left.unpacked, d.left.packed, IB.Packed{4,2,3,1}(12, 9, 10))
end
getrs_ws(::Type{T}, n, m, alg) where {T} = fill(0xff, IB.getrs_workspace_size(T, n, m, alg))
end

@testitem "getrs!: the bits of the composition" tags = [:structured] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2801)
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        n in [0:13; random_sizes(rng, 2, 20, 90)], m in (0, 1, 3, 17)

        _, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        for trans in (T <: Complex ? ('N', 'T', 'C') : ('N', 'T', 'C'))
            expected = getrs_composed!(trans, F, ipiv, copy(B))
            for alg in getrs_algorithms(T)
                @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B), getrs_ws(T, n, m, alg), alg),
                                 expected)
                IB.needs_workspace(alg) ||
                    @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B), alg), expected)
            end
            @test bits_equal(IB.getrs!(lowercase(trans), F, ipiv, copy(B)), expected)
            for (_, Fv) in matrix_variants(F), (_, Bv) in matrix_variants(B)
                @test bits_equal(collect(IB.getrs!(trans, Fv, ipiv, Bv)), expected)
            end
        end
        # 'C' is 'T' for a real type.
        T <: Real && @test bits_equal(IB.getrs!('C', F, ipiv, copy(B)),
                                      IB.getrs!('T', F, ipiv, copy(B)))
    end
end

# The drivers of the profile are not in the package image, so the item runs
# with the sweeps.
@testitem "getrs!: the bits of the composition with the row form of the :avx512 profile" tags = [:structured, :sweep] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2802)
    # Solves of an order and a count that run on the rows of `B`
    # (`TRSM_LEFT_ROWS`), with the tile of the `:avx512` profile on x86-64.
    for T in (Float32, Float64), trans in ('N', 'T')
        n, m = 128, 64
        _, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        expected = getrs_composed!(trans, F, ipiv, copy(B))
        p = IB.gemm_profile(T, :avx512)
        for alg in (p.trsm, IB.Fast(p))
            @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B), getrs_ws(T, n, m, alg), alg),
                             expected)
        end
    end
end

@testitem "getrs!: interchanges by rows, by groups of columns and by columns" tags = [:structured] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2803)
    # The interchanges row by row over all columns, as LAPACK's laswp states
    # them.
    function swap_rows!(B, ipiv, order)
        for j in order
            p = ipiv[j]
            p == j && continue
            for c in axes(B, 2)
                B[j, c], B[p, c] = B[p, c], B[j, c]
            end
        end
        return B
    end
    # B of at most SWAP_GROUP_BYTES takes the rows at once, B with columns of
    # at least a quarter of it the columns one by one, and the others groups
    # of columns, the last one partial.
    for (T, n, m) in ((Float64, 8, 3), (Float64, 40, 51), (Float32, 33, 200), (ComplexF64, 61, 47),
                      (Float64, 512, 3), (ComplexF32, 600, 2), (Float64, 300, 7))
        for _ in 1:2
            ipiv = rand(rng, 1:n, n)
            B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
            Bn = copy(B)
            Bn[1, 1] = T(NaN)
            for order in (1:n, n:-1:1, 3:2:n)
                expected = swap_rows!(copy(Bn), ipiv, order)
                @test bits_equal(IB.swap_pivot_rows!(copy(Bn), ipiv, order), expected)
                Bv = view(fill(T(7), n + 3, 2m), 2:(n + 1), 1:2:(2m))
                Bv .= Bn
                @test bits_equal(collect(IB.swap_pivot_rows!(Bv, ipiv, order)), expected)
            end
            # The solves with these interchanges and the reference solves.
            _, F, _ = lu_fixture(rng, T, n)
            for trans in ('N', 'T')
                expected = getrs_composed!(trans, F, ipiv, copy(B))
                @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B)), expected)
            end
        end
    end
end

@testitem "getrs!: accuracy" tags = [:structured] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2802)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16),
        n in [1:6; random_sizes(rng, 3, 20, 150)], m in (1, 7), trans in ('N', 'T', 'C')

        A, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        X = IB.getrs!(trans, F, ipiv, copy(B))
        # The permutation as a matrix, P A = L U.
        perm = collect(1:n)
        for j in 1:n
            perm[j], perm[ipiv[j]] = perm[ipiv[j]], perm[j]
        end
        P = Matrix{real(reference_type(T))}(I(n))[perm, :]
        Fr = to_reference(F)
        L = Matrix(UnitLowerTriangular(Fr))
        U = Matrix(UpperTriangular(Fr))
        op(M) = trans == 'N' ? M : trans == 'T' ? transpose(M) : adjoint(M)
        # The residual against the factors, with the result of the first
        # solve, as the theory states it: P B = L U X for 'N', and
        # B = op(U) op(L) (P X) for the transposed systems.
        Br, Xr = to_reference(B), to_reference(X)
        if trans == 'N'
            Y = IB.trsm!('L', 'L', 'N', 'U', 1, F, B[perm, :])
            rhs, M1, M2, Z = P * Br, L, U, Xr
        else
            Y = IB.trsm!('L', 'U', trans, 'N', 1, F, copy(B))
            rhs, M1, M2, Z = Br, op(U), op(L), P * Xr
        end
        Yr = to_reference(Y)
        S = abs.(rhs) .+ abs.(M1) * abs.(Yr) .+ abs.(M1) * abs.(M2) * abs.(Z)
        D = IB.rounding_depth(IB.getrs!, IB.Reference(), T, n)
        w = IB.underflow_weight(IB.getrs!, IB.Reference(), T, n) +
            maximum(i -> abs(U[i, i]), 1:n)
        μ = w .* (1 .+ vec(sum(abs.(M1); dims=2)))
        K = complex_factor(T, 1, 0)
        η = smallest_subnormal(T)
        bound = product_bound(S, D, K, 0, T) .+ (1 + gamma_bound(D, T)) / 2 .* μ .* η
        @test record!(worst, (T, :factors), residual_ratio(rhs - M1 * M2 * Z, bound)) <= 1
        # Against the matrix, with the residual of the factorization, which
        # for a complex type contains |P A|.
        fa = IB.default_algorithm(IB.getrf!, A, ipiv)
        Df = IB.rounding_depth(IB.getrf!, fa, T, n, n)
        Ar = to_reference(A)
        Sm = trans == 'N' ? S .+ (T <: Complex ? abs.(P * Ar) * abs.(Xr) : 0) :
             S .+ (T <: Complex ? abs.(op(P * Ar)) * abs.(Z) : 0)
        μf = IB.underflow_weight(IB.getrf!, fa, T, n, n) .* sum(abs.(Xr); dims=1)
        bound = product_bound(Sm, D + Df, K, 0, T) .+
                (1 + gamma_bound(D + Df, T)) / 2 .* (μ .+ μf) .* η
        res = trans == 'N' ? P * (Br - Ar * Xr) : Br - op(Ar) * Xr
        @test record!(worst, (T, :matrix), residual_ratio(res, bound)) <= 1
        # LAPACK, in Float32 for Float16 data, to a tolerance of the order
        # and the precision, since the fixture is well conditioned.
        lapack = LinearAlgebra.LAPACK.getrs!(trans, lapack_copy(F), ipiv, lapack_copy(B))
        @test maximum(abs.(X .- lapack)) <= 32 * n * eps(real(T)) * maximum(abs, X)
    end
    report(worst, "getrs!")
end

@testitem "getrs!: quick paths, workspace and errors" tags = [:structured] setup = [TestUtils, GetrsCases] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2803)
    for T in (Float64, ComplexF32)
        n, m = 130, 40
        A, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        E = zeros(T, n, 0)
        @test IB.getrs!('N', F, ipiv, E) === E
        @test IB.getrs!('N', zeros(T, 0, 0), Int[], zeros(T, 0, 3)) == zeros(T, 0, 3)
        d = IB.default_algorithm(IB.getrs!, F, ipiv, B)
        @test d === IB.default_algorithm(IB.trsm!, F, B)
        @test IB.getrs_workspace_size(T, n, m) == IB.trsm_workspace_size(T, 'L', n, m)
        @test IB.getrs_workspace_size(T, n, m, IB.Reference()) == 0
        @test_throws ArgumentError IB.getrs_workspace_size(T, 2, -1)
        packed = d.left.packed
        bytes = IB.getrs_workspace_size(T, n, m, packed)
        C = copy(B)
        @test_throws ArgumentError IB.getrs!('N', F, ipiv, C, zeros(UInt8, bytes - 1), packed)
        @test_throws ArgumentError IB.getrs!('N', F, ipiv, C, packed)
        # One check of the workspace covers both solves: a workspace of the
        # query suffices, and a short or strided one raises the error.
        for alg in (d, IB.Fast(), packed), trans in ('N', 'T')
            bytes = IB.getrs_workspace_size(T, n, m, alg)
            @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B), fill(0xff, bytes), alg),
                             IB.getrs!(trans, F, ipiv, copy(B), IB.Reference()))
            bytes > 0 && @test_throws ArgumentError IB.getrs!(trans, F, ipiv, C,
                                                              zeros(UInt8, bytes - 1), alg)
            strided = view(zeros(UInt8, 2 * bytes + 2), 1:2:(2 * bytes + 1))
            @test_throws ArgumentError IB.getrs!(trans, F, ipiv, C, strided, alg)
        end
        # The solves run the left side: a packed right side needs no
        # workspace, and its query is zero.
        sided = IB.Sided(IB.Reference(), packed)
        @test IB.getrs_workspace_size(T, n, m, sided) == 0
        @test bits_equal(IB.getrs!('N', F, ipiv, copy(B), sided),
                         IB.getrs!('N', F, ipiv, copy(B), IB.Reference()))
        @test_throws DimensionMismatch IB.getrs!('N', zeros(T, 3, 4), zeros(Int, 3), zeros(T, 3, 2))
        @test_throws DimensionMismatch IB.getrs!('N', F, ipiv, zeros(T, n + 1, 2))
        @test_throws DimensionMismatch IB.getrs!('N', F, ipiv[1:(end - 1)], C)
        @test_throws ArgumentError IB.getrs!('X', F, ipiv, C)
        @test_throws ArgumentError IB.getrs!('N', F, Int32.(ipiv), C)
        @test_throws ArgumentError IB.getrs!('N', F, ipiv, Matrix{ComplexF64}(C))
        for bad in (0, n + 1)
            p = copy(ipiv)
            p[n ÷ 2] = bad
            @test_throws ArgumentError IB.getrs!('N', F, p, C)
        end
        for alg in (IB.Vectorized{4,2}(), IB.Widened{Float64}(IB.Reference()), IB.Blocked(8, d, d))
            @test_throws ArgumentError IB.getrs!('T', F, ipiv, C, alg)
        end
        @test bits_equal(C, B)
        for E in (Int, BigFloat)
            W, V = Matrix{E}(I(4)), ones(E, 4, 2)
            before = copy(V)
            @test_throws ArgumentError IB.getrs!('N', W, collect(1:4), V)
            @test V == before
        end
        ws = zeros(UInt8, IB.getrs_workspace_size(T, n, m, IB.Tuned()))
        @test bits_equal(IB.getrs!('C', F, ipiv, copy(B), ws, IB.Tuned()),
                         IB.getrs!('C', F, ipiv, copy(B)))
    end
end

@testitem "getrs!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2804)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, V, Ws = Matrix{T}, Vector{Int}, Vector{UInt8}
        d = IB.default_algorithm(IB.getrs!, zeros(T, 0, 0), Int[], zeros(T, 0, 0))
        @test isempty(allocations(IB.getrs!, Char, M, V, M,
                                  typeof(IB.default_algorithm(IB.getrs!, T))))
        @test isempty(allocations(IB.getrs!, Char, M, V, M, Ws))
        @test isempty(allocations(IB.getrs!, Char, M, V, M, IB.Reference))
        @test isempty(allocations(IB.getrs!, Char, M, V, M, Ws, typeof(d)))
        @test isempty(allocations(IB.getrs!, Char, M, V, typeof(view(zeros(T, 4, 4), 1:2:3, :)),
                                  Ws))
        n = 100
        _, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:5]
        ws = zeros(UInt8, IB.getrs_workspace_size(T, n, 5))
        call(out) = IB.getrs!('N', F, ipiv, copyto!(out.B, B), out.ws)
        @test concurrent_results_match(call, () -> (; B=copy(B), ws=copy(ws)), (F, B))
        for k in (0, 1, 5, 64, 200)
            trsm = IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
            @test IB.rounding_depth(IB.getrs!, d, T, k) == 2trsm
            @test IB.underflow_weight(IB.getrs!, d, T, k) ==
                  IB.underflow_weight(IB.trsm!, IB.Reference(), T, 1, k)
        end
        @test_throws ArgumentError IB.rounding_depth(IB.getrs!, d, T, -1)
    end
    @test IB.default_algorithm(IB.getrs!, zeros(Float16, 2, 2), Int[1, 2], zeros(Float16, 2, 1)) ===
          IB.Reference()
end
