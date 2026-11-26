# Tests of `potrf!`: the stated order against an
# elementwise oracle with groups of `nb`, the bits of the blocked reference
# for every `nb` and every accepted inner algorithm, with and without a
# workspace and for every layout; the status of a pivot that is not
# positive and the state of the earlier columns; the residual bound, LAPACK
# and `cholesky`; the quick paths, errors, allocation, concurrent calls and
# the depths.

@testsetup module PotrfCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export spd_matrix, op_symmetric, cholesky_oracle!, potrf_inner, potrf_ws
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))

# The elementwise oracle of the stated order with blocks of `nb` columns:
# each element from the final values of the earlier columns, the groups of
# the blocks before its own subtracted as one term each, in the order of the
# blocks, and the terms of its own block one at a time. Returns the status;
# the triangle holds the factor, or the columns before the failing one.
function cholesky_oracle!(A::AbstractMatrix{T}, uplo, nb) where {T}
    n = size(A, 1)
    R = real(T)
    lower = uplo == 'L'
    # The product term at column p of the element in row r and column c of
    # the stored triangle, in the operand order of herk!: `L[r, p]
    # conj(L[c, p])` for the lower triangle and `conj(U[p, r]) U[p, c]` for
    # the upper one.
    term(s, r, c, p) = lower ? IB.fma_dot(s, A[r, p], conj(A[c, p])) :
                       IB.fma_dot(s, conj(A[p, r]), A[p, c])
    for j in 1:n
        first = nb * ((j - 1) ÷ nb) + 1
        d = real(A[j, j])
        for g0 in 1:nb:(first - 1)
            s = zero(T)
            for p in g0:min(g0 + nb - 1, first - 1)
                s = term(s, j, j, p)
            end
            d = fma(-one(R), real(s), d)
        end
        s = zero(T)
        for p in first:(j - 1)
            s = term(s, j, j, p)
        end
        d = fma(-one(R), real(s), d)
        d > 0 || return j
        A[j, j] = T(sqrt(d))
        for i in (j + 1):n
            # The element (i, j) of the lower triangle, (j, i) of the upper.
            t = lower ? A[i, j] : A[j, i]
            for g0 in 1:nb:(first - 1)
                s = zero(T)
                for p in g0:min(g0 + nb - 1, first - 1)
                    s = lower ? term(s, i, j, p) : term(s, j, i, p)
                end
                t = IB.fma_axpy(-one(R), s, t)
            end
            for p in first:(j - 1)
                t = lower ? IB.fma_dot(t, -A[i, p], conj(A[j, p])) :
                    IB.fma_dot(t, -conj(A[p, j]), A[p, i])
            end
            x = IB.divide(t, conj(A[j, j]))
            lower ? (A[i, j] = x) : (A[j, i] = x)
        end
    end
    return 0
end

# The inner algorithms: the reference, the default of herk! and trsm!, and
# the unpacked and packed algorithms of the defaults.
function potrf_inner(::Type{T}) where {T}
    IB.is_blas_type(T) || return ((IB.Reference(), IB.Reference()),)
    update = IB.default_algorithm(IB.herk!, zeros(T, 0, 0), zeros(T, 0, 0))
    solve = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    return ((IB.Reference(), IB.Reference()), (update, solve),
            (update.unpacked, solve.left.unpacked), (update.packed, solve.right.packed),
            (update.packed, IB.Sided(solve.left.packed, solve.right.packed)))
end
potrf_ws(::Type{T}, n, alg) where {T} = zeros(UInt8, IB.potrf_workspace_size(T, n, alg))
end

@testitem "potrf!: the stated order and the bits of the blocked reference" tags = [:structured] setup = [
    TestUtils, PotrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2401)
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), uplo in ('L', 'U'),
        n in [0:13; random_sizes(rng, 2, 20, 90)]
        A = spd_matrix(rng, T, uplo, n)
        for nb in unique((1, 2, 3, 5, 8, max(n, 1)))
            expected = copy(A)
            @test cholesky_oracle!(expected, uplo, nb) == 0
            # The scalar blocked form, and the reference for one block.
            B = copy(A)
            @test IB.potrf_reference!(IB.uplo_flag(uplo), B, n, nb) == 0
            @test bits_equal(B, expected)
            if nb >= n
                r, info = IB.potrf!(uplo, copy(A), IB.Reference())
                @test info == 0 && bits_equal(r, expected)
            end
            for (update, solve) in potrf_inner(T)
                alg = IB.Blocked(nb, update, solve)
                ws = potrf_ws(T, n, alg)
                r, info = IB.potrf!(uplo, copy(A), ws, alg)
                @test info == 0 && bits_equal(r, expected)
                if !IB.needs_workspace(alg)
                    r, info = IB.potrf!(uplo, copy(A), alg)
                    @test info == 0 && bits_equal(r, expected)
                end
            end
        end
        # The default algorithm, the reference for Float16, and every layout.
        expected = copy(A)
        cholesky_oracle!(expected, uplo, IB.is_blas_type(T) ? IB.DEFAULT_FACTORIZATION_NB : max(n, 1))
        @test bits_equal(first(IB.potrf!(uplo, copy(A))), expected)
        ws = potrf_ws(T, n, IB.default_algorithm(IB.potrf!, A))
        for (_, Av) in matrix_variants(A)
            @test bits_equal(collect(first(IB.potrf!(uplo, Av, ws))), expected)
        end
        for (_, Av) in matrix_variants(A)
            @test bits_equal(collect(first(IB.potrf!(uplo, Av))), expected)
        end
    end
end

@testitem "potrf!: pivots that are not positive" tags = [:structured] setup = [TestUtils, PotrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2402)
    for T in (Float64, ComplexF32), uplo in ('L', 'U'), n in (1, 7, 20), j in unique((1, (n + 1) ÷ 2, n))
        A = spd_matrix(rng, T, uplo, n)
        factor = copy(A)
        cholesky_oracle!(factor, uplo, n)
        for bad in (zero(real(T)), -one(real(T)), real(T)(NaN), -zero(real(T)))
            # A diagonal element that makes the pivot of column j zero,
            # negative or NaN; the pivot of column 1 is the element itself.
            j > 1 && iszero(bad) && continue
            B = copy(A)
            B[j, j] = bad + (T <: Complex ? im * imag(B[j, j]) : 0)
            expected = copy(B)
            @test cholesky_oracle!(expected, uplo, n) == j
            r, info = IB.potrf!(uplo, copy(B), IB.Reference())
            @test info == j
            # The columns before j hold the factor, the elements from
            # column j on the values of the stated order, and the other
            # triangle is untouched.
            @test bits_equal(r, expected)
            for p in 1:(j - 1)
                @test uplo == 'L' ? bits_equal(r[p:n, p], factor[p:n, p]) :
                      bits_equal(r[p, p:n], factor[p, p:n])
            end
            for nb in (1, 3, 8)
                # The scalar loops of the blocked form, whose panel is not
                # the vectorized one of `Blocked(nb, Reference(), Reference())`.
                scalar = copy(B)
                @test IB.potrf_reference!(IB.uplo_flag(uplo), scalar, n, nb) == j
                # The blocks before the one of column j hold the factor of
                # the same blocks.
                blocked = copy(A)
                cholesky_oracle!(blocked, uplo, nb)
                for p in 1:(nb * ((j - 1) ÷ nb))
                    @test uplo == 'L' ? bits_equal(scalar[p:n, p], blocked[p:n, p]) :
                          bits_equal(scalar[p, p:n], blocked[p, p:n])
                end
                for (update, solve) in potrf_inner(T)
                    alg = IB.Blocked(nb, update, solve)
                    r, info = IB.potrf!(uplo, copy(B), potrf_ws(T, n, alg), alg)
                    @test info == j && bits_equal(r, scalar)
                end
            end
        end
    end
    # A matrix that is not positive definite fails at the column LAPACK
    # reports, for these well-separated cases.
    for T in (Float64, ComplexF64)
        M = T[4 2 1; 2 1 0; 1 0 3]
        _, info = IB.potrf!('L', copy(M))
        @test info == 2 && LinearAlgebra.LAPACK.potrf!('L', copy(M))[2] == 2
    end
end

@testitem "potrf!: accuracy" tags = [:structured] setup = [TestUtils, PotrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2403)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), uplo in ('L', 'U'),
        n in [1:6; random_sizes(rng, 3, 20, 200)]
        A = spd_matrix(rng, T, uplo, n)
        R = reference_type(T)
        M = op_symmetric(R, A, uplo, true)
        default = IB.default_algorithm(IB.potrf!, A)
        # Float16 takes the reference inner kernels.
        algs = default isa IB.Blocked ?
               (IB.Reference(), default, IB.Blocked(5, default.update.unpacked, IB.Reference())) :
               (IB.Reference(), IB.Blocked(5, IB.Reference(), IB.Reference()))
        for alg in algs
            r, info = IB.potrf!(uplo, copy(A), potrf_ws(T, n, alg), alg)
            @test info == 0
            # The residual of the stored triangle against the exact
            # products of the factor, with the bound of the depth.
            L = uplo == 'L' ? Matrix(LowerTriangular(to_reference(r))) :
                Matrix(UpperTriangular(to_reference(r)))'
            P = L * L'
            S = abs.(L) * abs.(L)' .+ abs.(M)
            D = IB.rounding_depth(IB.potrf!, alg, T, n)
            μ = IB.underflow_weight(IB.potrf!, alg, T, n)
            bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
            stored = [uplo == 'L' ? i >= j : i <= j for i in 1:n, j in 1:n]
            ratios = abs.(P[stored] .- M[stored]) ./ bound[stored]
            @test record!(worst, (T, alg), Float64(maximum(ratios))) <= 1
            # LAPACK on the stored triangle with zeros elsewhere, in Float32
            # for Float16 data, and the factor of the dense Hermitian matrix:
            # the factors agree to a tolerance of the order and the
            # precision, since the fixture is well conditioned.
            Az = replace(A, T(NaN) => zero(T))
            for i in 1:n
                Az[i, i] = real(Az[i, i])
            end
            lapack, info = LinearAlgebra.LAPACK.potrf!(uplo, lapack_copy(Az))
            @test info == 0
            tolerance = 16 * n * eps(real(T)) * maximum(abs, r[stored])
            @test maximum(abs.(r[stored] .- lapack[stored])) <= tolerance
            C = cholesky(Hermitian(Az, Symbol(uplo)))
            F = uplo == 'L' ? Matrix(C.L) : Matrix(C.U)
            @test maximum(abs.(r[stored] .- F[stored])) <= tolerance
        end
    end
    report(worst, "potrf!")
end

@testitem "potrf!: quick paths, workspace, errors and the tuned profile" tags = [:structured] setup = [
    TestUtils, PotrfCases,
] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2404)
    for T in (Float64, ComplexF32), uplo in ('L', 'U')
        # An empty matrix returns itself with status 0; order 1 takes the
        # square root of the real part.
        E = zeros(T, 0, 0)
        @test IB.potrf!(uplo, E) === (E, 0)
        one_by_one = fill(T(4 + (T <: Complex ? 3im : 0)), 1, 1)
        @test IB.potrf!(uplo, one_by_one) === (one_by_one, 0) && one_by_one[1] == 2
        n = 70
        A = spd_matrix(rng, T, uplo, n)
        default = IB.default_algorithm(IB.potrf!, A)
        @test default isa IB.Blocked && default.nb == IB.DEFAULT_FACTORIZATION_NB
        @test default.update === IB.default_algorithm(IB.herk!, A, A)
        @test default.solve === IB.default_algorithm(IB.trsm!, A, A)
        # The workspace: the query, the maximum of the composed queries
        # over the block columns; a short one is rejected before any write.
        bytes = IB.potrf_workspace_size(T, n)
        expected = maximum(max(IB.trsm_workspace_size(T, 'R', n - 64, 64, default.solve),
                               IB.trsm_workspace_size(T, 'L', 64, n - 64, default.solve),
                               IB.syrk_workspace_size(T, n - 64, 64, default.update))
                           for _ in 1:1)
        @test bytes == expected
        @test IB.potrf_workspace_size(T, n, IB.Reference()) == 0
        @test IB.potrf_workspace_size(T, 0) == 0
        @test_throws ArgumentError IB.potrf_workspace_size(T, -1)
        packed = IB.Blocked(16, default.update.packed, default.solve)
        pbytes = IB.potrf_workspace_size(T, n, packed)
        @test pbytes > 0
        B = copy(A)
        @test_throws ArgumentError IB.potrf!(uplo, B, zeros(UInt8, pbytes - 1), packed)
        @test_throws ArgumentError IB.potrf!(uplo, B, packed)
        @test bits_equal(B, A)
        # Errors before any write.
        @test_throws DimensionMismatch IB.potrf!(uplo, zeros(T, 3, 4))
        @test_throws ArgumentError IB.potrf!('X', B)
        @test_throws ArgumentError IB.potrf!(uplo, B, IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.potrf!(uplo, B, default.update)
        @test_throws ArgumentError IB.potrf!(uplo, B, IB.Widened{Float64}(IB.Reference()))
        # The inner algorithms compute in the element type: a widened update
        # or solve, also inside a Sided solve, is rejected before any write.
        for alg in (IB.Blocked(8, IB.Widened{Float64}(IB.Reference()), IB.Reference()), IB.Blocked(8, IB.Reference(), IB.Widened{Float64}(IB.Reference())),
                    IB.Blocked(8, IB.Reference(), IB.Sided(IB.Widened{Float64}(IB.Reference()), IB.Reference())))
            @test_throws ArgumentError IB.potrf!(uplo, B, alg)
        end
        @test_throws ArgumentError IB.potrf!(uplo, B, IB.Blocked(default.update.packed.kc + 1,
                                                                   default.update, default.solve))
        @test_throws ArgumentError IB.potrf!(uplo, B, IB.Blocked(8, IB.Vectorized{4,2}(),
                                                                   default.solve))
        @test_throws ArgumentError IB.potrf!(uplo, B, IB.Blocked(8, default.update,
                                                                   IB.Vectorized{4,2}()))
        @test_throws ArgumentError IB.Blocked(0, default.update, default.solve)
        @test bits_equal(B, A)
        for E in (Int, BigFloat)
            W = E <: Integer ? Matrix{E}([i == j ? 4 : 1 for i in 1:n, j in 1:n]) :
                Matrix{E}(real.(replace(A, T(NaN) => zero(T))))
            before = copy(W)
            @test_throws ArgumentError IB.potrf!(uplo, W)
            @test W == before
        end
        # The blocks of the tuned profile: its algorithms, resolved at the
        # entry, give the bits of the default blocks.
        tuned = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, IB.Tuned(), IB.Tuned())
        ws = zeros(UInt8, IB.potrf_workspace_size(T, n, IB.resolve_tuned(tuned, T)))
        @test bits_equal(first(IB.potrf!(uplo, copy(A), ws, tuned)), first(IB.potrf!(uplo, copy(A))))
    end
end

@testitem "potrf!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, PotrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2405)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        default = IB.default_algorithm(IB.potrf!, zeros(T, 0, 0))
        @test isempty(allocations(IB.potrf!, Char, M,
                                  typeof(IB.default_algorithm(IB.potrf!, T))))
        @test isempty(allocations(IB.potrf!, Char, M, Ws))
        @test isempty(allocations(IB.potrf!, Char, M, IB.Reference))
        @test isempty(allocations(IB.potrf!, Char, M, Ws, typeof(default)))
        # The algorithms of a profile, which give the bits of the default.
        p = IB.gemm_profile(T, :avx512)
        profiled = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)
        @test isempty(allocations(IB.potrf!, Char, M, Ws, typeof(profiled)))
        @test isempty(allocations(IB.potrf!, Char, typeof(view(zeros(T, 4, 4), 1:2:3, :)), Ws))
        n = 100
        A = spd_matrix(rng, T, 'L', n)
        ws = zeros(UInt8, IB.potrf_workspace_size(T, n))
        # Each task factors its own copy with its own workspace.
        call(out) = first(IB.potrf!('L', copyto!(out.A, A), out.ws))
        @test concurrent_results_match(call, () -> (; A=copy(A), ws=copy(ws)), (A,))
        # The depth: the reference trsm! of the order plus the square root,
        # and one per group store of the blocked form beyond the first.
        for k in (0, 1, 5, 64, 65, 200)
            trsm = IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
            @test IB.rounding_depth(IB.potrf!, IB.Reference(), T, k) == (k == 0 ? 0 : trsm + 2)
            @test IB.rounding_depth(IB.potrf!, default, T, k) ==
                  (k == 0 ? 0 : trsm + 2 + cld(k, 64) - 1)
            @test IB.rounding_depth(IB.potrf!, IB.Blocked(5, default.update, default.solve), T, k) ==
                  (k == 0 ? 0 : trsm + 2 + cld(k, 5) - 1)
            w = IB.underflow_weight(IB.trsm!, IB.Reference(), T, one(real(T)), k)
            @test IB.underflow_weight(IB.potrf!, IB.Reference(), T, k) == (k == 0 ? 0 : w)
            @test IB.underflow_weight(IB.potrf!, default, T, k) >= (k == 0 ? 0 : w + cld(k, 64) - 1)
        end
        @test_throws ArgumentError IB.rounding_depth(IB.potrf!, IB.Reference(), T, -1)
    end
    @test IB.default_algorithm(IB.potrf!, zeros(Float16, 2, 2)) === IB.Reference()
    @test IB.default_algorithm(IB.potrf!, zeros(BigFloat, 2, 2)) === IB.Reference()
end

@testitem "potrf!: the vectorized panel at the boundaries of its vectors" tags = [:structured] setup = [
    TestUtils, PotrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2402)
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('L', 'U')
        # The blocks of both panels, from LOWER_BLOCK_ORDER columns for the
        # lower one, and the vectors of the lower panel by columns, 4 at once.
        W = IB.block_width(T)
        V = IB.panel_width(T)
        o = IB.LOWER_BLOCK_ORDER
        sizes = [W - 1, W, W + 1, 4W - 1, 4W, 4W + 1, o - 1, o, o + 1, o + W - 1, o + W + 1]
        uplo == 'L' && append!(sizes, [V - 1, V, V + 1, 4V - 1, 4V, 4V + 1])
        # The upper panel: the last rows by blocks of W / 2, W / 4, ... rows
        # and the columns left after the blocks of W columns by blocks of 4
        # and 2 columns.
        uplo == 'U' && append!(sizes, [(W + 2):(2W - 2); 2W + 3; 7W + 5; 7W + 7])
        for n in unique(filter(>(0), sizes))
            A = spd_matrix(rng, T, uplo, n)
            expected = copy(A)
            @test cholesky_oracle!(expected, uplo, IB.DEFAULT_FACTORIZATION_NB) == 0
            @test bits_equal(first(IB.potrf!(uplo, copy(A))), expected)
            # A pivot that fails leaves the later elements as the scalar
            # loops of the blocked form do: at the first, second and last row
            # or column of a block of the panel, at the first of the next, in
            # the middle and in the blocks of the last rows.
            for j in unique(filter(x -> 1 <= x <= n, [1, 2, W, W + 1, cld(n, 2), n - 5, n - 4,
                                                      n - 2, n - 1, n]))
                B = copy(A)
                B[j, j] = -one(T)
                r, info = IB.potrf!(uplo, copy(B))
                s = copy(B)
                sinfo = IB.potrf_reference!(IB.uplo_flag(uplo), s, n,
                                            IB.DEFAULT_FACTORIZATION_NB)
                @test info == sinfo == j && bits_equal(r, s)
            end
        end
    end
end

@testitem "potrf!: explicit panel widths preserve factors and failure state" tags = [:structured, :allocation] setup = [TestUtils, PotrfCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(81)
    for T in (Float32, Float64, ComplexF32, ComplexF64), u in ('L', 'U'), W in (2, 4, 8)
        alg = IB.Blocked(32, IB.default_gemm(T), IB.default_trsm(T), IB.Vectorized{W,1}())
        for n in ((0:3W)..., 31, 32, 33, 65), stride in (1, 2)
            S = spd_matrix(rng, T, u, n)
            storage = zeros(T, max(1, stride*n), n)
            A = view(storage, 1:stride:stride*n, :)
            copyto!(A, S)
            ws = zeros(UInt8, IB.potrf_workspace_size(T, n, alg))
            expected = copy(S)
            info = IB.potrf_reference!(IB.uplo_flag(u), expected, n, 32)
            @test last(IB.potrf!(u, A, ws, alg)) == info
            @test bits_equal(A, expected)
            for j in unique(filter(x -> 1 <= x <= n, [1, W, W+1, 32, n]))
                copyto!(A, S)
                A[j,j] = -one(T)
                expected = copy(A)
                info = IB.potrf_reference!(IB.uplo_flag(u), expected, n, 32)
                @test last(IB.potrf!(u, A, ws, alg)) == info == j
                @test bits_equal(A, expected)
            end
        end
        A = spd_matrix(rng, T, u, 65)
        ws = zeros(UInt8, IB.potrf_workspace_size(T, 65, alg))
        # The triangle is a value of one compiled method.
        u == 'L' &&
            @test isempty(allocations(IB.potrf!, typeof(u), typeof(A), typeof(ws), typeof(alg)))
    end
    for panel in (IB.Vectorized{16,1}(), IB.Vectorized{4,2}())
        alg = IB.Blocked(32, IB.default_gemm(Float64), IB.default_trsm(Float64), panel)
        A = Matrix{Float64}(I, 4, 4)
        @test_throws ArgumentError IB.potrf_workspace_size(Float64, 4, alg)
        @test_throws ArgumentError IB.potrf!('L', A, alg)
        @test A == I
    end
end
