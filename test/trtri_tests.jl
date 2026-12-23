# Tests of `trtri!`: the stated order against an out-of-place oracle, the
# bits of the vectorized and the blocked algorithms against the reference
# and the composition of the reference kernels, with and without a workspace
# and for every layout; the status of a zero diagonal element; the residual
# bound and LAPACK; the quick paths, errors, allocation, concurrent calls
# and the depths.

@testsetup module TrtriCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export triangular_matrix, trtri_composed!, trtri_inner, trtri_ws
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))

# The blocked form as the composition of the reference kernels on views.
function trtri_composed!(A::AbstractMatrix{T}, uplo, diag, nb) where {T}
    n = size(A, 1)
    lower = uplo == 'L'
    blocks = cld(n, nb)
    for s in 1:blocks
        b = lower ? blocks - s + 1 : s
        block = ((b - 1) * nb + 1):min(b * nb, n)
        rest = lower ? ((last(block) + 1):n) : (1:(first(block) - 1))
        D = view(A, block, block)
        if !isempty(rest)
            W = view(A, rest, block)
            IB.trmm!('L', uplo, 'N', diag, 1, view(A, rest, rest), W, IB.Reference())
            IB.trsm!('R', uplo, 'N', diag, -1, D, W, IB.Reference())
        end
        IB.trtri!(uplo, diag, D, IB.Reference())
    end
    return A
end

# The inner algorithms of the blocked form: the reference, the defaults and
# the unpacked and packed algorithms of the default solve.
function trtri_inner(::Type{T}) where {T}
    d = IB.default_algorithm(IB.trtri!, zeros(T, 0, 0))
    return ((d.update, IB.Reference(), IB.Reference()), (d.update, d.solve, d.panel),
            (d.update, d.solve.left.unpacked, IB.Reference()),
            (d.update, d.solve.right.packed, d.panel),
            (d.update, IB.Sided(d.solve.left.packed, d.solve.right.packed), IB.Vectorized{4,2}()))
end
trtri_ws(::Type{T}, n, alg) where {T} = fill(0xff, IB.trtri_workspace_size(T, n, alg))

end

@testitem "trtri!: the stated order and the bits of the blocked form" tags = [:structured] setup = [
    TestUtils, TrtriCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2501)
    # The stated order of the unblocked inverse, out of place: column j of the
    # inverse from the columns computed before it, each element a product of
    # the inverse with the column of A accumulated from zero from the diagonal
    # outward and scaled by the negated reciprocal.
    function trtri_oracle(A::AbstractMatrix{T}, uplo, diag) where {T}
        n = size(A, 1)
        lower = uplo == 'L'
        unit = diag == 'U'
        X = copy(A)
        for j in (lower ? (n:-1:1) : (1:n))
            x = unit ? one(T) : written_divide(one(T), A[j, j])
            unit || (X[j, j] = x)
            for i in (lower ? (n:-1:(j + 1)) : (1:(j - 1)))
                acc = zero(T)
                for p in (lower ? (i:-1:(j + 1)) : (i:(j - 1)))
                    xp = p == i && unit ? one(real(T)) : X[i, p]
                    acc = fma_dot_written(acc, xp, A[p, j])
                end
                X[i, j] = unit ? -acc : scale_written(-x, acc)
            end
        end
        return X
    end

    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'), diag in ('N', 'U'),
        n in [0:24; 31:33; 47:49; 63:65; random_sizes(rng, 2, 25, 90)]

        A = triangular_matrix(rng, T, uplo, diag, n)
        expected = trtri_oracle(A, uplo, diag)
        for alg in (IB.Reference(), IB.Vectorized{4,2}(), IB.Vectorized{8,1}(),
                    IB.Blocked(max(n, 1), IB.Reference(), IB.Reference(), IB.Vectorized{4,2}()))
            r, info = IB.trtri!(uplo, diag, copy(A), alg)
            @test info == 0 && bits_equal(r, expected)
        end
        for nb in unique((1, 2, 3, 5, 8, 16))
            composed = trtri_composed!(copy(A), uplo, diag, nb)
            for inner in trtri_inner(T)
                alg = IB.Blocked(nb, inner...)
                r, info = IB.trtri!(uplo, diag, copy(A), trtri_ws(T, n, alg), alg)
                @test info == 0 && bits_equal(r, composed)
                if !IB.trtri_needs_workspace(alg)
                    @test bits_equal(first(IB.trtri!(uplo, diag, copy(A), alg)), composed)
                end
            end
        end
        # The default algorithm, with and without its workspace, and every
        # layout.
        default = IB.default_algorithm(IB.trtri!, A)
        composed = trtri_composed!(copy(A), uplo, diag, default.nb)
        @test bits_equal(first(IB.trtri!(uplo, diag, copy(A), default)), composed)
        ws = trtri_ws(T, n, default)
        for (_, Av) in matrix_variants(A)
            @test bits_equal(collect(first(IB.trtri!(uplo, diag, Av, ws, default))), composed)
        end
        for (_, Av) in matrix_variants(A)
            @test bits_equal(collect(first(IB.trtri!(uplo, diag, Av, default))), composed)
        end
    end
end

@testitem "trtri!: infinite elements with a complex unit diagonal" tags = [:structured] setup = [
    TestUtils, TrtriCases,
] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2507)
    # The real unit diagonal of the reference contributes one product per
    # component: an infinite element yields no NaN in the other component.
    # Every strictly triangular position takes the infinity, at orders that
    # cross the vectors and the groups of columns.
    for T in (ComplexF32, ComplexF64), uplo in ('U', 'L'), n in 2:13,
        inf in (complex(Inf, 0), complex(0, -Inf))

        A0 = triangular_matrix(rng, T, uplo, 'U', n)
        for j in 1:n, i in (uplo == 'U' ? (1:(j - 1)) : ((j + 1):n))
            A = copy(A0)
            A[i, j] = inf
            expected = first(IB.trtri!(uplo, 'U', copy(A), IB.Reference()))
            for alg in (IB.Vectorized{2,1}(), IB.Vectorized{4,2}(), IB.Vectorized{8,1}())
                @test bits_equal(first(IB.trtri!(uplo, 'U', copy(A), alg)), expected;
                                 nan_bits=false)
            end
            default = IB.default_algorithm(IB.trtri!, A)
            for nb in unique((2, 5, default.nb))
                composed = trtri_composed!(copy(A), uplo, 'U', nb)
                alg = IB.Blocked(nb, default.update, default.solve, default.panel)
                r = first(IB.trtri!(uplo, 'U', copy(A), trtri_ws(T, n, alg), alg))
                @test bits_equal(r, composed; nan_bits=false)
            end
        end
    end
end

@testitem "trtri!: a zero diagonal element" tags = [:structured] setup = [TestUtils, TrtriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2502)
    for T in (Float64, ComplexF32), uplo in ('U', 'L'), n in (1, 7, 70)
        A = triangular_matrix(rng, T, uplo, 'N', n)
        for j in unique((1, (n + 1) ÷ 2, n)), z in (zero(T), -zero(T))
            B = copy(A)
            B[j, j] = z
            k = j > 1 ? j - 1 : 0
            k > 0 && (B[k, k] = zero(T))
            first_zero = k > 0 ? k : j
            for alg in (IB.Reference(), IB.default_algorithm(IB.trtri!, B))
                C = copy(B)
                @test IB.trtri!(uplo, 'N', C, alg) === (C, first_zero)
                @test bits_equal(C, B)
            end
            # A unit diagonal is not read.
            r, info = IB.trtri!(uplo, 'U', copy(B))
            @test info == 0
        end
        # A NaN on the diagonal is not a zero.
        B = copy(A)
        B[1, 1] = T(NaN)
        @test IB.trtri!(uplo, 'N', B)[2] == 0
    end
end

@testitem "trtri!: accuracy" tags = [:structured] setup = [TestUtils, TrtriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2503)
    # The dense triangle of A in the reference type, with the unit diagonal.
    function dense_triangle(A, uplo, diag)
        M = uplo == 'U' ? Matrix(UpperTriangular(to_reference(A))) :
            Matrix(LowerTriangular(to_reference(A)))
        diag == 'U' && for i in axes(M, 1)
            M[i, i] = 1
        end
        return M
    end

    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), uplo in ('U', 'L'),
        diag in ('N', 'U'), n in [1:8; random_sizes(rng, 3, 20, 200)]

        A = triangular_matrix(rng, T, uplo, diag, n)
        M = dense_triangle(A, uplo, diag)
        default = IB.default_algorithm(IB.trtri!, A)
        # Float16 takes the reference inner kernels.
        algs = default isa IB.Blocked ?
               (IB.Reference(), default,
                IB.Blocked(5, default.update, default.solve, default.panel)) :
               (IB.Reference(), IB.Blocked(5, IB.Reference(), IB.Reference(), IB.Reference()))
        for alg in algs
            r, info = IB.trtri!(uplo, diag, copy(A), trtri_ws(T, n, alg), alg)
            @test info == 0
            # The left residual X A - I against the bound of the theory,
            # with the error of the scaling or the division, which reaches
            # the residual multiplied by a diagonal element of A.
            X = dense_triangle(r, uplo, diag)
            res = X * M - I
            S = abs.(X) * abs.(M)
            D = IB.rounding_depth(IB.trtri!, alg, T, n)
            d = maximum(i -> abs(M[i, i]), 1:n)
            μ = IB.underflow_weight(IB.trtri!, alg, T, n) + (T <: Complex ? 2 * sqrt(2) * d : d)
            bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
            @test record!(worst, (T, alg), residual_ratio(res, bound)) <= 1
            # LAPACK, in Float32 for Float16 data, to a tolerance of the order
            # and the precision, since the fixture is well conditioned.
            Az = replace(A, T(NaN) => zero(T))
            lapack = LinearAlgebra.LAPACK.trtri!(uplo, diag, lapack_copy(Az))
            stored = [(uplo == 'U') == (i <= j) && (diag == 'N' || i != j) for i in 1:n, j in 1:n]
            any(stored) || continue
            tolerance = 16 * n * eps(real(T)) * maximum(abs, r[stored])
            @test maximum(abs.(r[stored] .- lapack[stored])) <= tolerance
        end
    end
    report(worst, "trtri!")
end

@testitem "trtri!: quick paths, workspace and errors" tags = [:structured] setup = [TestUtils, TrtriCases] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2504)
    for T in (Float64, ComplexF32), uplo in ('U', 'L')
        E = zeros(T, 0, 0)
        @test IB.trtri!(uplo, 'N', E) === (E, 0)
        one_by_one = fill(T(4), 1, 1)
        @test IB.trtri!(uplo, 'N', one_by_one) === (one_by_one, 0) && one_by_one[1] == 0.25
        n = 150
        A = triangular_matrix(rng, T, uplo, 'N', n)
        default = IB.default_algorithm(IB.trtri!, A)
        @test default isa IB.Blocked && default.nb == IB.DEFAULT_FACTORIZATION_NB
        @test default.update === IB.default_algorithm(IB.gemm!, A, A, A)
        @test default.solve === IB.default_algorithm(IB.trsm!, A, A)
        @test default.panel === IB.default_algorithm(IB.trmm!, A, A)
        # The workspace: the largest query of the solves and of the products
        # over the block columns; a short one is rejected before any write.
        @test IB.trtri_workspace_size(T, n, default) ==
              max(maximum(IB.trsm_workspace_size(T, 'R', r, b, default.solve)
                          for (r, b) in ((86, 64), (64, 64), (128, 22))),
                  maximum(IB.trmm_workspace_size(T, 'L', r, b, default.panel)
                          for (r, b) in ((86, 64), (64, 64), (22, 64), (128, 22))))
        # A complex left product of these orders does not pack.
        panel_bytes = IB.trmm_workspace_size(T, 'L', 86, 64, default.panel)
        @test IB.trtri_workspace_size(T, n, default) >= panel_bytes
        @test (panel_bytes > 0) == (T <: Real)
        @test IB.trtri_workspace_size(T, n, IB.Reference()) == 0
        @test IB.trtri_workspace_size(T, n, IB.Vectorized{4,2}()) == 0
        @test IB.trtri_workspace_size(T, 0) == 0
        @test_throws ArgumentError IB.trtri_workspace_size(T, -1)
        packed = IB.Blocked(16, default.update, default.solve.left.packed, default.panel)
        pbytes = IB.trtri_workspace_size(T, n, packed)
        @test pbytes > 0
        B = copy(A)
        @test_throws ArgumentError IB.trtri!(uplo, 'N', B, zeros(UInt8, pbytes - 1), packed)
        @test_throws ArgumentError IB.trtri!(uplo, 'N', B, packed)
        # The algorithm of the product of potri! does not need a workspace
        # here.
        @test IB.trtri!(uplo, 'N', copy(A), IB.Blocked(16, default.update.packed, default.solve,
                                                       default.panel))[2] == 0
        # Errors before any write.
        @test_throws DimensionMismatch IB.trtri!(uplo, 'N', zeros(T, 3, 4))
        @test_throws ArgumentError IB.trtri!('X', 'N', B)
        @test_throws ArgumentError IB.trtri!(uplo, 'X', B)
        for alg in (default.update, IB.Widened{Float64}(IB.Reference()),
                    IB.Blocked(8, default.update, IB.Widened{Float64}(IB.Reference()),
                               IB.Reference()),
                    IB.Blocked(8, default.update, default.solve, default.update.packed),
                    IB.Blocked(8, default.update, IB.Vectorized{4,2}(), default.panel))
            @test_throws ArgumentError IB.trtri!(uplo, 'N', B, alg)
        end
        @test bits_equal(B, A)
        for E in (Int, BigFloat)
            W = Matrix{E}(E <: Integer ? [i == j ? 2 : 0 for i in 1:4, j in 1:4] : I(4))
            before = copy(W)
            @test_throws ArgumentError IB.trtri!(uplo, 'N', W)
            @test W == before
        end
        # The blocks of the tuned profile give the bits of the default, and
        # so do panels of a BySize or Tuned(), which trmm! takes.
        nb = IB.DEFAULT_FACTORIZATION_NB
        for panel in (default.panel, IB.Tuned(), IB.default_gemm(T),
                      IB.gemm_profile(T, :avx512).bysize)
            tuned = IB.Blocked(nb, IB.Tuned(), IB.Tuned(), panel)
            ws = zeros(UInt8, IB.trtri_workspace_size(T, n, tuned))
            @test bits_equal(first(IB.trtri!(uplo, 'N', copy(A), ws, tuned)),
                             first(IB.trtri!(uplo, 'N', copy(A), trtri_ws(T, n, default), default)))
            # A workspace that holds the packed blocks of trmm! packs the
            # products.
            p = panel isa IB.Tuned ? IB.tuned_profile(T).bysize : panel
            big = zeros(UInt8, max(length(ws), IB.trmm_workspace_size(T, 'L', n, nb, p)))
            @test bits_equal(first(IB.trtri!(uplo, 'N', copy(A), big, tuned)),
                             first(IB.trtri!(uplo, 'N', copy(A), trtri_ws(T, n, default), default)))
            @test bits_equal(first(IB.trtri!(uplo, 'N', copy(A), IB.Blocked(nb, default.update,
                                                                             default.solve,
                                                                             panel))),
                             first(IB.trtri!(uplo, 'N', copy(A), trtri_ws(T, n, default), default)))
            panel isa IB.Tuned || @test IB.rounding_depth(IB.trtri!, tuned, T, n) ==
                                        IB.rounding_depth(IB.trtri!, default, T, n)
        end
    end
end

@testitem "trtri!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, TrtriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2505)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        default = IB.default_algorithm(IB.trtri!, zeros(T, 0, 0))
        @test isempty(allocations(IB.trtri!, Char, Char, M,
                                  typeof(IB.default_algorithm(IB.trtri!, T))))
        @test isempty(allocations(IB.trtri!, Char, Char, M, Ws))
        @test isempty(allocations(IB.trtri!, Char, Char, M, IB.Reference))
        @test isempty(allocations(IB.trtri!, Char, Char, M, typeof(default.panel)))
        @test isempty(allocations(IB.trtri!, Char, Char, M, Ws, typeof(default)))
        @test isempty(allocations(IB.trtri!, Char, Char, typeof(view(zeros(T, 4, 4), 1:2:3, :)),
                                  Ws))
        n = 100
        A = triangular_matrix(rng, T, 'U', 'N', n)
        ws = zeros(UInt8, IB.trtri_workspace_size(T, n))
        call(out) = first(IB.trtri!('U', 'N', copyto!(out.A, A), out.ws))
        @test concurrent_results_match(call, () -> (; A=copy(A), ws=copy(ws)), (A,))
        # The depth: max(Dy, 2) for a real and Dy + 6 for a complex type,
        # with Dy that of trmv! of order n - 1; for the blocks, the sum of
        # the depths of trmm! and trsm! of a block column.
        for k in (0, 1, 2, 5, 6, 10, 11, 64, 65, 200)
            Dy = IB.rounding_depth(IB.trmv!, IB.Reference(), T, max(k - 1, 0))
            unblocked = k == 0 ? 0 : T <: Complex ? Dy + 6 : max(Dy, 2)
            @test IB.rounding_depth(IB.trtri!, IB.Reference(), T, k) == unblocked
            Dv = IB.rounding_depth(IB.trmv!, default.panel, T, max(k - 1, 0))
            @test IB.rounding_depth(IB.trtri!, default.panel, T, k) ==
                  (k == 0 ? 0 : T <: Complex ? Dv + 6 : max(Dv, 2))
            # A block column with m rows beside a block of b columns has
            # (m + 1) + (b + 1) for a real and (2m + 2) + (2b + 4) for a
            # complex type, largest with m + b = k. The complex trmm! bound
            # counts both the product and the FMA in the final scaling.
            blocked = IB.Blocked(5, default.update, default.solve, IB.Reference())
            @test IB.rounding_depth(IB.trtri!, blocked, T, k) ==
                  (k <= 5 ? unblocked : T <: Complex ? 2k + 6 : k + 2)
            # The weight of the product, multiplied by √2 for a complex type,
            # whose bound of the scaling contains the computed product.
            wy = k <= 1 ? 0 : IB.underflow_weight(IB.trmv!, IB.Reference(), T, k - 1)
            @test IB.underflow_weight(IB.trtri!, IB.Reference(), T, k) >=
                  (T <: Complex ? sqrt(2) * wy : wy)
            T <: Real && @test IB.underflow_weight(IB.trtri!, IB.Reference(), T, k) == wy
        end
        @test_throws ArgumentError IB.rounding_depth(IB.trtri!, IB.Reference(), T, -1)
    end
    @test IB.default_algorithm(IB.trtri!, zeros(Float16, 2, 2)) === IB.Reference()
    @test IB.default_algorithm(IB.trtri!, zeros(BigFloat, 2, 2)) === IB.Reference()
end
