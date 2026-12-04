# Tests of `trsm!`: the order of the reference kernel against a column form
# written out in the test; the residual in higher precision and the solution
# against LinearAlgebra.BLAS for every side, triangle, flag and diagonal;
# the other triangle and a unit diagonal not read; layouts; quick paths and
# errors; allocation and the depth functions.

@testsetup module TrsmCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export trsm_operands, op_triangle, trsm_scalars, trsm_algorithms, trsm_ws!, SMALL_PACKED,
       ALIASED_BYSIZE
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))
function trsm_operands(rng, ::Type{T}, side, uplo, diag, m, n) where {T}
    A = triangular_matrix(rng, T, uplo, diag, side == 'L' ? m : n)
    return A, [triangular_normal(rng, T) for _ in 1:m, _ in 1:n]
end
function trsm_scalars(::Type{T}) where {T}
    R = real(T)
    s = Any[one(R), R(0.7), R(-1.9)]
    T <: Complex && push!(s, T(0.6 - 1.2im))
    return s
end
# Small tiles and blocks, so that small sizes take several blocks of rows and
# groups of columns, several diagonal blocks and partial micro-panels, and
# the default.
const SMALL_PACKED = IB.Packed{4,2,3,1}(12, 9, 10)
# Packed for an order of A times the largest power of two that divides the
# stride of B in bytes of at least 1024, and for orders above 32.
const ALIASED_BYSIZE =
    IB.BySize(IB.Unpacked{4,2,3,1}(), IB.Packed{4,2,3,1}(12, 32, 10),
              IB.PackThreshold(0, 0, 0, 0),
              IB.PackThreshold(0, 0, 0, 0), IB.PackThreshold(0, 0, 0, 0),
              IB.TrsmThreshold(IB.TRSM_NO_PACKING, 1024, IB.PackThreshold(0, 0, 0, 0)),
              IB.TrsmThreshold(IB.TRSM_NO_PACKING, 1024, IB.PackThreshold(0, 0, 0, 0)))
trsm_algorithms(::Type{T}) where {T} =
    (IB.Reference(), IB.Unpacked{4,2,3,1}(), IB.Unpacked{2,1,5,2}(), SMALL_PACKED,
     IB.Packed{2,1,5,2}(7, 5, 11),
     IB.BySize(IB.Unpacked{4,2,3,1}(), SMALL_PACKED, IB.PackThreshold(0, 0, 0, 0),
               IB.PackThreshold(0, 0, 0, 0), IB.PackThreshold(0, 0, 0, 0)),
     IB.BySize(IB.Unpacked{2,1,5,2}(), SMALL_PACKED, IB.PackThreshold(0, 0, 0, 0),
               IB.PackThreshold(0, 0, 0, 0), IB.PackThreshold(0, 0, 0, 0),
               IB.TrsmThreshold(IB.PackThreshold(0, 0, 0, 0)),
               IB.TrsmThreshold(IB.PackThreshold(0, 0, 0, 0))),
     ALIASED_BYSIZE,
     IB.Sided(IB.Unpacked{2,1,5,2}(), SMALL_PACKED), IB.Sided(SMALL_PACKED, IB.Reference()),
     IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)))
# A call with a workspace of the size the algorithm needs, filled with bytes
# that are not zero, as an uninitialized one can hold.
trsm_ws!(side, uplo, trans, diag, α, A, B, alg) =
    IB.trsm!(side, uplo, trans, diag, α, A, B,
             fill(0xff, IB.trsm_workspace_size(eltype(B), side, size(B)..., alg)), alg)

end

@testitem "trsm!: the reference order" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(150)
    # The column form: each solved unknown is subtracted from every later
    # element of its column (side 'L') or row (side 'R') with fma_dot_written.
    function column_form(side, uplo, trans, diag, α, A, B)
        X = isone(α) ? copy(B) : [scale_written(α, b) for b in B]
        M = op_triangle(identity, A, uplo, trans, diag)
        m, n = size(B)
        k = size(M, 1)
        lower = (uplo == 'L') == (trans == 'N')
        forward = (side == 'L') == lower
        order = forward ? (1:k) : (k:-1:1)
        for (s, q) in enumerate(order)
            later = order[(s + 1):end]
            if side == 'L'
                for j in 1:n
                    diag == 'N' && (X[q, j] = written_divide(X[q, j], M[q, q]))
                    for i in later
                        X[i, j] = fma_dot_written(X[i, j], -M[i, q], X[q, j])
                    end
                end
            else
                for i in 1:m
                    diag == 'N' && (X[i, q] = written_divide(X[i, q], M[q, q]))
                    for j in later
                        X[i, j] = fma_dot_written(X[i, j], -X[i, q], M[q, j])
                    end
                end
            end
        end
        return X
    end
    for T in (Float32, ComplexF64), side in ('L', 'R'), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('U', 'N'), (m, n) in ((1, 1), (6, 4), (3, 9))

        A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
        α = rand(rng, trsm_scalars(T))
        X = IB.trsm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
        @test bits_equal(X, column_form(side, uplo, trans, diag, α, A, B))
    end
    # Smith's division in both branches, against the written form.
    for (t, a) in ((1.0 + 2.0im, 3.0 - 0.5im), (1.0 + 2.0im, 0.25 + 4.0im),
                   (-3.0 - 1.0im, 2.0 + 2.0im), (5.0 + 0.0im, 0.0 + 1.0im))
        @test bits_equal(IB.divide(t, a), written_divide(t, a))
        @test abs(IB.divide(t, a) - t / a) <= 4 * eps() * abs(t / a)
    end
end

@testitem "trsm!: the bits of the reference kernel for every algorithm" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(153)
    # Every order of the triangle up to three blocks of the default tile and of
    # the small tiles, with other dimensions around the groups of columns and
    # the blocks of rows; on the left, every number of columns up to one group
    # of the default tile, whose last group takes a tile of its columns.
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in trsm_algorithms(T)[2:end],
        side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N')

        W = T <: Complex ? 32 ÷ sizeof(real(T)) : 64 ÷ sizeof(T)
        others = side == 'L' ? (1:6..., 9) : (1, 6, 9)
        for k in 0:(3 * max(W, 8) + 1), other in others
            m, n = side == 'L' ? (k, other) : (other, k)
            A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
            α = rand(rng, trsm_scalars(T))
            X = IB.trsm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
            @test bits_equal(trsm_ws!(side, uplo, trans, diag, α, A, copy(B), alg), X)
            # Without a workspace, the same bits, unless the algorithm of the
            # side needs one.
            side_alg = alg isa IB.Sided ? (side == 'L' ? alg.left : alg.right) : alg
            side_alg isa IB.Packed ||
                @test bits_equal(IB.trsm!(side, uplo, trans, diag, α, A, copy(B), alg), X)
        end
    end
    # Orders over several diagonal blocks of the small packed algorithms, with
    # B over several blocks of rows and columns.
    for T in (Float64, ComplexF32), alg in trsm_algorithms(T)[4:8], side in ('L', 'R'),
        uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
        (k, other) in ((27, 23), (40, 5), (19, 41))

        m, n = side == 'L' ? (k, other) : (other, k)
        A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
        α = rand(rng, trsm_scalars(T))
        X = IB.trsm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
        @test bits_equal(trsm_ws!(side, uplo, trans, diag, α, A, copy(B), alg), X)
    end
    # B of order 19 in a larger matrix, with columns 2^6 bytes (24 rows) and
    # 2^8 bytes (32 rows) times an odd number apart, which ALIASED_BYSIZE
    # packs, and 2^3 bytes (25 rows), which it does not; the rows below B are
    # not written.
    for T in (Float64, ComplexF32), side in ('L', 'R'), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), ld in (24, 25, 32)

        m, n = side == 'L' ? (19, 23) : (23, 19)
        A, B = trsm_operands(rng, T, side, uplo, 'N', m, n)
        X = IB.trsm!(side, uplo, trans, 'N', 1.0, A, copy(B), IB.Reference())
        Bp = fill(T(7), ld, n)
        Bp[1:m, :] = B
        trsm_ws!(side, uplo, trans, 'N', 1.0, A, view(Bp, 1:m, :), ALIASED_BYSIZE)
        @test bits_equal(Bp[1:m, :], X)
        @test all(==(T(7)), Bp[(m + 1):ld, :])
    end
    # Inf and NaN in A and B: the bits of the reference kernel, except for the
    # sign and payload of NaNs.
    for T in (Float64, ComplexF32), side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'C')
        A, B = trsm_operands(rng, T, side, uplo, 'N', 9, 7)
        for alg in (IB.default_algorithm(IB.trsm!, A, B), SMALL_PACKED)
            for Bx in exceptional_copies(B)
                X = IB.trsm!(side, uplo, trans, 'N', 1.0, A, copy(Bx), IB.Reference())
                @test bits_equal(trsm_ws!(side, uplo, trans, 'N', 1.0, A, copy(Bx), alg), X;
                                 nan_bits=false)
            end
            for Ax in exceptional_copies(A)
                X = IB.trsm!(side, uplo, trans, 'N', 1.0, Ax, copy(B), IB.Reference())
                @test bits_equal(trsm_ws!(side, uplo, trans, 'N', 1.0, Ax, copy(B), alg), X;
                                 nan_bits=false)
            end
        end
    end
end

@testitem "trsm!: accuracy" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(151)
    worst = WorstRatios()
    # The other algorithms give the bits of the reference kernel (above).
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in trsm_algorithms(T)[[1, end]]
        R = real(reference_type(T))
        for side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
            diag in ('U', 'N'),
            (k, other) in vcat([(0, 3), (1, 1), (2, 5), (5, 2), (9, 7), (17, 3)],
                               collect(zip(random_sizes(rng, 2, 1, 40),
                                           random_sizes(rng, 2, 1, 20))))

            m, n = side == 'L' ? (k, other) : (other, k)
            A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
            α = rand(rng, trsm_scalars(T))
            X = trsm_ws!(side, uplo, trans, diag, α, A, copy(B), alg)
            (m == 0 || n == 0) && continue
            # The residual α*B - op(A)*X in higher precision.
            M = op_triangle(to_reference, A, uplo, trans, diag)
            Xr, αB = to_reference(X), to_reference(α) .* to_reference(B)
            Res, S = side == 'L' ? (αB - M * Xr, abs.(M) * abs.(Xr) + abs.(αB)) :
                     (αB - Xr * M, abs.(Xr) * abs.(M) + abs.(αB))
            D = IB.rounding_depth(IB.trsm!, alg, T, k)
            μ = IB.underflow_weight(IB.trsm!, alg, T, α, k) + maximum(i -> abs(M[i, i]), 1:k)
            K = T <: Complex ? R(2) : one(R)
            bound = product_bound(S, D, K, μ, T)
            @test record!(worst, (T, side, alg), residual_ratio(Res, bound)) <= 1
            # The solution against BLAS: both residual bounds carried to the
            # solution by |op(A)⁻¹|.
            if T <: BLAS.BlasFloat
                L = BLAS.trsm!(side, uplo, trans, diag, T(α), A, copy(B))
                Lr = to_reference(L)
                SL = side == 'L' ? abs.(M) * abs.(Lr) + abs.(αB) : abs.(Lr) * abs.(M) + abs.(αB)
                library_residual = K * gamma_bound(library_solve_depth(T, k), T) .* SL
                RL = side == 'L' ? αB - M * Lr : αB - Lr * M
                @test record!(worst, (T, side, alg, :BLAS_residual),
                              residual_ratio(RL, library_residual)) <= 1
                both = K * gamma_bound(D, T) .* S .+ library_residual
                Minv = abs.(inv(M))
                tol = side == 'L' ? Minv * both : both * Minv
                @test record!(worst, (T, side, alg, :BLAS), error_ratio(X, Lr, tol)) <= 1
            end
        end
    end
    report(worst, "trsm!")
end

@testitem "trsm!: layouts, quick paths and errors" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(152)
    # Every layout of A and B gives the bits of the unit-stride call.
    for T in (Float64, ComplexF32), side in ('L', 'R'), uplo in ('U', 'L'),
        trans in ('N', 'C')

        A, B = trsm_operands(rng, T, side, uplo, 'N', 7, 5)
        α = rand(rng, trsm_scalars(T))
        X = IB.trsm!(side, uplo, trans, 'N', α, A, copy(B))
        As = matrix_variants(A)
        for (i, (_, Bv)) in enumerate(matrix_variants(B))
            Av = As[mod1(i + 1, length(As))][2]
            IB.trsm!(side, uplo, trans, 'N', α, Av, Bv)
            @test bits_equal(collect(Bv), X)
        end
    end
    # α == 0: B is zero without being read, and A is not read.
    B = IB.trsm!('L', 'U', 'N', 'N', 0.0, nan_filled(Float64, 3, 3), nan_filled(Float64, 3, 2))
    @test B == zeros(3, 2)
    @test size(IB.trsm!('R', 'L', 'T', 'U', 1.0, zeros(0, 0), zeros(4, 0))) == (4, 0)
    @test size(IB.trsm!('L', 'L', 'T', 'U', 1.0, zeros(0, 0), zeros(0, 4))) == (0, 4)
    # A real A for a complex B, and Float32 data with a Float64 A.
    A, B = trsm_operands(rng, Float64, 'L', 'L', 'N', 4, 3)
    Bc = complex.(B, 2 .* B)
    Xc = IB.trsm!('L', 'L', 'N', 'N', 1.0, A, copy(Bc))
    @test bits_equal(real.(Xc), IB.trsm!('L', 'L', 'N', 'N', 1.0, A, copy(B)))
    @test bits_equal(imag.(Xc), IB.trsm!('L', 'L', 'N', 'N', 1.0, A, 2 .* B))
    @test IB.trsm!('L', 'L', 'N', 'N', 1.0, A, Float32.(B)) ≈ Float32.(real.(Xc))
    # Entries of a narrow type are widened before they are conjugated: in
    # Complex{Int8}, conj(1 - 128im) overflows. Imaginary parts of -128 on and
    # off the diagonal give the bits of the widened matrix.
    Ai = Complex{Int8}[1-128im 0 0; -128im 2+3im 0; 5-128im -128im 1-128im]
    for side in ('L', 'R'), uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
        Au = uplo == 'L' ? Ai : permutedims(Ai)
        Bi = ComplexF64[1+2im 0; -3im 1; 4 2im]
        Bi = side == 'L' ? Bi : permutedims(Bi)
        @test bits_equal(IB.trsm!(side, uplo, trans, diag, 1.0, Au, copy(Bi)),
                         IB.trsm!(side, uplo, trans, diag, 1.0, ComplexF64.(Au), copy(Bi),
                                  IB.Reference()))
    end
    @test IB.trsm!('L', 'U', 'C', 'N', 1.0, Complex{Int8}[1-128im;;],
                   ComplexF64[1 + 128im;;]) == [1;;]
    # Lowercase flags.
    X = IB.trsm!('L', 'L', 'N', 'N', 1.0, A, copy(B))
    @test bits_equal(IB.trsm!('l', 'l', 'n', 'n', 1.0, A, copy(B)), X)
    # A zero on the diagonal divides by zero.
    Z = [1.0 NaN; 2.0 0.0]
    @test isinf(IB.trsm!('L', 'L', 'N', 'N', 1.0, Z, [1.0; 1.0;;])[2])
    # Errors.
    A, B = test_randn(rng, Float64, 3, 3), zeros(3, 2)
    @test_throws DimensionMismatch IB.trsm!('L', 'U', 'N', 'N', 1.0, test_randn(rng, Float64, 2, 2), B)
    @test_throws DimensionMismatch IB.trsm!('R', 'U', 'N', 'N', 1.0, A, B)
    @test_throws DimensionMismatch IB.trsm!('L', 'U', 'N', 'N', 1.0, test_randn(rng, Float64, 3, 2), B)
    @test_throws ArgumentError IB.trsm!('X', 'U', 'N', 'N', 1.0, A, B)
    @test_throws ArgumentError IB.trsm!('L', 'X', 'N', 'N', 1.0, A, B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'X', 'N', 1.0, A, B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'X', 1.0, A, B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0im, A, B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, test_randn(rng, ComplexF64, 3, 3), B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, [1 0; 0 1], [1 2; 3 4])
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, Real[1.0;;], zeros(1, 1))
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, A, B, IB.Vectorized{8,2}())
    # Packed requires a workspace; a short one raises an error before B is
    # written.
    packed = IB.Packed{8,1,6,1}(16, 16, 16)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, A, B, packed)
    bytes = IB.trsm_workspace_size(Float64, 'L', 3, 2, packed)
    @test bytes >= IB.gemm_workspace_size(Float64, 3, 2, 3, packed) > 0
    Bw = fill(2.0, 3, 2)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, A, Bw,
                                        zeros(UInt8, bytes - 1), packed)
    @test Bw == fill(2.0, 3, 2)
    @test_throws ArgumentError IB.trsm_workspace_size(Float64, 'X', 3, 2)
    @test_throws ArgumentError IB.trsm_workspace_size(Float64, 'L', -1, 2)
    # The default needs a workspace for large problems only.
    @test IB.trsm_workspace_size(Float64, 'L', 8, 8) == 0
    @test IB.trsm_workspace_size(Float64, 'L', 8, 8, IB.Unpacked{8,1,6,1}()) == 0
    @test IB.trsm_workspace_size(Float64, 'R', 64, 300) > 0
    @test IB.trsm_workspace_size(ComplexF64, 'L', 300, 300) ==
          IB.trsm_workspace_size(ComplexF64, 'L', 300, 300,
                                 IB.default_algorithm(IB.trsm!, zeros(ComplexF64, 0, 0),
                                                      zeros(ComplexF64, 0, 0)).left.packed)
    # The default runs one algorithm per side, with that side's workspace and
    # the thresholds of TRSM_THRESHOLDS.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test d isa IB.Sided{<:IB.BySize,<:IB.BySize}
        g = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
        l = d.left
        @test (l.unpacked, l.packed, l.a_columns, l.a_rows, l.both) ==
              (g.unpacked, g.packed, g.a_columns, g.a_rows, g.both)
        th = IB.type_entry(IB.TRSM_THRESHOLDS.default, T)
        @test (d.left.trsm, d.left.trsm_transposed) === th.left
        @test (d.right.trsm, d.right.trsm_transposed) === th.right
        @test Tuple(typeof(d.right.unpacked).parameters)[2:3] == (2, 3)
        for side in ('L', 'R'), (m, n) in ((300, 40), (40, 300), (8, 8), (256, 256))
            @test IB.trsm_workspace_size(T, side, m, n) ==
                  IB.trsm_workspace_size(T, side, m, n, side == 'L' ? d.left : d.right)
        end
    end
    # BySize packs from its threshold for the flag of op(A), with the rows and
    # columns of B and the order of A as k, by size or by the order times the
    # power of two of the stride of B in bytes; the five-argument constructor
    # takes TRSM_PACK_THRESHOLD for both.
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(64, 256, 512)
    z = IB.PackThreshold(0, 0, 0, 0)
    @test IB.BySize(U, P, z, z, z).trsm === IB.TrsmThreshold(IB.TRSM_PACK_THRESHOLD) ===
          IB.BySize(U, P, z, z, z).trsm_transposed
    @test IB.TrsmThreshold(z) ===
          IB.TrsmThreshold(z, typemax(Int), IB.TRSM_NO_PACKING, IB.TRSM_NO_PACKING)
    @test IB.TrsmThreshold(z, 2, z) === IB.TrsmThreshold(z, 2, z, IB.TRSM_NO_PACKING)
    @test_throws ArgumentError IB.TrsmThreshold(z, 0, z)
    t = IB.BySize(U, P, z, z, z,
                  IB.TrsmThreshold(IB.PackThreshold(192, 256, 192, 0), 2^18,
                                   IB.PackThreshold(0, 0, 64, 0)),
                  IB.TrsmThreshold(IB.TRSM_NO_PACKING))
    for left in (true, false)
        # By size only for a stride of 8 * 1001 bytes.
        @test IB.trsm_packs(t, Float64, left, false, 192, 256, 8 * 1001, true)
        for (m, n) in ((191, 256), (192, 255), (64, 255), (255, 64))
            @test IB.trsm_packs(t, Float64, left, false, m, n, 8 * 1001, true) ==
                  (m >= 192 && n >= 256 && (left ? m : n) >= 192)
        end
        # By stride from an order of 2^18 / 4096 = 64 for 4096 bytes, an odd
        # multiple of it, its negative and 0, of 128 for 2048 bytes, and of 64,
        # the order of aliased, for 2^16 bytes.
        for bytes in (4096, 3 * 4096, -4096, 0, 2048, 2^16), order in (63, 64, 127, 128)
            @test IB.trsm_packs(t, Float64, left, false, order, order, bytes, true) ==
                  (order >= (bytes == 2048 ? 128 : 64))
        end
    end
    @test !IB.trsm_packs(t, Float64, true, true, 256, 10^6, 0, true)
    @test !IB.trsm_packs(t, Float64, false, true, 10^6, 256, 0, true)
    @test IB.spans(1, 2^62, typemax(Int)) && IB.spans(1, 0, typemax(Int))
    @test !IB.spans(0, 0, 1) && !IB.spans(2^20, 1, 2^20 + 1)
    # Large orders pack on the left for B of a BLAS type that reaches the
    # threshold `large` for the flag of op(A), and on the right for B of at
    # least 32 rows and 1 MiB of a real type or 16384 elements of a complex
    # type. Explicit thresholds can also select narrow solves.
    disabled = IB.TrsmThreshold(IB.TRSM_NO_PACKING)
    narrow = IB.BySize(U, P, z, z, z, disabled, disabled)
    l, lt = IB.PackThreshold(512, 16, 0, 8 * 10^6), IB.PackThreshold(0, 12, 0, 0)
    @test IB.TrsmThreshold(z; large=l) ===
          IB.TrsmThreshold(z, typemax(Int), IB.TRSM_NO_PACKING, IB.TRSM_NO_PACKING; large=l)
    @test IB.TrsmThreshold(z, 2, z; large=l).large === l
    large = IB.BySize(U, P, z, z, z, IB.TrsmThreshold(IB.TRSM_NO_PACKING; large=l),
                      IB.TrsmThreshold(IB.TRSM_NO_PACKING; large=lt))
    for T in (Float32, Float64, ComplexF32, ComplexF64), transposed in (false, true)
        th = transposed ? lt : l
        for (m, n) in ((256, 4096), (257, 64), (511, 16), (512, 16), (1024, 12), (2048, 8),
                       (2048, 64))
            @test IB.trsm_packs(large, T, true, transposed, m, n, 8, true) ==
                  (m > 256 && IB.packs(th, m, n, m))
            @test !IB.trsm_packs(narrow, T, true, transposed, m, n, 8, true)
        end
    end
    @test !IB.trsm_packs(large, Float16, true, false, 2048, 64, 8, true)
    # The default thresholds, from TRSM_THRESHOLDS.
    f32, f64 = (IB.default_algorithm(IB.trsm!, T).left for T in (Float32, Float64))
    @test IB.trsm_packs(f32, Float32, true, false, 2048, 12, 8, true)
    @test !IB.trsm_packs(f32, Float32, true, false, 2048, 8, 8, true)
    @test !IB.trsm_packs(f32, Float32, true, false, 1024, 12, 8, true)
    @test IB.trsm_packs(f32, Float32, true, false, 512, 64, 8, true)
    @test !IB.trsm_packs(f32, Float32, true, false, 448, 192, 8, true)
    @test !IB.trsm_packs(f32, Float32, true, true, 512, 47, 8, true)
    @test IB.trsm_packs(f32, Float32, true, true, 512, 48, 8, true)
    @test !IB.trsm_packs(f32, Float32, true, true, 767, 32, 8, true)
    @test IB.trsm_packs(f32, Float32, true, true, 768, 32, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, false, 383, 256, 8, true)
    @test IB.trsm_packs(f64, Float64, true, false, 384, 256, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, false, 448, 64, 8, true)
    @test IB.trsm_packs(f64, Float64, true, false, 1536, 9, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, false, 1536, 8, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, false, 1280, 12, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, true, 512, 24, 8, true)
    @test IB.trsm_packs(f64, Float64, true, true, 768, 24, 8, true)
    @test IB.trsm_packs(f64, Float64, true, true, 64, 64, 8, true)
    @test !IB.trsm_packs(f64, Float64, true, true, 64, 63, 8, true)
    forced = IB.BySize(U, P, z, z, z, IB.TrsmThreshold(z), IB.TrsmThreshold(z))
    @test IB.trsm_packs(forced, Float64, true, true, 257, 1, 8, true)
    for k in (257, 600), n in 1:6
        @test IB.trsm_workspace_size(Float64, 'L', k, n, narrow) == 0
    end
    @test !IB.trsm_packs(t, Float64, false, false, 1, 257, 8, true)
    for (T, order, rows, elements) in ((Float64, 448, 128, 131072),
                                       (Float32, 384, 128, 131072),
                                       (ComplexF64, 320, 32, 16384),
                                       (ComplexF32, 384, 32, 32768))
        @test IB.TRSM_RIGHT_ORDER_ELEMENTS(T) == elements
        @test IB.trsm_right_order(T) == (order=order, rows=rows)
        m = max(rows, cld(elements, order))
        @test IB.trsm_packs(t, T, false, true, m, order, 8, true)
        @test !IB.trsm_packs(t, T, false, true, m, order - 1, 8, true)
        @test !IB.trsm_packs(t, T, false, true, m - 1, order, 8, true)
        @test !IB.trsm_packs(t, T, false, true, rows - 1, 2^20, 8, true)
    end
    @test !IB.trsm_packs(t, ComplexF64, false, true, 31, 2^20, 8, true)
    @test !IB.trsm_packs(t, Float64, true, true, 256, 10^6, 8, true)
    # The workspace covers both flags of op(A) and every stride of B.
    @test IB.trsm_workspace_size(ComplexF64, 'L', 192, 256, t) ==
          IB.trsm_workspace_size(ComplexF64, 'L', 192, 256, P)
    @test IB.trsm_workspace_size(Float64, 'R', 1, 64, t) ==
          IB.trsm_workspace_size(Float64, 'R', 1, 64, P)
    @test IB.trsm_workspace_size(Float64, 'L', 64, 1, t) > 0 ==
          IB.trsm_workspace_size(Float64, 'L', 63, 1, t)
    @test IB.trsm_workspace_size(ComplexF64, 'L', 63, 256, t) ==
          IB.trsm_workspace_size(Float64, 'R', 191, 63, t) == 0
    # Columns that do not all start at a multiple of 64 bytes pack from
    # `unaligned`, and need a workspace from it.
    u = IB.BySize(U, P, z, z, z, IB.TrsmThreshold(IB.TRSM_NO_PACKING),
                  IB.TrsmThreshold(IB.TRSM_NO_PACKING, typemax(Int), IB.TRSM_NO_PACKING,
                                   IB.PackThreshold(64, 32, 0, 0)))
    for left in (true, false), (m, n) in ((64, 32), (63, 32), (64, 31))
        @test IB.trsm_packs(u, Float64, left, true, m, n, 8 * 1001, false) == (m >= 64 && n >= 32)
        @test !IB.trsm_packs(u, Float64, left, true, m, n, 8 * 1001, true)
        @test !IB.trsm_packs(u, Float64, left, false, m, n, 8 * 1001, false)
    end
    @test IB.trsm_workspace_size(Float64, 'R', 64, 32, u) ==
          IB.trsm_workspace_size(Float64, 'R', 64, 32, P)
    # Columns of which one to six are within 16 bytes of a multiple of 4 KiB
    # apart pack from `near`, and need a workspace from it.
    for (bytes, near) in ((2040, true), (2056, true), (2048, false), (2032, false),
                          (4080, true), (4112, true), (4096, false), (1364, true),
                          (680, true), (8184, true), (2036, false), (1, false), (0, false),
                          (16, false), (64 * 33, false))
        @test IB.near_page_stride(bytes) == near
    end
    q = IB.BySize(U, P, z, z, z, IB.TrsmThreshold(IB.TRSM_NO_PACKING),
                  IB.TrsmThreshold(IB.TRSM_NO_PACKING; near=IB.PackThreshold(0, 0, 96, 0)))
    @test q.trsm_transposed.near === IB.PackThreshold(0, 0, 96, 0)
    for n in (95, 96), bytes in (2040, 2048)
        @test IB.trsm_packs(q, Float64, false, true, 255, n, bytes, false) ==
              (n == 96 && bytes == 2040)
        @test !IB.trsm_packs(q, Float64, false, false, 255, n, bytes, false)
    end
    @test IB.trsm_workspace_size(Float64, 'R', 255, 95, q) == 0
    @test IB.trsm_workspace_size(Float64, 'R', 255, 96, q) ==
          IB.trsm_workspace_size(Float64, 'R', 255, 96, P)
    # The default packs such a `B` on the right from order 96, or 64 in
    # single precision, and the `:avx512` profile from order 128 for
    # `op(A) = A`.
    for T in (Float32, Float64, ComplexF32, ComplexF64), transposed in (false, true)
        d = IB.trsm_side_algorithm(IB.default_trsm(T), Val(false))
        rows = 4080 ÷ sizeof(T)
        order = real(T) === Float32 ? 64 : 96
        @test IB.trsm_packs(d, T, false, transposed, rows, order, 4080, false)
        @test (transposed ? d.trsm_transposed : d.trsm).near ===
              IB.PackThreshold(0, 0, order, 0)
        w = IB.trsm_side_algorithm(IB.gemm_profile(T, :avx512).trsm, Val(false))
        @test w.trsm.near ===
              (T === ComplexF32 ? IB.TRSM_NO_PACKING : IB.PackThreshold(0, 0, 128, 0))
        @test w.trsm_transposed.near ===
              (T === Float32 ? IB.PackThreshold(0, 0, 128, 0) : IB.TRSM_NO_PACKING)
        left = IB.trsm_side_algorithm(IB.default_trsm(T), Val(true))
        @test left.trsm.near === IB.TRSM_NO_PACKING
    end
    @test IB.trsm_workspace_size(Float64, 'R', 63, 32, u) == 0
    # The stride of a call is that of the columns of B in bytes, and its columns
    # are aligned when their first element and their stride are multiples of
    # 64 bytes.
    Bv = view(zeros(ComplexF32, 512, 3), 1:100, :)
    @test IB.column_bytes(IB.UnitStride(), Bv) == 4096
    @test IB.column_bytes(IB.NonUnitStride(), Bv) == 1
    for ld in (1024, 1001)
        X = zeros(Float64, ld, 3)
        o = Int(-UInt(IB.first_address(X)) % 64) ÷ 8
        @test IB.columns_aligned(IB.UnitStride(), view(X, (o + 1):(o + 100), :)) ==
              (ld == 1024)
        @test !IB.columns_aligned(IB.UnitStride(), view(X, (o + 2):(o + 100), :))
        @test IB.columns_aligned(IB.NonUnitStride(), view(X, (o + 2):(o + 100), :))
    end
    # Sided rejects an algorithm type that trsm! does not accept when it is
    # built. An algorithm that the element type excludes raises an error for
    # its side only, also inside a Sided algorithm of a side.
    for other in (IB.Vectorized{8,4}(), IB.Blocked(8, IB.Reference(), IB.Reference()),
                  IB.Widened{Float64}(IB.Vectorized{8,4}()))
        @test_throws ArgumentError("Sided: trsm! does not accept the algorithm " *
                                   string(nameof(typeof(other)))) IB.Sided(other, IB.Reference())
        @test_throws ArgumentError IB.Sided(IB.Reference(), other)
    end
    bad = IB.Sided(IB.Packed{8,1,6,1}(16, 16, 16), IB.Reference())
    Ab, Bb = BigFloat.(A), BigFloat.(B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, Ab, copy(Bb), bad)
    @test IB.trsm!('R', 'U', 'N', 'N', 1, BigFloat.(test_randn(rng, Float64, 2, 2) + 4I), copy(Bb),
                   bad) isa Matrix
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, Ab, copy(Bb),
                                        IB.Sided(bad, IB.Reference()))
    # A Sided algorithm of a side runs its algorithm for that side, with its
    # workspace.
    U = Matrix(UpperTriangular(test_randn(rng, Float64, 300, 300) ./ 300)) + I
    Bl, Br = test_randn(rng, Float64, 300, 40), test_randn(rng, Float64, 40, 300)
    d = IB.default_algorithm(IB.trsm!, U, Bl)
    for nested in (IB.Sided(d, IB.Reference()), IB.Sided(IB.Reference(), d),
                   IB.Sided(IB.Sided(d, d), IB.Sided(d, d)))
        wl = zeros(UInt8, IB.trsm_workspace_size(Float64, 'L', 300, 40, nested))
        wr = zeros(UInt8, IB.trsm_workspace_size(Float64, 'R', 40, 300, nested))
        @test bits_equal(IB.trsm!('L', 'U', 'N', 'N', 1.0, U, copy(Bl), nested),
                         IB.trsm!('L', 'U', 'N', 'N', 1.0, U, copy(Bl)))
        @test bits_equal(IB.trsm!('L', 'U', 'N', 'N', 1.0, U, copy(Bl), wl, nested),
                         IB.trsm!('L', 'U', 'N', 'N', 1.0, U, copy(Bl)))
        @test bits_equal(IB.trsm!('R', 'U', 'T', 'N', 1.0, U, copy(Br), wr, nested),
                         IB.trsm!('R', 'U', 'T', 'N', 1.0, U, copy(Br)))
    end
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1.0, A, Float32.(B),
                                        IB.Unpacked{8,1,6,1}())
end

@testitem "trsm!: row-block parameters share solve arithmetic" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(913)
    for T in (Float32, Float64, ComplexF32, ComplexF64), side in ('L', 'R'),
        uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
        (m, n) in ((0, 0), (5, 7), (25, 11))
        A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
        alpha = T <: Complex ? T(0.5 + 0.25im) : T(0.75)
        expected = IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), IB.Reference())
        for kb in (1, 2, 4), strided in (false, true), workspace in (false, true)
            output = if strided
                parent = zeros(T, 2m, n)
                view(parent, 1:2:2m, :)
            else
                similar(B)
            end
            copyto!(output, B)
            alg = IB.Unpacked{4,2,3,1,kb}()
            if workspace
                IB.trsm!(side, uplo, trans, diag, alpha, A, output, UInt8[], alg)
            else
                IB.trsm!(side, uplo, trans, diag, alpha, A, output, alg)
            end
            @test bits_equal(output, expected)
        end
    end
end

@testitem "trsm!: allocation and depth" tags = [:structured, :allocation] setup = [Level3AllocationCases] begin
    const IB = InnerBLAS
    check_trsm_allocations(DEFAULT_ALLOCATION_TYPES)
    @test IB.rounding_depth(IB.trsm!, IB.Reference(), Float64, 0) == 0
    @test IB.rounding_depth(IB.trsm!, IB.Reference(), Float64, 7) == 8
    @test IB.rounding_depth(IB.trsm!, IB.Reference(), ComplexF64, 7) == 18
    @test IB.underflow_weight(IB.trsm!, IB.Reference(), Float64, 0.5, 7) == 7
    @test IB.underflow_weight(IB.trsm!, IB.Reference(), ComplexF64, 0.5, 7) >= sqrt(2) * 14
    @test_throws ArgumentError IB.rounding_depth(IB.trsm!, IB.Reference(), Float64, -1)
    @test_throws ArgumentError IB.underflow_weight(IB.trsm!, IB.Reference(), Float64, 1.0im, 3)
end

@testitem "trsm!: Float64 and ComplexF32 allocation checks" tags = [:sweep, :structured, :allocation] setup = [Level3AllocationCases] begin
    check_trsm_allocations(SWEEP_ALLOCATION_TYPES)
end

@testitem "trsm!: packed remainder groups preserve panel strides" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(932)
    alg = IB.Packed{4,1,6,1}(9, 5, 13)
    for T in (Float32, Float64, ComplexF32, ComplexF64), side in ('L', 'R'),
        uplo in ('L', 'U'), flag in ('N', 'T', 'C'), diag in ('N', 'U'),
        k in (16, 17), other in 0:19
        m, n = side == 'L' ? (k, other) : (other, k)
        A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
        alpha = T <: Complex ? T(0.6, -0.2) : T(0.7)
        expected = IB.trsm!(side, uplo, flag, diag, alpha, A, copy(B), IB.Reference())
        bytes = IB.trsm_workspace_size(T, side, m, n, alg)
        owner = fill(0xa5, bytes + 16)
        ws = view(owner, 9:(bytes + 8))
        IB.trsm!(side, uplo, flag, diag, alpha, A, B, ws, alg)
        @test bits_equal(B, expected)
        @test all(==(0xa5), view(owner, 1:8)) &&
              all(==(0xa5), view(owner, (bytes + 9):(bytes + 16)))
    end
end

@testitem "trsm!: narrow left solves use empty workspace" tags = [:structured] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), flag in ('N', 'T', 'C')
        A = zeros(T, 257, 257)
        for i in 1:257; A[i,i] = T(2); end
        B = fill(T(0.5), 257, 4)
        alg = IB.default_algorithm(IB.trsm!, A, B)
        @test IB.trsm_workspace_size(T, 'L', 257, 4, alg) == 0
        expected = IB.trsm!('L', 'L', flag, 'N', one(real(T)), A, copy(B), IB.Reference())
        @test bits_equal(IB.trsm!('L', 'L', flag, 'N', one(real(T)), A, B, UInt8[], alg), expected)
    end
end

@testitem "trsm!: right remainder groups follow substitution order" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(936)
    alg = IB.Unpacked{4,2,6,1}()
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('L', 'U'),
        flag in ('N', 'T', 'C'), diag in ('N', 'U'), m in 0:25, n in 0:19
        A, B = trsm_operands(rng, T, 'R', uplo, diag, m, n)
        alpha = T <: Complex ? T(0.6, -0.2) : T(0.7)
        expected = IB.trsm!('R', uplo, flag, diag, alpha, A, copy(B), IB.Reference())
        @test bits_equal(IB.trsm!('R', uplo, flag, diag, alpha, A, B, alg), expected)
    end
end

@testitem "trsm!: partial row blocks take the tile of fewer vectors" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4417)
    # A last block of at most (R - 1) W rows is solved by the tile of R - 1
    # vectors; every number of rows up to three blocks of the default right
    # tile and of the small packed tile, with signed zeros in B, gives the
    # bits of the reference.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_trsm(T).right.unpacked
        RW = typeof(d).parameters[1] * typeof(d).parameters[2]
        for (alg, ms) in ((IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)),
                           0:(3RW + 1)), (SMALL_PACKED, 0:25)),
            uplo in ('L', 'U'), flag in ('N', 'T', 'C'), diag in ('N', 'U'), m in ms

            n = rand(rng, (3, 7, 13))
            A, B = trsm_operands(rng, T, 'R', uplo, diag, m, n)
            m > 0 && (B[rand(rng, 1:m), :] .= -zero(T))
            alpha = T <: Complex ? T(0.6, -0.2) : T(0.7)
            expected = IB.trsm!('R', uplo, flag, diag, alpha, A, copy(B), IB.Reference())
            @test bits_equal(trsm_ws!('R', uplo, flag, diag, alpha, A, copy(B), alg), expected)
            alg isa IB.Packed ||
                @test bits_equal(IB.trsm!('R', uplo, flag, diag, alpha, A, B, alg), expected)
        end
    end
end

@testitem "trsm!: left blocks of few rows take narrower tiles" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5129)
    # A block of at most half or a quarter of the rows of the left tile is
    # solved by a tile of that width in the full groups of columns; every
    # order up to three blocks of the default and of a custom tile, with
    # full and partial groups, gives the bits of the reference.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_trsm(T).left.unpacked
        W = typeof(d).parameters[1]
        for (alg, ks) in ((IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)),
                           0:(3W + 1)), (IB.Unpacked{8,1,3,1}(), 0:25)),
            uplo in ('L', 'U'), flag in ('N', 'T', 'C'), diag in ('N', 'U'), m in ks

            n = rand(rng, (2, 6, 7, 13))
            A, B = trsm_operands(rng, T, 'L', uplo, diag, m, n)
            m > 0 && (B[rand(rng, 1:m), :] .= -zero(T))
            alpha = T <: Complex ? T(0.6, -0.2) : T(0.7)
            expected = IB.trsm!('L', uplo, flag, diag, alpha, A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('L', uplo, flag, diag, alpha, A, B, alg), expected)
        end
    end
end

@testitem "trsm!: Packed workspace" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    const IB = InnerBLAS
    alg = IB.Packed{8,2,6,1}(20, 10, 14)
    # The blocks of gemm! for an m × n product with the order of A as inner
    # dimension: min(mc, m) rows rounded up to 16 by kb = min(kc, k) steps and
    # kb steps by min(nc, n) columns rounded up to 6, with 63 bytes of slack
    # each; then the copy of the diagonal blocks, kb columns with a leading
    # dimension of 8*cld(rows, 8) + 8 elements for rows = kb on the left and
    # rows = min(mc, m) on the right, with 63 bytes of slack.
    @test IB.trsm_workspace_size(Float64, 'L', 50, 40, alg) ==
          (32 * 10 + 10 * 18) * 8 + 126 + (16 + 8) * 10 * 8 + 63
    @test IB.trsm_workspace_size(Float64, 'R', 50, 40, alg) ==
          (32 * 10 + 10 * 18) * 8 + 126 + (24 + 8) * 10 * 8 + 63
    @test IB.trsm_workspace_size(Float32, 'R', 50, 40, alg) ==
          (32 * 10 + 10 * 18) * 4 + 126 + (24 + 8) * 10 * 4 + 63
    @test IB.trsm_workspace_size(Float64, 'L', 5, 4, alg) ==
          (16 * 5 + 5 * 6) * 8 + 126 + (8 + 8) * 5 * 8 + 63
    @test IB.trsm_workspace_size(Float64, 'R', 5, 4, alg) ==
          (16 * 4 + 4 * 6) * 8 + 126 + (8 + 8) * 4 * 8 + 63
    @test IB.trsm_workspace_size(Float32, 'L', 0, 0, alg) == 126 + 63
    @test IB.trsm_workspace_size(Float64, 'L', 50, 40, alg) ==
          IB.gemm_workspace_size(Float64, 50, 40, 50, alg) + 240 * 8 + 63
    @test IB.trsm_workspace_size(Float64, 'R', 50, 40, alg) ==
          IB.gemm_workspace_size(Float64, 50, 40, 40, alg) + 320 * 8 + 63
    # Other algorithms need none, and Sided takes the algorithm of the side.
    @test IB.trsm_workspace_size(Float64, 'L', 50, 40, IB.Reference()) == 0
    @test IB.trsm_workspace_size(Float64, 'R', 50, 40, IB.Unpacked{8,2,6,1}()) == 0
    sided = IB.Sided(alg, IB.Reference())
    @test IB.trsm_workspace_size(Float64, 'L', 50, 40, sided) ==
          IB.trsm_workspace_size(Float64, 'L', 50, 40, alg)
    @test IB.trsm_workspace_size(Float64, 'R', 50, 40, sided) == 0
    for (side, m, n) in (('L', -1, 1), ('R', 1, -1), ('L', 1, -1))
        @test_throws ArgumentError IB.trsm_workspace_size(Float64, side, m, n, alg)
    end
    @test_throws ArgumentError IB.trsm_workspace_size(Float64, 'X', 1, 1, alg)
end

@testitem "trsm!: a strided A on the left packs with a workspace of the packed blocks" tags = [:structured] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2612)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (9, 4), (40, 23)),
        uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
        P = test_randn(rng, T, 2m, 2m) + 4m * I
        A = view(P, 1:2:(2m), 1:2:(2m))
        B = test_randn(rng, T, m, n)
        alg = IB.default_algorithm(IB.trsm!, A, B)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, alg.left.packed))
        expected = IB.trsm!('L', uplo, trans, diag, T(0.75), A, copy(B), IB.Reference())
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.75), A, copy(B), ws), expected)
    end
end

@testitem "trsm!: a strided A on the right takes the tiles by its strides" tags = [:structured] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2613)
    # Row strides 2 and -2, without a workspace, with one, which packs from
    # an order of A above kc, and with the explicit Unpacked and Packed.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n) in ((1, 1), (9, 4), (40, 23), (64, 300)), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('N', 'U')

        A0 = test_randn(rng, T, n, n) ./ n + 2I
        B = test_randn(rng, T, m, n)
        alg = IB.default_algorithm(IB.trsm!, A0, B)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n, alg.right.packed))
        for rows in (1:2:(2n), (2n - 1):-2:1)
            A = copyto!(view(zeros(T, 2n, n), rows, :), A0)
            expected = IB.trsm!('R', uplo, trans, diag, T(0.75), A, copy(B), IB.Reference())
            for call in (X -> IB.trsm!('R', uplo, trans, diag, T(0.75), A, X),
                         X -> IB.trsm!('R', uplo, trans, diag, T(0.75), A, X, ws),
                         X -> IB.trsm!('R', uplo, trans, diag, T(0.75), A, X,
                                       alg.right.unpacked),
                         X -> IB.trsm!('R', uplo, trans, diag, T(0.75), A, X, ws,
                                       alg.right.packed))
                @test bits_equal(call(copy(B)), expected)
            end
        end
    end
end

@testitem "trsm!: a strided B takes the tiles by its strides" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2614)
    # Rows 2 and -2 elements apart, and rows 3 and columns 2 elements apart,
    # on both sides, without a workspace, with one, which packs from an order
    # of A above kc, and with the explicit Unpacked and Packed.
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        (m, n) in ((1, 1), (1, 5), (6, 1), (9, 4), (40, 23), (300, 70), (70, 300)),
        side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U')

        k = side == 'L' ? m : n
        A = test_randn(rng, T, k, k) ./ k + 2I
        B0 = test_randn(rng, T, m, n)
        alg = IB.default_algorithm(IB.trsm!, A, B0)
        sided = side == 'L' ? alg.left : alg.right
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, sided.packed))
        expected = IB.trsm!(side, uplo, trans, diag, T(0.75), A, copy(B0), IB.Reference())
        for strided in (X -> view(X, 1:2:(2m), 1:n), X -> view(X, (2m - 1):-2:1, 1:n),
                        X -> view(X, 1:3:(3m), 1:2:(2n)))
            for call in (X -> IB.trsm!(side, uplo, trans, diag, T(0.75), A, X),
                         X -> IB.trsm!(side, uplo, trans, diag, T(0.75), A, X, ws),
                         X -> IB.trsm!(side, uplo, trans, diag, T(0.75), A, X,
                                       sided.unpacked),
                         X -> IB.trsm!(side, uplo, trans, diag, T(0.75), A, X, ws,
                                       sided.packed))
                B = copyto!(strided(zeros(T, 3m, 2n)), B0)
                @test bits_equal(call(B), expected)
            end
        end
    end
end

@testitem "trsm!: left remainder columns take the column form" tags = [:structured] setup = [TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    for T in (Float32, Float64, ComplexF32, ComplexF64), m in (0, 1, 5, 17, 33, 97, 130, 257),
        n in (6, 7, 8, 9, 10, 11, 13, 19), uplo in ('L', 'U'), flag in ('N', 'T'),
        diag in ('N', 'U')
        A, B = trsm_operands(rng, T, 'L', uplo, diag, m, n)
        for alpha in (one(real(T)), real(T)(0.7)),
            alg in (IB.default_algorithm(IB.trsm!, A, B), IB.Unpacked{4,1,6,1}())
            expected = IB.trsm!('L', uplo, flag, diag, alpha, A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('L', uplo, flag, diag, alpha, A, copy(B), alg), expected)
        end
    end
    # Below TRSM_REMAINDER_ORDER only one column of a non-unit diagonal and,
    # for a complex type, more columns of a non-unit diagonal or one column
    # of a unit diagonal take the column form.
    @test IB.TRSM_REMAINDER_ORDER == 64
    rc(T, W, unit, m, n) = IB.remainder_columns(Val(W), Val(6), IB.TrsmFlags(Val(true), true, unit),
                                                IB.NoTrans(), T, m, n)
    @test rc(Float64, 8, false, 8, 7) == 1
    @test rc(Float64, 8, true, 63, 7) == 0
    @test rc(Float64, 8, true, 64, 7) == 1
    @test rc(Float64, 8, false, 63, 8) == 0
    @test rc(Float64, 8, false, 64, 8) == 2
    @test rc(Float64, 8, true, 64, 8) == 2
    @test rc(ComplexF64, 4, false, 8, 8) == 2
    @test rc(ComplexF64, 4, true, 63, 8) == 0
    @test rc(ComplexF64, 4, true, 64, 9) == 3
    @test rc(ComplexF64, 4, true, 8, 7) == 1
    @test rc(Float32, 16, false, 2, 7) == 1
    @test rc(Float64, 8, false, 8, 6) == 0
    # The orders of the column form for three and four Float64 columns.
    for (m, n) in ((321, 9), (449, 10)), uplo in ('L', 'U')
        A, B = trsm_operands(rng, Float64, 'L', uplo, 'N', m, n)
        expected = IB.trsm!('L', uplo, 'N', 'N', 0.7, A, copy(B), IB.Reference())
        @test bits_equal(IB.trsm!('L', uplo, 'N', 'N', 0.7, A, copy(B)), expected)
    end
end

@testitem "trsm!: complex right tiles hold their rows in one wide vector" tags = [:structured] setup = [TestUtils,
                                                                                   TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261106)
    @test IB.TRSM_RIGHT_WIDE_ORDER == 48
    for T in (ComplexF32, ComplexF64), m in (1, 7, 8, 9, 17), n in (2, 3, 4, 46, 47, 48, 49, 64),
        uplo in ('L', 'U'), flag in ('N', 'T', 'C'), diag in ('N', 'U')
        A, B = trsm_operands(rng, T, 'R', uplo, diag, m, n)
        W = 32 ÷ sizeof(real(T))
        for alpha in (one(real(T)), T(0.6, -0.2)),
            alg in (IB.default_algorithm(IB.trsm!, A, B), IB.Unpacked{W,2,3,1}(),
                    IB.Unpacked{W,2,2,1}())
            expected = IB.trsm!('R', uplo, flag, diag, alpha, A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('R', uplo, flag, diag, alpha, A, copy(B), alg), expected)
        end
    end
    # The packed default of the complex types holds the rows in one vector.
    for T in (ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test d.right.packed isa IB.Packed{64 ÷ sizeof(real(T)),1,3,1}
        @test d.right.unpacked isa IB.Unpacked{32 ÷ sizeof(real(T)),2,3,1}
        for (m, n) in ((260, 64), (40, 300)), uplo in ('L', 'U'), flag in ('N', 'C')
            A, B = trsm_operands(rng, T, 'R', uplo, 'N', m, n)
            expected = IB.trsm!('R', uplo, flag, 'N', 0.7, A, copy(B), IB.Reference())
            @test bits_equal(trsm_ws!('R', uplo, flag, 'N', 0.7, A, copy(B), d.right.packed),
                             expected)
            @test bits_equal(trsm_ws!('R', uplo, flag, 'N', 0.7, A, copy(B), d), expected)
        end
    end
end

@testitem "trsm!: the AVX-512 profile packs ComplexF32 transposed left solves" tags = [:structured] setup = [
    TestUtils, TrsmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261107)
    left = IB.gemm_profile(ComplexF32, :avx512).trsm.left
    # With op(A) transposed: from order 48 with 160 columns, and from order
    # 384 with 96 columns and a work m²n of 18e6.
    for (m, n, packs) in ((384, 128, true), (384, 123, true), (384, 122, false),
                          (383, 128, false), (48, 160, true), (47, 160, false),
                          (48, 159, false), (600, 300, true))
        @test IB.trsm_packs(left, ComplexF32, true, true, m, n, 0, true) == packs
    end
    # With op(A) = A: from order 384 with 64 columns.
    @test IB.trsm_packs(left, ComplexF32, true, false, 384, 64, 0, true)
    @test !IB.trsm_packs(left, ComplexF32, true, false, 383, 64, 0, true)
    @test !IB.trsm_packs(left, ComplexF32, true, false, 384, 63, 0, true)
    A, B = trsm_operands(rng, ComplexF32, 'L', 'U', 'N', 384, 128)
    for flag in ('T', 'C')
        expected = IB.trsm!('L', 'U', flag, 'N', 0.7, A, copy(B), IB.Reference())
        @test bits_equal(trsm_ws!('L', 'U', flag, 'N', 0.7, A, copy(B), left), expected)
    end
end
