# Tests of `getrf!`: the stated order against an
# elementwise oracle with groups of `nb` and its own pivot rule, the bits of
# the blocked reference for every `nb` and every accepted inner algorithm on
# square and rectangular shapes, with and without a workspace and for every
# layout; the zero and NaN pivots and the status; the residual bound, LAPACK
# and `lu`; the quick paths, errors, allocation, concurrent calls and the
# depths.

@testsetup module GetrfCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export lu_oracle!, getrf_inner, getrf_ws, getrf_residual

# The elementwise oracle of the stated order with blocks of `nb` columns:
# each element from the final values of the earlier columns, the groups of
# the blocks before the element's block subtracted as one term each and the
# terms of its own block one at a time; the pivot of a column by the first
# largest key, the sum of the absolute values of the parts, or the first
# NaN; the interchange over all columns. Returns the status.
function lu_oracle!(A::AbstractMatrix{T}, ipiv::AbstractVector{Int}, nb) where {T}
    m, n = size(A)
    R = real(T)
    k = min(m, n)
    key(a) = abs(real(a)) + abs(imag(a))
    block_start(j) = nb * ((min(j, k) - 1) ÷ nb) + 1
    # The element (i, j) less its terms q < last + 1: the groups of the
    # blocks before `first`, then the terms from `first` one at a time.
    function updated(i, j, first, last)
        t = A[i, j]
        for g0 in 1:nb:(first - 1)
            s = zero(T)
            for q in g0:min(g0 + nb - 1, first - 1)
                s = IB.fma_dot(s, A[i, q], A[q, j])
            end
            t = IB.fma_axpy(-one(R), s, t)
        end
        for q in first:last
            t = IB.fma_dot(t, -A[i, q], A[q, j])
        end
        return t
    end
    info = 0
    for j in 1:n
        for p in 1:min(j - 1, k)
            A[p, j] = updated(p, j, block_start(p), p - 1)
        end
        j <= k || continue
        first = block_start(j)
        for i in j:m
            A[i, j] = updated(i, j, first, j - 1)
        end
        pivot = j
        best = key(A[j, j])
        if !isnan(best)
            for i in (j + 1):m
                c = key(A[i, j])
                if isnan(c)
                    pivot = i
                    break
                elseif c > best
                    best = c
                    pivot = i
                end
            end
        end
        ipiv[j] = pivot
        if pivot != j
            for c in 1:n
                A[j, c], A[pivot, c] = A[pivot, c], A[j, c]
            end
        end
        d = A[j, j]
        if iszero(d)
            info == 0 && (info = j)
        else
            for i in (j + 1):m
                A[i, j] = IB.divide(A[i, j], d)
            end
        end
    end
    return info
end

# The inner algorithms: the reference, the default of gemm! and trsm!, and
# the unpacked and packed algorithms of the defaults.
function getrf_inner(::Type{T}) where {T}
    IB.is_blas_type(T) || return ((IB.Reference(), IB.Reference()),)
    update = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    solve = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
    return ((IB.Reference(), IB.Reference()), (update, solve),
            (update.unpacked, solve.left.unpacked), (update.packed, solve.left.packed),
            (update.packed, IB.Sided(solve.left.packed, solve.right.packed)))
end
getrf_ws(::Type{T}, m, n, alg) where {T} = zeros(UInt8, IB.getrf_workspace_size(T, m, n, alg))

# The residual `P A - L U` of the factor `F` with the pivots `ipiv` against
# the input `A`, in the precision of `R`, with the sum of the absolute
# products and elements as the scale of each element.
function getrf_residual(::Type{R}, A, F, ipiv) where {R}
    m, n = size(A)
    k = min(m, n)
    perm = collect(1:m)
    for j in 1:k
        perm[j], perm[ipiv[j]] = perm[ipiv[j]], perm[j]
    end
    L = [i > p ? R(F[i, p]) : i == p ? one(R) : zero(R) for i in 1:m, p in 1:k]
    U = [p <= j ? R(F[p, j]) : zero(R) for p in 1:k, j in 1:n]
    PA = [R(A[perm[i], j]) for i in 1:m, j in 1:n]
    return abs.(L * U .- PA), abs.(L) * abs.(U) .+ abs.(PA)
end
end

@testitem "getrf!: the stated order and the bits of the blocked reference" tags = [:structured] setup = [
    TestUtils, GetrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2501)
    shapes = [(n, n) for n in [0:9; random_sizes(rng, 2, 20, 70)]]
    append!(shapes, [(0, 3), (3, 0), (1, 5), (5, 1), (7, 13), (13, 7), (40, 23), (23, 40)])
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), (m, n) in shapes
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        for nb in unique((1, 2, 3, 5, 8, max(k, 1)))
            expected = copy(A)
            pivots = zeros(Int, k)
            @test lu_oracle!(expected, pivots, nb) == 0
            # The scalar blocked form, and the reference for one block.
            B = copy(A)
            ipiv = zeros(Int, k)
            @test IB.getrf_reference!(B, ipiv, m, n, nb) == 0
            @test bits_equal(B, expected) && ipiv == pivots
            if nb >= k
                r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), IB.Reference())
                @test info == 0 && bits_equal(r, expected) && ipiv == pivots
            end
            for (update, solve) in getrf_inner(T)
                alg = IB.Blocked(nb, update, solve)
                ws = getrf_ws(T, m, n, alg)
                r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), ws, alg)
                @test info == 0 && bits_equal(r, expected) && ipiv == pivots
                if !IB.needs_workspace(alg)
                    r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), alg)
                    @test info == 0 && bits_equal(r, expected) && ipiv == pivots
                end
            end
        end
        # The default algorithm, the reference for Float16, and every layout
        # of A and ipiv.
        expected = copy(A)
        pivots = zeros(Int, k)
        lu_oracle!(expected, pivots, IB.is_blas_type(T) ? IB.DEFAULT_FACTORIZATION_NB : max(k, 1))
        r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k))
        @test info == 0 && bits_equal(r, expected) && ipiv == pivots
        ws = getrf_ws(T, m, n, IB.default_algorithm(IB.getrf!, A, ipiv))
        for (_, pv) in vector_variants(zeros(Int, k)), (_, Av) in matrix_variants(A)
            r, ipiv, info = IB.getrf!(Av, pv, ws)
            @test info == 0 && bits_equal(collect(r), expected) && collect(ipiv) == pivots
        end
        for (_, Av) in matrix_variants(A)
            r, ipiv, info = IB.getrf!(Av, zeros(Int, k))
            @test info == 0 && bits_equal(collect(r), expected) && ipiv == pivots
        end
    end
end

@testitem "getrf!: zero and NaN pivots" tags = [:structured] setup = [TestUtils, GetrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2502)
    for T in (Float32, Float64), n in (2, 6, 20)
        # Two equal rows of a real matrix in the unblocked order: when one
        # is the pivot row, the multiplier of the other is exactly one, the
        # division of a value by itself, so its row becomes exactly zero
        # and sinks to the last pivot, which is exactly zero. The status
        # names the last column and the factorization completes. A block
        # group sums the pivot's term with the earlier terms of its block,
        # a complex division by itself and LAPACK's scaling by the
        # reciprocal leave a rounded residue; the blocked forms are checked
        # against the oracle only.
        A = test_randn(rng, T, n, n)
        A[n, :] = A[1, :]
        for alg in (IB.Reference(), IB.Blocked(n, IB.Reference(), IB.Reference()),
                    IB.Blocked(3, IB.Reference(), IB.Reference()),
                    IB.default_algorithm(IB.getrf!, A, zeros(Int, n)))
            nb = alg isa IB.Reference ? n : alg.nb
            expected, pivots = copy(A), zeros(Int, n)
            status = lu_oracle!(expected, pivots, nb)
            r, ipiv, info = IB.getrf!(copy(A), zeros(Int, n), getrf_ws(T, n, n, alg), alg)
            @test info == status && bits_equal(r, expected) && ipiv == pivots
            nb >= n && @test info == n && iszero(r[n, n])
        end
    end
    # Direct cases: an exactly singular matrix and a NaN.
    for T in (Float64, ComplexF64)
        M = T[1 2 3; 2 4 6; 1 1 1]
        r, ipiv, info = IB.getrf!(copy(M), zeros(Int, 3))
        l, lpiv, linfo = LinearAlgebra.LAPACK.getrf!(copy(M); check=false)
        @test info == linfo == 3 && ipiv == lpiv
        @test iszero(r[3, 3])
        Z = zeros(T, 2, 2)
        @test IB.getrf!(Z, zeros(Int, 2)) == (Z, [1, 2], 1)
        N = T[1 2; NaN 3]
        r, ipiv, info = IB.getrf!(copy(N), zeros(Int, 2))
        @test info == 0 && ipiv == [2, 2] && isnan(r[1, 1]) && isnan(r[2, 1]) && isnan(r[2, 2])
    end
end

@testitem "getrf!: accuracy" tags = [:structured] setup = [TestUtils, GetrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2503)
    worst = WorstRatios()
    shapes = [(n, n) for n in [1:6; random_sizes(rng, 3, 20, 200)]]
    append!(shapes, [(90, 40), (40, 90)])
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), (m, n) in shapes
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        R = reference_type(T)
        default = IB.default_algorithm(IB.getrf!, A, zeros(Int, k))
        # Float16 takes the reference inner kernels.
        algs = default isa IB.Blocked ?
               (IB.Reference(), default, IB.Blocked(5, default.update.unpacked, IB.Reference())) :
               (IB.Reference(), IB.Blocked(5, IB.Reference(), IB.Reference()))
        for alg in algs
            F, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), getrf_ws(T, m, n, alg), alg)
            @test info == 0
            err, S = getrf_residual(R, A, F, ipiv)
            D = IB.rounding_depth(IB.getrf!, alg, T, m, n)
            μ = IB.underflow_weight(IB.getrf!, alg, T, m, n)
            bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
            @test record!(worst, (T, alg), Float64(maximum(err ./ bound))) <= 1
            # LAPACK, in Float32 for Float16 data: the same pivots give
            # factors that agree to a tolerance of the order and the
            # precision; different pivots, which the association allows, are
            # not compared.
            L, lpiv, linfo = LinearAlgebra.LAPACK.getrf!(lapack_copy(A), zeros(Int, k))
            @test linfo == 0
            if lpiv == ipiv
                tolerance = 32 * k * eps(real(T)) * maximum(abs, F)
                @test maximum(abs.(F .- L)) <= tolerance
            end
            if m == n
                W = lu(lapack_copy(A))
                @test maximum(abs.(W.L * W.U .- A[W.p, :])) <=
                      32 * k * eps(real(T)) * maximum(abs, A)
            end
        end
    end
    report(worst, "getrf!")
end

@testitem "getrf!: quick paths, workspace, errors and the tuned profile" tags = [:structured] setup = [
    TestUtils, GetrfCases,
] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2504)
    for T in (Float64, ComplexF32)
        # An empty matrix returns itself with status 0; a 1 × 1 matrix is
        # its own factor.
        E, P = zeros(T, 0, 3), zeros(Int, 0)
        @test IB.getrf!(E, P) === (E, P, 0)
        one_by_one = fill(T(4), 1, 1)
        @test IB.getrf!(one_by_one, zeros(Int, 1)) == (one_by_one, [1], 0) && one_by_one[1] == 4
        m, n = 70, 90
        A = test_randn(rng, T, m, n)
        ipiv = zeros(Int, m)
        default = IB.default_algorithm(IB.getrf!, A, ipiv)
        @test default isa IB.Blocked && default.nb == IB.DEFAULT_FACTORIZATION_NB
        @test default.update === IB.default_algorithm(IB.gemm!, A, A, A)
        @test default.solve === IB.default_algorithm(IB.trsm!, A, A)
        # The workspace: the maximum of the composed queries over the
        # blocks; a short one is rejected before any write.
        bytes = IB.getrf_workspace_size(T, m, n)
        expected = max(IB.trsm_workspace_size(T, 'L', 64, n - 64, default.solve),
                       IB.gemm_workspace_size(T, m - 64, n - 64, 64, default.update),
                       IB.trsm_workspace_size(T, 'L', 6, n - 70, default.solve))
        @test bytes == expected
        @test IB.getrf_workspace_size(T, m, n, IB.Reference()) == 0
        @test IB.getrf_workspace_size(T, 0, 5) == 0 && IB.getrf_workspace_size(T, 5, 0) == 0
        @test_throws ArgumentError IB.getrf_workspace_size(T, -1, 2)
        packed = IB.Blocked(16, default.update.packed, default.solve)
        pbytes = IB.getrf_workspace_size(T, m, n, packed)
        @test pbytes > 0
        B = copy(A)
        @test_throws ArgumentError IB.getrf!(B, ipiv, zeros(UInt8, pbytes - 1), packed)
        @test_throws ArgumentError IB.getrf!(B, ipiv, packed)
        @test bits_equal(B, A)
        # Errors before any write.
        @test_throws DimensionMismatch IB.getrf!(B, zeros(Int, m - 1))
        @test_throws DimensionMismatch IB.getrf!(B, zeros(Int, n))
        @test_throws ArgumentError IB.getrf!(B, zeros(Int32, m))
        @test_throws ArgumentError IB.getrf!(B, ipiv, IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.getrf!(B, ipiv, default.update)
        @test_throws ArgumentError IB.getrf!(B, ipiv, IB.Widened{Float64}(IB.Reference()))
        # The inner algorithms compute in the element type: a widened update
        # or solve, also inside a Sided solve, is rejected before any write.
        for alg in (IB.Blocked(8, IB.Widened{Float64}(IB.Reference()), IB.Reference()), IB.Blocked(8, IB.Reference(), IB.Widened{Float64}(IB.Reference())),
                    IB.Blocked(8, IB.Reference(), IB.Sided(IB.Reference(), IB.Widened{Float64}(IB.Reference()))))
            @test_throws ArgumentError IB.getrf!(B, ipiv, alg)
        end
        @test_throws ArgumentError IB.getrf!(B, ipiv, IB.Blocked(default.update.packed.kc + 1,
                                                                 default.update, default.solve))
        @test_throws ArgumentError IB.getrf!(B, ipiv, IB.Blocked(8, IB.Vectorized{4,2}(),
                                                                 default.solve))
        @test_throws ArgumentError IB.getrf!(B, ipiv, IB.Blocked(8, default.update,
                                                                 IB.Vectorized{4,2}()))
        @test bits_equal(B, A)
        for E in (Int, BigFloat)
            W = Matrix{E}(E <: Integer ? [i == j ? 4 : 1 for i in 1:5, j in 1:5] :
                          real.(A[1:5, 1:5]))
            before = copy(W)
            @test_throws ArgumentError IB.getrf!(W, zeros(Int, 5))
            @test W == before
        end
        # The blocks of the tuned profile give the bits of the default
        # blocks.
        tuned = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, IB.Tuned(), IB.Tuned())
        ws = zeros(UInt8, IB.getrf_workspace_size(T, m, n, IB.resolve_tuned(tuned, T)))
        @test bits_equal(first(IB.getrf!(copy(A), zeros(Int, m), ws, tuned)),
                         first(IB.getrf!(copy(A), zeros(Int, m))))
    end
end

@testitem "getrf!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, GetrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2505)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, V, Ws = Matrix{T}, Vector{Int}, Vector{UInt8}
        default = IB.default_algorithm(IB.getrf!, zeros(T, 0, 0), zeros(Int, 0))
        @test isempty(allocations(IB.getrf!, M, V,
                                  typeof(IB.default_algorithm(IB.getrf!, T))))
        @test isempty(allocations(IB.getrf!, M, V, Ws))
        @test isempty(allocations(IB.getrf!, M, V, IB.Reference))
        @test isempty(allocations(IB.getrf!, M, V, Ws, typeof(default)))
        # The algorithms of a profile, which give the bits of the default.
        p = IB.gemm_profile(T, :avx512)
        profiled = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, p.bysize, p.trsm)
        @test isempty(allocations(IB.getrf!, M, V, Ws, typeof(profiled)))
        @test isempty(allocations(IB.getrf!, typeof(view(zeros(T, 4, 4), 1:2:3, :)), V, Ws))
        m, n = 100, 80
        A = test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.getrf_workspace_size(T, m, n))
        # Each task factors its own copy with its own pivots and workspace.
        call(out) = first(IB.getrf!(copyto!(out.A, A), out.ipiv, out.ws))
        @test concurrent_results_match(call, () -> (; A=copy(A), ipiv=zeros(Int, n), ws=copy(ws)),
                                       (A,))
        # The depth: the reference trsm! of the order, and one per group
        # store of the blocked form beyond the first.
        for (p, q) in ((0, 3), (3, 0), (1, 1), (5, 9), (9, 5), (64, 70), (200, 130))
            k = min(p, q)
            trsm = IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
            @test IB.rounding_depth(IB.getrf!, IB.Reference(), T, p, q) == trsm
            @test IB.rounding_depth(IB.getrf!, default, T, p, q) ==
                  (k == 0 ? 0 : trsm + cld(k, 64) - 1)
            @test IB.rounding_depth(IB.getrf!, IB.Blocked(5, default.update, default.solve),
                                    T, p, q) == (k == 0 ? 0 : trsm + cld(k, 5) - 1)
            w = IB.underflow_weight(IB.trsm!, IB.Reference(), T, one(real(T)), k)
            @test IB.underflow_weight(IB.getrf!, IB.Reference(), T, p, q) == (k == 0 ? 0 : w)
            @test IB.underflow_weight(IB.getrf!, default, T, p, q) >=
                  (k == 0 ? 0 : w + cld(k, 64) - 1)
        end
        @test_throws ArgumentError IB.rounding_depth(IB.getrf!, IB.Reference(), T, -1, 2)
    end
    @test IB.default_algorithm(IB.getrf!, zeros(Float16, 2, 2), zeros(Int, 2)) === IB.Reference()
    @test IB.default_algorithm(IB.getrf!, zeros(BigFloat, 2, 2), zeros(Int, 2)) === IB.Reference()
end

@testitem "getrf!: the vectorized panel at the boundaries of its vectors" tags = [:structured] setup = [
    TestUtils, GetrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2502)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.panel_width(T)
        # The rows above the diagonal of a panel column by blocks of W rows
        # from the panel's first row: a last block of fewer rows, which ends
        # within the matrix or at its last row, in the first and second panel.
        shapes = [(m, n) for s in unique(filter(>(0), [W - 1, W, W + 1, 4W - 1, 4W, 4W + 1]))
                  for (m, n) in ((s, s), (s + 3, s), (s, s + 3))]
        append!(shapes, [(2W + 5, 70), (70, 140), (67, 130), (130, 70)])
        for (m, n) in shapes
            A = test_randn(rng, T, m, n)
            k = min(m, n)
            expected = copy(A)
            pivots = zeros(Int, k)
            @test lu_oracle!(expected, pivots, IB.DEFAULT_FACTORIZATION_NB) == 0
            r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), IB.default_algorithm(IB.getrf!, T))
            @test info == 0 && bits_equal(r, expected) && ipiv == pivots
        end
        # The vector panel alone on the matrices of at most
        # GETRF_SCALAR_ORDER rows and columns, which `getrf!` gives to the
        # scalar panel, and on taller ones: one panel of all columns is the
        # factorization with one block.
        for n in 1:(IB.GETRF_SCALAR_ORDER + 1), m in (n, n + 1, n + W - 1, n + W)
            A = test_randn(rng, T, m, n)
            expected, pivots = copy(A), zeros(Int, n)
            @test lu_oracle!(expected, pivots, n) == 0
            B, ipiv = copy(A), zeros(Int, n)
            @test IB.getrf_panel_vectors!(Val(W), B, ipiv, m, n, 1, n, 0) == 0
            @test bits_equal(B, expected) && ipiv == pivots
            small = max(m, n) <= IB.GETRF_SCALAR_ORDER
            @test IB.vector_panel(A, m, n) == !small
            r, ipiv, info = IB.getrf!(copy(A), zeros(Int, n), IB.default_algorithm(IB.getrf!, T))
            @test info == 0 && bits_equal(r, expected) && ipiv == pivots
            r, ipiv, info = IB.getrf!(copy(A), zeros(Int, n))
            @test info == 0 && ipiv == pivots
        end
    end
end


@testitem "getrf!: the column blocks of the panel and their register tiles" tags = [:structured] setup = [
    TestUtils, GetrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2611)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.panel_width(T)
        C = IB.prefix_columns(Val(W), T)
        R = IB.prefix_rows(Val(W), T)
        d = IB.default_getrf(T)
        # Panels of one to three blocks of W columns and a last partial
        # block, tiles of C columns and a column left over, and rows from a
        # block that end within a tile of R vectors, a vector or a row.
        for nb in unique([W + 1, 2W - 1, 2W, 2W + C ÷ 2 + 1, 3W])
            for m in unique([2W + 3, R * W + W + 1, 3W + R * W - 1, 4W + 7])
                for n in (min(m, nb + 5), m, m + 4)
                    k = min(m, n)
                    A = test_randn(rng, T, m, n)
                    alg = IB.Blocked(nb, d.update, d.solve)
                    expected, pivots = copy(A), zeros(Int, k)
                    s = lu_oracle!(expected, pivots, nb)
                    r, ipiv, info = IB.getrf!(copy(A), zeros(Int, k), alg)
                    @test info == s && bits_equal(r, expected) && ipiv == pivots
                    # A zero column in a later block of the panel.
                    k > W + 2 || continue
                    Z = copy(A)
                    Z[:, W + 2] .= 0
                    expected, pivots = copy(Z), zeros(Int, k)
                    s = lu_oracle!(expected, pivots, nb)
                    r, ipiv, info = IB.getrf!(copy(Z), zeros(Int, k), alg)
                    @test info == s && s > 0 && bits_equal(r, expected; nan_bits=false) &&
                          ipiv == pivots
                end
            end
        end
    end
end
