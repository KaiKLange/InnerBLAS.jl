# Tests of `potri!`: the reference product against an out-of-place oracle,
# the bits of the blocked form against the composition of the kernels, with
# and without a workspace and for every layout; the status of a zero
# diagonal element; the bound of the product and the forward bound of the
# theory, and LAPACK; the quick paths, errors, allocation, concurrent calls
# and the depths.

@testsetup module PotriCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export cholesky_factor, potri_composed!, potri_inner, potri_ws
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))

# The Cholesky factor of a positive definite fixture, with NaN in the other
# triangle.
function cholesky_factor(rng, ::Type{T}, uplo, n) where {T}
    F = spd_matrix(rng, T, uplo, n)
    _, info = IB.potrf!(uplo, F, IB.Reference())
    info == 0 || error("the fixture is not positive definite")
    return F
end

# The blocked form as the composition of trtri! and the kernels of the
# product on views, with the reference product of the diagonal blocks.
function potri_composed!(A::AbstractMatrix{T}, uplo, alg) where {T}
    n = size(A, 1)
    IB.trtri!(uplo, 'N', A, fill(0xff, IB.trtri_workspace_size(T, n, alg)), alg)
    t = T <: Complex ? 'C' : 'T'
    for j0 in 1:alg.nb:n
        j1 = min(j0 + alg.nb - 1, n)
        block, before, after = j0:j1, 1:(j0 - 1), (j1 + 1):n
        D = view(A, block, block)
        if uplo == 'L'
            j0 > 1 && IB.trmm!('L', 'L', t, 'N', 1, D, view(A, block, before), alg.panel)
            IB.lauum_kernel!(IB.Reference(), true, D, length(block), nothing)
            if j1 < n
                j0 > 1 && IB.gemm!(t, 'N', 1, view(A, after, block), view(A, after, before), 1,
                                   view(A, block, before), IB.Reference())
                IB.herk!('L', t, 1, view(A, after, block), 1, D, IB.Reference())
            end
        else
            j0 > 1 && IB.trmm!('R', 'U', t, 'N', 1, D, view(A, before, block), alg.panel)
            IB.lauum_kernel!(IB.Reference(), false, D, length(block), nothing)
            if j1 < n
                j0 > 1 && IB.gemm!('N', t, 1, view(A, before, after), view(A, block, after), 1,
                                   view(A, before, block), IB.Reference())
                IB.herk!('U', 'N', 1, view(A, block, after), 1, D, IB.Reference())
            end
        end
    end
    return A
end

# The inner algorithms with the reduction blocks of the reference, whose
# bits the composition above reproduces: the reference, the unpacked
# algorithm of the default update and the default solve and panel, and a
# packed update with a kc above the inner dimensions of the tests.
function potri_inner(::Type{T}) where {T}
    d = IB.default_algorithm(IB.potri!, zeros(T, 0, 0))
    p = d.update.packed
    wide = typeof(p)(p.mc, 1024, p.nc)
    return ((IB.Reference(), IB.Reference(), IB.Reference()),
            (d.update.unpacked, d.solve, d.panel), (wide, d.solve.right.packed, d.panel))
end
potri_ws(::Type{T}, n, alg) where {T} = fill(0xff, IB.potri_workspace_size(T, n, alg))
end

@testitem "potri!: the stated order and the bits of the blocked form" tags = [:structured] setup = [
    TestUtils, PotriCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2601)
    # The reference product out of place: each element of the triangle from
    # the inverse, the diagonal term first, and the real part on the
    # diagonal.
    function lauum_oracle(X::AbstractMatrix{T}, uplo) where {T}
        n = size(X, 1)
        Z = copy(X)
        for j in 1:n, i in (uplo == 'U' ? (1:j) : (j:n))
            acc = zero(T)
            for p in (uplo == 'U' ? j : i):n
                acc = uplo == 'U' ? fma_dot_written(acc, X[i, p], conj(X[j, p])) :
                      fma_dot_written(acc, conj(X[p, i]), X[p, j])
            end
            Z[i, j] = i == j ? T(real(acc)) : acc
        end
        return Z
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        n in [0:24; 31:33; 47:49; 63:65; random_sizes(rng, 2, 25, 90)]

        F = cholesky_factor(rng, T, uplo, n)
        X = first(IB.trtri!(uplo, 'N', copy(F), IB.Reference()))
        expected = lauum_oracle(X, uplo)
        d = IB.default_algorithm(IB.potri!, F)
        for alg in (IB.Reference(), IB.Blocked(max(n, 1), d.update, d.solve, d.panel))
            r, info = IB.potri!(uplo, copy(F), potri_ws(T, n, alg), alg)
            @test info == 0 && bits_equal(r, expected)
        end
        for nb in unique((1, 2, 3, 5, 8, 16)), inner in potri_inner(T)
            alg = IB.Blocked(nb, inner...)
            composed = potri_composed!(copy(F), uplo, alg)
            r, info = IB.potri!(uplo, copy(F), potri_ws(T, n, alg), alg)
            @test info == 0 && bits_equal(r, composed)
            if !IB.needs_workspace(alg)
                @test bits_equal(first(IB.potri!(uplo, copy(F), alg)), composed)
            end
        end
        # The default algorithm, with and without its workspace, and every
        # layout: the composition with the default inner algorithms.
        ws = potri_ws(T, n, d)
        expected = first(IB.potri!(uplo, copy(F), ws, d))
        for (_, Fv) in matrix_variants(F)
            @test bits_equal(collect(first(IB.potri!(uplo, Fv, ws, d))), expected)
        end
        # The call without a workspace runs other schedules of its products.
        expected = first(IB.potri!(uplo, copy(F), d))
        for (_, Fv) in matrix_variants(F)
            @test bits_equal(collect(first(IB.potri!(uplo, Fv, d))), expected)
        end
    end
end

@testitem "potri!: a zero diagonal element" tags = [:structured] setup = [TestUtils, PotriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2602)
    for T in (Float64, ComplexF32), uplo in ('U', 'L'), n in (1, 7, 70)
        F = cholesky_factor(rng, T, uplo, n)
        for j in unique((1, (n + 1) ÷ 2, n))
            B = copy(F)
            B[j, j] = zero(T)
            for alg in (IB.Reference(), IB.default_algorithm(IB.potri!, B))
                C = copy(B)
                @test IB.potri!(uplo, C, alg) === (C, j)
                @test bits_equal(C, B)
            end
        end
    end
end

@testitem "potri!: accuracy" tags = [:structured] setup = [TestUtils, PotriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2603)
    worst = WorstRatios()
    triangle(A, uplo) = uplo == 'U' ? Matrix(UpperTriangular(to_reference(A))) :
                        Matrix(LowerTriangular(to_reference(A)))
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16), uplo in ('U', 'L'),
        n in [1:6; random_sizes(rng, 3, 20, 120)]

        F = cholesky_factor(rng, T, uplo, n)
        U = triangle(F, uplo)
        Xe = inv(uplo == 'U' ? UpperTriangular(U) : LowerTriangular(U))
        Xe = Matrix(Xe)
        Z = uplo == 'U' ? Xe * Xe' : Xe' * Xe
        K = complex_factor(T, 1, 0)
        d = IB.default_algorithm(IB.potri!, F)
        # Float16 takes the reference inner kernels.
        algs = d isa IB.Blocked ? (IB.Reference(), d, IB.Blocked(5, d.update, d.solve, d.panel)) :
               (IB.Reference(), IB.Blocked(5, IB.Reference(), IB.Reference(), IB.Reference()))
        for alg in algs
            r, info = IB.potri!(uplo, copy(F), potri_ws(T, n, alg), alg)
            @test info == 0
            # The inverse of the first step, which trtri! with the same
            # algorithm gives bit for bit, the bound of its residual, and the
            # bound of the product.
            X = triangle(first(IB.trtri!(uplo, 'N', copy(F), potri_ws(T, n, alg), alg)), uplo)
            G = abs.(X) * abs.(U)
            dmax = maximum(i -> abs(U[i, i]), 1:n)
            μR = IB.underflow_weight(IB.trtri!, alg, T, n) + (T <: Complex ? 2 * sqrt(2) : 1) * dmax
            RB = product_bound(G, IB.rounding_depth(IB.trtri!, alg, T, n), K, μR, T)
            @test residual_ratio(X * U - I, RB) <= 1
            P = uplo == 'U' ? X * X' : X' * X
            SP = uplo == 'U' ? abs.(X) * abs.(X)' : abs.(X)' * abs.(X)
            EB = product_bound(SP, IB.rounding_depth(IB.potri!, alg, T, n), K,
                               IB.underflow_weight(IB.potri!, alg, T, n), T)
            Zh = triangle(r, uplo)
            stored = [(uplo == 'U') == (i <= j) || i == j for i in 1:n, j in 1:n]
            @test record!(worst, (T, alg, :product),
                          residual_ratio((Zh - P)[stored], EB[stored])) <= 1
            # The forward bound of the theory.
            bound = uplo == 'U' ?
                    RB * abs.(Z) + abs.(Z) * RB' + RB * abs.(Z) * RB' + EB :
                    abs.(Xe') * (RB + RB' + RB' * RB) * abs.(Xe) + EB
            @test record!(worst, (T, alg, :forward),
                          residual_ratio((Zh - Z)[stored], bound[stored])) <= 1
            # LAPACK, in Float32 for Float16 data, to a tolerance of the order
            # and the precision, since the fixture is well conditioned.
            Fz = replace(F, T(NaN) => zero(T))
            lapack = LinearAlgebra.LAPACK.potri!(uplo, lapack_copy(Fz))
            tolerance = 32 * n * eps(real(T)) * maximum(abs, r[stored])
            @test maximum(abs.(r[stored] .- lapack[stored])) <= tolerance
        end
    end
    report(worst, "potri!")
end

@testitem "potri!: quick paths, workspace and errors" tags = [:structured] setup = [TestUtils, PotriCases] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    panel = IB.default_algorithm(IB.potri!, ComplexF64).panel
    short_tail = IB.Blocked(1024, IB.Reference(), IB.Reference(), panel)
    @test IB.potri_workspace_size(ComplexF64, 1025, short_tail) == 0
    rng = StableRNG(2604)
    for T in (Float64, ComplexF32), uplo in ('U', 'L')
        E = zeros(T, 0, 0)
        @test IB.potri!(uplo, E) === (E, 0)
        one_by_one = fill(T(2), 1, 1)
        @test IB.potri!(uplo, one_by_one) === (one_by_one, 0) && one_by_one[1] == 0.25
        n = 150
        F = cholesky_factor(rng, T, uplo, n)
        default = IB.default_algorithm(IB.potri!, F)
        @test default === IB.default_algorithm(IB.trtri!, F)
        # The workspace: the largest query of the composed kernels; a short
        # one is rejected before any write.
        # It also holds the copy of 64 columns of a block row of the lower
        # product.
        @test IB.potri_workspace_size(T, n, default) ==
              max(IB.trtri_workspace_size(T, n, default),
                  64 * 64 * sizeof(T) + 63,
                  maximum(max(IB.gemm_workspace_size(T, m, b, k, default.update),
                              IB.gemm_workspace_size(T, b, m, k, default.update),
                              IB.syrk_workspace_size(T, b, k, default.update))
                          for (m, b, k) in ((0, 64, 86), (64, 64, 22))))
        @test IB.potri_workspace_size(T, n, IB.Reference()) == 0
        @test IB.potri_workspace_size(T, 0, default) == 0
        @test_throws ArgumentError IB.potri_workspace_size(T, -1)
        # The last block of an order near typemax(Int) ends the loops of the
        # queries without an overflow of the next block's start.
        d = IB.default_algorithm(IB.potri!, T)
        one_block = IB.Blocked(typemax(Int), d.update, d.solve, d.panel)
        @test IB.trtri_workspace_size(T, typemax(Int), one_block) == 0
        # The transposed copy of a diagonal block of that order has no size.
        if IB.LAUUM_TRANSPOSED_BLOCK[Symbol(T)] === nothing
            @test IB.potri_workspace_size(T, typemax(Int), one_block) == 0
        else
            @test_throws ArgumentError IB.potri_workspace_size(T, typemax(Int), one_block)
        end
        two_blocks = IB.Blocked(typemax(Int) - 1, d.update, d.solve, d.panel)
        @test IB.trtri_workspace_size(T, typemax(Int), two_blocks) ==
              max(IB.trsm_workspace_size(T, 'R', 1, typemax(Int) - 1, d.solve),
                  IB.trsm_workspace_size(T, 'R', typemax(Int) - 1, 1, d.solve),
                  IB.trmm_workspace_size(T, 'L', typemax(Int) - 1, 1, d.panel))
        # The copy of a block row of a complex type, of one column here,
        # exceeds the bytes of an `Int`; a real type takes none for blocks
        # of more than 384 columns.
        if T <: Real
            @test IB.potri_workspace_size(T, typemax(Int), two_blocks) >= 0
        else
            @test_throws ArgumentError IB.potri_workspace_size(T, typemax(Int), two_blocks)
        end
        packed = IB.Blocked(16, default.update.packed, default.solve, default.panel)
        pbytes = IB.potri_workspace_size(T, n, packed)
        @test pbytes > 0
        B = copy(F)
        @test_throws ArgumentError IB.potri!(uplo, B, zeros(UInt8, pbytes - 1), packed)
        @test_throws ArgumentError IB.potri!(uplo, B, packed)
        # Errors before any write.
        @test_throws DimensionMismatch IB.potri!(uplo, zeros(T, 3, 4))
        @test_throws ArgumentError IB.potri!('X', B)
        for alg in (IB.Vectorized{4,2}(), default.update, IB.Widened{Float64}(IB.Reference()),
                    IB.Blocked(8, IB.Widened{Float64}(IB.Reference()), default.solve,
                               default.panel),
                    IB.Blocked(8, IB.Vectorized{4,2}(), default.solve, default.panel),
                    IB.Blocked(8, default.update, default.solve, default.update.packed))
            @test_throws ArgumentError IB.potri!(uplo, B, alg)
        end
        @test bits_equal(B, F)
        for E in (Int, BigFloat)
            W = Matrix{E}(E <: Integer ? [i == j ? 2 : 0 for i in 1:4, j in 1:4] : I(4))
            before = copy(W)
            @test_throws ArgumentError IB.potri!(uplo, W)
            @test W == before
        end
        # The blocks of the tuned profile give the bits of the default, and
        # so do panels of a BySize or Tuned(), which trmm! takes.
        for panel in (default.panel, IB.Tuned(), IB.gemm_profile(T, :avx512).bysize)
            tuned = IB.Blocked(IB.DEFAULT_FACTORIZATION_NB, IB.Tuned(), IB.Tuned(), panel)
            ws = zeros(UInt8, IB.potri_workspace_size(T, n, tuned))
            @test bits_equal(first(IB.potri!(uplo, copy(F), ws, tuned)),
                             first(IB.potri!(uplo, copy(F), potri_ws(T, n, default), default)))
        end
    end
end

@testitem "potri!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, PotriCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2605)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        default = IB.default_algorithm(IB.potri!, zeros(T, 0, 0))
        @test isempty(allocations(IB.potri!, Char, M,
                                  typeof(IB.default_algorithm(IB.potri!, T))))
        @test isempty(allocations(IB.potri!, Char, M, Ws))
        @test isempty(allocations(IB.potri!, Char, M, IB.Reference))
        @test isempty(allocations(IB.potri!, Char, M, Ws, typeof(default)))
        @test isempty(allocations(IB.potri!, Char, typeof(view(zeros(T, 4, 4), 1:2:3, :)), Ws))
        n = 100
        F = cholesky_factor(rng, T, 'U', n)
        ws = zeros(UInt8, IB.potri_workspace_size(T, n))
        call(out) = first(IB.potri!('U', copyto!(out.A, F), out.ws))
        @test concurrent_results_match(call, () -> (; A=copy(F), ws=copy(ws)), (F,))
        # The depth of the product: an inner product of n terms for the
        # reference; for the blocks, that of the block's trmm! or reference
        # product plus that of gemm! with the columns to the right.
        for k in (0, 1, 5, 64, 65, 200)
            @test IB.rounding_depth(IB.potri!, IB.Reference(), T, k) ==
                  (T <: Complex ? 2k : k)
            blocked = IB.Blocked(64, default.update, default.solve, default.panel)
            expected = k <= 64 ? (T <: Complex ? 2k : k) :
                       max(T <: Complex ? 128 : 64,
                           IB.rounding_depth(IB.trmm!, default.panel, T, 64)) +
                       IB.rounding_depth(IB.gemm!, default.update, T, k, k, k - 64)
            @test IB.rounding_depth(IB.potri!, blocked, T, k) >= expected
            @test IB.underflow_weight(IB.potri!, IB.Reference(), T, k) ==
                  IB.underflow_weight(IB.trmv!, IB.Reference(), T, k)
        end
        @test_throws ArgumentError IB.rounding_depth(IB.potri!, IB.Reference(), T, -1)
    end
    @test IB.default_algorithm(IB.potri!, zeros(Float16, 2, 2)) === IB.Reference()
end

@testitem "potri!: the lower product on copies keeps the bits" tags = [:structured] setup = [TestUtils, PotriCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2611)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.potri!, T)
        t = T <: Complex ? 'C' : 'T'
        # A direct row-product call supplies its block and preceding columns
        # independently. The full factorization partitions them by nb.
        function row_bytes(b, preceding)
            if b < IB.lauum_row_order(T)
                return T <: Real ? b^2 * sizeof(T) + 63 : 0
            end
            row = min(preceding, 64) * b * sizeof(T) + 63
            return T <: Complex ? row + b^2 * sizeof(T) + 63 : row
        end
        # The product of a block row with the adjoint of a block: on the
        # block, on a copy of its adjoint from the left, and on the
        # transpose of the row from the right by the conjugate of the block,
        # at the orders of `lauum_copies`. Zero and negative zero parts keep
        # their signs: `zeroed` clears the imaginary parts, or every third
        # element, or negates the zeros that it sets.
        index(M) = reshape(1:length(M), size(M))
        zeroed = (identity, M -> T.(real.(M)), M -> M .* (mod.(index(M), 3) .!= 0),
                  M -> M .* ifelse.(mod.(index(M), 2) .== 0, -zero(real(T)), one(real(T))))
        for b in (1, 2, 3, 4, 7, 8, 9, 23, 24, 63, 64, 65, 200, 384), k in (1, 5, 130, 300),
            z in (b in (4, 9, 24, 64) && k in (5, 130) ? zeroed : (identity,))
            D = z(cholesky_factor(rng, T, 'L', b))
            B = z(test_randn(rng, T, b, k))
            on_block = IB.trmm!('L', 'L', t, 'N', 1.0, D, copy(B), d.panel)
            on_copy = IB.trmm!('L', 'U', 'N', 'N', 1.0, Matrix(D'), copy(B), d.panel)
            @test bits_equal(on_block, on_copy)
            on_transpose = IB.trmm!('R', 'L', 'N', 'N', 1.0, conj(D), Matrix(transpose(B)),
                                    d.panel)
            @test bits_equal(on_block, Matrix(transpose(on_transpose)))
            @test bits_equal(on_block, IB.trmm!('L', 'L', t, 'N', 1.0, D, copy(B),
                                                IB.Reference()))
            # The product on the copies in the workspace, in a matrix whose
            # other elements stay as they are.
            A = test_randn(rng, T, b + 3, k + b + 2)
            block, before = 2:(b + 1), 1:k
            A[block, (k + 1):(k + b)] .= D
            A[block, before] .= B
            expected = copy(A)
            expected[block, before] .= IB.trmm!('L', 'L', t, 'N', 1.0, D, A[block, before],
                                                d.panel)
            ws = zeros(UInt8, row_bytes(b, k))
            IB.lauum_row_product!(d.panel, A, view(A, block, (k + 1):(k + b)), block, before,
                                  ws)
            @test bits_equal(A, expected)
        end
        # The transposed copies of a triangle, in matrices whose other
        # elements stay as they are, and the product of a diagonal block on
        # them, at every order up to four blocks of the copies.
        P = 64 ÷ sizeof(T)
        for n in 0:(4P + 3)
            X = test_randn(rng, T, n + 2, n + 3)
            Y = test_randn(rng, T, n + 3, n + 2)
            block = view(X, 2:(n + 1), 3:(n + 2))
            copyto!(block, tril(block) + triu(fill(T(NaN), n, n), 1))
            upper, lower = copy(Y), copy(X)
            for j in 1:n, i in 1:j
                upper[i + 1, j + 1] = X[j + 1, i + 2]
            end
            GC.@preserve X Y begin
                x = IB.ColumnAddress(view(X, 2:(n + 1), 3:(n + 2)))
                y = IB.ColumnAddress(view(Y, 2:(n + 1), 2:(n + 1)))
                IB.copy_lower_transposed!(Val(P), y, x, n)
                @test bits_equal(Y, upper)
                fill!(view(X, 2:(n + 1), 3:(n + 2)), T(7))
                for j in 1:n, i in j:n
                    lower[i + 1, j + 2] = Y[j + 1, i + 1]
                    i > j && (lower[j + 1, i + 2] = T(7))
                    Y[i + 1, j + 1] = i > j ? T(NaN) : Y[i + 1, j + 1]
                end
                IB.copy_upper_transposed!(Val(P), x, y, n)
                @test bits_equal(X, lower)
            end
            n == 0 && continue
            F = cholesky_factor(rng, T, 'L', n)
            IB.trtri!('L', 'N', F, IB.Reference())
            expected = copy(F)
            IB.lauum_kernel!(IB.Reference(), true, expected, n, nothing)
            on_block = copy(F)
            IB.lauum_block!(true, on_block, n)
            @test bits_equal(on_block, expected)
            ws = fill(0xff, n^2 * sizeof(T) + 63)
            IB.lauum_lower_transposed!(F, n, ws)
            @test bits_equal(F, expected)
        end
        # The copies need the workspace from two blocks on, for a vectorized
        # panel and, for a real type, blocks of at most 384 columns: at most
        # 64 columns of a block row. A diagonal block of Float32 or
        # ComplexF32 takes a transposed copy from the order of
        # `LAUUM_TRANSPOSED_BLOCK`, with any panel.
        bytes(n, nb) = maximum(j -> row_bytes(min(nb, n - j + 1), j - 1),
                               (nb + 1):nb:n; init=0)
        least = IB.LAUUM_TRANSPOSED_BLOCK[Symbol(T)]
        copied = T in (Float32, ComplexF32)
        @test copied == (least !== nothing)
        block_bytes(b) = copied && b >= least ? b^2 * sizeof(T) + 63 : 0
        @test IB.lauum_block_bytes(T, 64, 10^6) == block_bytes(64)
        if copied
            @test IB.lauum_block_bytes(T, 64, least - 1) == 0
            @test IB.lauum_block_bytes(T, 64, least) == least^2 * sizeof(T) + 63
            @test IB.lauum_block_bytes(T, least - 1, 1000) == 0
        end
        @test IB.lauum_copy_bytes(d, T, 64) == block_bytes(64)
        @test IB.lauum_copy_bytes(d, T, 65) == max(bytes(65, 64), block_bytes(64))
        @test IB.lauum_copy_bytes(d, T, 1000) == bytes(1000, 64) ==
              (T <: Complex ? 2 : 1) * (64 * 64 * sizeof(T) + 63)
        wide = IB.Blocked(385, d.update, d.solve, d.panel)
        @test IB.lauum_copy_bytes(wide, T, 1000) ==
              max(T <: Real ? 0 : bytes(1000, 385), block_bytes(385))
        @test IB.lauum_copy_bytes(IB.Blocked(300, d.update, d.solve, d.panel), T, 1000) ==
              max(bytes(1000, 300), block_bytes(300))
        @test IB.lauum_copy_bytes(IB.Blocked(64, d.update, d.solve, IB.Reference()), T, 1000) ==
              block_bytes(64)
        @test IB.potri_workspace_size(T, d) >= bytes(1000, 64)
        for n in (64, 65, 87, 130, 200, 449), nb in (64, 16, 40)
            alg = nb == 64 ? d : IB.Blocked(nb, d.update, d.solve, d.panel)
            (nb == 64 || n in (87, 200)) || continue
            F = cholesky_factor(rng, T, 'L', n)
            F .+= triu(fill(T(NaN), n, n), 1)   # the other triangle is not read
            ws = zeros(UInt8, IB.potri_workspace_size(T, n, alg))
            n > nb && @test length(ws) >= bytes(n, nb)
            with, info = IB.potri!('L', copy(F), ws, alg)
            @test info == 0
            @test bits_equal(with, first(IB.potri!('L', copy(F), alg)))
            # Zero imaginary parts and zero elements keep their signs.
            for G in (T.(real.(tril(F))), Matrix{T}(Diagonal(F)))
                zeros_kept, info = IB.potri!('L', copy(G), ws, alg)
                @test info == 0
                @test bits_equal(zeros_kept, first(IB.potri!('L', copy(G), alg)))
            end
            # At order 65 of a real type only the copy uses the workspace,
            # that of the adjoint of the last block, of one element.
            n == 65 && T <: Real && @test any(!iszero, ws)
            # A matrix with strided columns keeps the product on the block.
            S = view(zeros(T, 2n, n), 1:2:(2n), :)
            copyto!(S, F)
            @test bits_equal(collect(first(IB.potri!('L', S, fill!(ws, 0), alg))), with)
            # A view of a larger matrix with columns of unit stride takes the
            # copies and leaves the elements around it.
            P = test_randn(rng, T, n + 5, n + 3)
            around = copy(P)
            V = view(P, 3:(n + 2), 2:(n + 1))
            copyto!(V, F)
            around[3:(n + 2), 2:(n + 1)] .= with
            IB.potri!('L', V, ws, alg)
            @test bits_equal(P, around)
            # The upper product takes no copy.
            U = Matrix(F')
            @test bits_equal(first(IB.potri!('U', copy(U), ws, alg)),
                             first(IB.potri!('U', copy(U), alg)))
        end
    end
end
