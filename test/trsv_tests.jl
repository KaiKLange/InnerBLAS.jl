# Tests of `trsv!` and `trmv!`: the orders of the reference kernels against
# forms written out in the test and against `trsm!`; the bits of the reference
# kernels for every algorithm, size, flag and the column forms; accuracy in
# higher precision and against LinearAlgebra.BLAS; the other triangle and a
# unit diagonal not read; layouts, errors, allocation and the depth functions.

@testsetup module TriangularCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export triangular_operands, triangular_algorithms, op_dense, trmv_dots
export symmetric_matrix, op_symmetric
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))
function triangular_operands(rng, ::Type{T}, uplo, diag, n) where {T}
    A = triangular_matrix(rng, T, uplo, diag, n)
    return A, [triangular_normal(rng, T) for _ in 1:n]
end
op_dense(to, A, uplo, trans, diag) = op_triangle(to, A, uplo, trans, diag)
# trmv! with op(A) transposed as Vectorized{W} documents it: for each element,
# the inner product of the off-diagonal part of its row of op(A) with x in W
# lanes from the first column of the part, the lanes summed by halves, the
# elements after the last full vector added from zero, the sum of the two,
# and then the term of the diagonal; written out with fma_dot_written.
function trmv_dots(W, uplo, trans, diag, A, x, fma_dot_written)
    M = op_dense(identity, A, uplo, trans, diag)
    n = length(x)
    lower = (uplo == 'L') == (trans == 'N')
    halves(v) = length(v) == 1 ? v[1] : halves(v[1:(end ÷ 2)] .+ v[(end ÷ 2 + 1):end])
    return map(1:n) do i
        f, m = lower ? (1, i - 1) : (i + 1, n - i)
        lanes = fill(zero(eltype(x)), W)
        for k in 0:(m ÷ W - 1), l in 1:W
            p = f + k * W + l - 1
            lanes[l] = fma_dot_written(lanes[l], M[i, p], x[p])
        end
        t = zero(eltype(x))
        for p in (f + (m ÷ W) * W):(f + m - 1)
            t = fma_dot_written(t, M[i, p], x[p])
        end
        d = diag == 'U' ? one(real(eltype(x))) : M[i, i]
        return fma_dot_written(halves(lanes) + t, d, x[i])
    end
end
# The default, and small vectors and blocks so that small sizes take several
# blocks; Vectorized{4,3} has groups of 3 columns in the column forms.
triangular_algorithms(::Type{T}) where {T} =
    (IB.default_algorithm(IB.trsv!, zeros(T, 0, 0), zeros(T, 0)), IB.Vectorized{4,2}(),
     IB.Vectorized{2,3}(), IB.Vectorized{4,3}())
end

@testitem "trsv!, trmv!: the reference orders" tags = [:other] setup = [TestUtils, TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(170)
    # trmv! by columns, as the reference BLAS: each column adds its products to
    # the elements away from the diagonal, after the diagonal term of each
    # element, from the diagonal outward.
    function trmv_columns(uplo, trans, diag, A, x)
        M = op_dense(identity, A, uplo, trans, diag)
        n = length(x)
        lower = (uplo == 'L') == (trans == 'N')
        y = [fma_dot_written(zero(eltype(x)), M[i, i], x[i]) for i in 1:n]
        for d in 1:(n - 1), i in 1:n
            p = lower ? i - d : i + d
            1 <= p <= n && (y[i] = fma_dot_written(y[i], M[i, p], x[p]))
        end
        return y
    end
    for T in (Float32, ComplexF64), uplo in ('U', 'L'), trans in ('N', 'T', 'C'),
        diag in ('U', 'N'), n in (1, 2, 5, 9)

        A, x = triangular_operands(rng, T, uplo, diag, n)
        # trsv! is trsm! with one column.
        X = IB.trsv!(uplo, trans, diag, A, copy(x), IB.Reference())
        Y = IB.trsm!('L', uplo, trans, diag, 1.0, A, reshape(copy(x), n, 1), IB.Reference())
        @test bits_equal(X, vec(Y))
        @test bits_equal(IB.trmv!(uplo, trans, diag, A, copy(x), IB.Reference()),
                         trmv_columns(uplo, trans, diag, A, x))
    end
end

@testitem "trsv!, trmv!: the bits of the reference kernels" tags = [:other] setup = [TestUtils, TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(171)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in triangular_algorithms(T),
        uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N')

        # Small groups and tails, then long columns in matrices near 1 MiB.
        # Triangular kernels do not use a size-dependent algorithm switch.
        W = IB.default_width(T)
        large = 2^20 ÷ sizeof(T)
        for n in [0:(3 * 4 * W + 1); isqrt(large) + 1; isqrt(large) + 6]
            alg isa IB.Vectorized{4,2} && n > 3 * 4 * W + 1 && continue
            A, x = triangular_operands(rng, T, uplo, diag, n)
            @test bits_equal(IB.trsv!(uplo, trans, diag, A, copy(x), alg),
                             IB.trsv!(uplo, trans, diag, A, copy(x), IB.Reference()))
            # trmv! with op(A) transposed: the inner products in lanes.
            expected = trans == 'N' ? IB.trmv!(uplo, trans, diag, A, copy(x), IB.Reference()) :
                       trmv_dots(typeof(alg).parameters[1], uplo, trans, diag, A, x,
                                 fma_dot_written)
            @test bits_equal(IB.trmv!(uplo, trans, diag, A, copy(x), alg), expected)
        end
    end
    # Inf and NaN in A and x: the bits of the reference kernels, except for the
    # sign and payload of NaNs.
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('U', 'N')
        A, x = triangular_operands(rng, T, uplo, diag, 37)
        W = IB.default_width(T)
        for f in (IB.trsv!, IB.trmv!)
            d = IB.default_algorithm(f, T)
            # trmv! with op(A) transposed: the inner products in lanes.
            expected(B, y) = f === IB.trmv! && trans != 'N' ?
                             trmv_dots(W, uplo, trans, diag, B, y, fma_dot_written) :
                             f(uplo, trans, diag, B, copy(y), IB.Reference())
            for xx in exceptional_copies(x)
                @test bits_equal(f(uplo, trans, diag, A, copy(xx), d), expected(A, xx);
                                 nan_bits=false)
            end
            for Ax in exceptional_copies(A)
                @test bits_equal(f(uplo, trans, diag, Ax, copy(x), d), expected(Ax, x);
                                 nan_bits=false)
            end
        end
    end
end

@testitem "trsv!, trmv!: accuracy" tags = [:other] setup = [TestUtils, TriangularCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(172)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('U', 'N'), n in (1, 2, 7, 33, 100)

        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        A, x = triangular_operands(rng, T, uplo, diag, n)
        M = op_dense(to_reference, A, uplo, trans, diag)
        xr = to_reference(x)
        # trsv!: the residual x - op(A)*y in higher precision, as for trsm!.
        y = IB.trsv!(uplo, trans, diag, A, copy(x))
        yr = to_reference(y)
        S = abs.(M) * abs.(yr) + abs.(xr)
        D = IB.rounding_depth(IB.trsv!, IB.Reference(), T, n)
        μ = IB.underflow_weight(IB.trsv!, IB.Reference(), T, n) + maximum(i -> abs(M[i, i]), 1:n)
        bound = product_bound(S, D, K, μ, T)
        @test record!(worst, (T, :trsv), residual_ratio(xr - M * yr, bound)) <= 1
        L = BLAS.trsv!(uplo, trans, diag, A, copy(x))
        Lr = to_reference(L)
        SL = abs.(M) * abs.(Lr) + abs.(xr)
        library_residual = K * gamma_bound(library_solve_depth(T, n), T) .* SL
        @test record!(worst, (T, :trsv, :BLAS_residual),
                      residual_ratio(xr - M * Lr, library_residual)) <= 1
        tol = abs.(inv(M)) * (K * gamma_bound(D, T) .* S .+ library_residual)
        @test record!(worst, (T, :trsv, :BLAS), error_ratio(y, Lr, tol)) <= 1
        # trmv!: the product, against the exact one and BLAS.
        z = IB.trmv!(uplo, trans, diag, A, copy(x))
        exact = M * xr
        Sz = abs.(M) * abs.(xr)
        Dz = IB.rounding_depth(IB.trmv!, IB.default_algorithm(IB.trmv!, A, x), T, n)
        μz = IB.underflow_weight(IB.trmv!, IB.Reference(), T, n)
        @test record!(worst, (T, :trmv),
                      error_ratio(z, exact, product_bound(Sz, Dz, K, μz, T))) <= 1
        Z = BLAS.trmv!(uplo, trans, diag, A, copy(x))
        @test record!(worst, (T, :trmv, :BLAS),
                      error_ratio(z, to_reference(Z), library_bound(Sz, Dz, n, T))) <= 1
    end
    report(worst, "trsv!, trmv!")
end

@testitem "trsv!, trmv!: layouts, quick paths and errors" tags = [:other] setup = [TestUtils, TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(173)
    # Every layout of A and x gives the bits of the unit-stride call.
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!)
        d = IB.default_algorithm(f, T)
        W, U = typeof(d).parameters
        for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
            n in (0, 3, 2W + 5, 3U * W + 1)
            A, x = triangular_operands(rng, T, uplo, diag, n)
            y = f(uplo, trans, diag, A, copy(x), d)
            As = matrix_variants(A)
            for (i, (_, xv)) in enumerate(vector_variants(x))
                Av = As[mod1(i, length(As))][2]
                f(uplo, trans, diag, Av, xv, d)
                @test bits_equal(collect(xv), y)
            end
            # A strided and a reversed x with a contiguous A: the vectorized
            # kernels read x by its stride.
            for (name, xv) in vector_variants(x)
                name in ("stride 2", "reversed") || continue
                f(uplo, trans, diag, A, xv, d)
                @test bits_equal(collect(xv), y)
            end
        end
    end
    # Zero diagonals follow scalar division, including Inf and NaN results.
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), position in (1, 9, 17)
        A, x = triangular_operands(rng, T, uplo, 'N', 17)
        A[position, position] = zero(T)
        expected = IB.trsv!(uplo, trans, 'N', A, copy(x), IB.Reference())
        As = matrix_variants(A)
        for (i, (_, xv)) in enumerate(vector_variants(x))
            Av = As[mod1(i, length(As))][2]
            @test bits_equal(IB.trsv!(uplo, trans, 'N', Av, xv), expected; nan_bits=false)
        end
    end
    @test IB.trsv!('L', 'N', 'N', zeros(0, 0), zeros(0)) == zeros(0)
    @test IB.trmv!('U', 'T', 'U', zeros(0, 0), zeros(0)) == zeros(0)
    # Lowercase flags, a real A with a complex x, and integer data for trmv!.
    A, x = triangular_operands(rng, Float64, 'L', 'N', 5)
    @test bits_equal(IB.trsv!('l', 'n', 'n', A, copy(x)), IB.trsv!('L', 'N', 'N', A, copy(x)))
    xc = complex.(x, 2 .* x)
    yc = IB.trsv!('L', 'N', 'N', A, copy(xc))
    @test bits_equal(real.(yc), IB.trsv!('L', 'N', 'N', A, copy(x)))
    @test IB.trmv!('U', 'N', 'N', [1 2; 0 3], [1, 1]) == [3, 3]
    @test IB.trmv!('L', 'T', 'U', [9 0; 2 9], [1, 1]) == [3, 1]
    # Entries of a narrow type are widened before they are conjugated: in
    # Complex{Int8}, conj(1 - 128im) overflows. Imaginary parts of -128 on and
    # off the diagonal give the bits of the widened matrix.
    Ai = Complex{Int8}[1-128im 0 0; -128im 2+3im 0; 5-128im -128im 1-128im]
    for f in (IB.trsv!, IB.trmv!), uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
        diag in ('N', 'U')

        Au = uplo == 'L' ? Ai : permutedims(Ai)
        x = ComplexF64[1 + 2im, -3im, 4]
        @test bits_equal(f(uplo, trans, diag, Au, copy(x)),
                         f(uplo, trans, diag, ComplexF64.(Au), copy(x), IB.Reference()))
    end
    @test IB.trmv!('U', 'C', 'N', Complex{Int8}[1-128im;;], ComplexF64[1]) == [1 + 128im]
    # Errors.
    A, x = test_randn(rng, Float64, 3, 3), zeros(3)
    for f in (IB.trsv!, IB.trmv!)
        @test_throws DimensionMismatch f('L', 'N', 'N', A, zeros(2))
        @test_throws DimensionMismatch f('L', 'N', 'N', test_randn(rng, Float64, 3, 2), x)
        @test_throws ArgumentError f('X', 'N', 'N', A, x)
        @test_throws ArgumentError f('L', 'X', 'N', A, x)
        @test_throws ArgumentError f('L', 'N', 'X', A, x)
        @test_throws ArgumentError f('L', 'N', 'N', test_randn(rng, ComplexF64, 3, 3), x)
        @test_throws ArgumentError f('L', 'N', 'N', Real[1.0;;], zeros(1))
        @test_throws ArgumentError f('L', 'N', 'N', A, Float32.(x), IB.Vectorized{8,4}())
        @test_throws ArgumentError f('L', 'N', 'N', A, x, IB.Unpacked{8,1,6,1}())
    end
    @test_throws ArgumentError IB.trsv!('L', 'N', 'N', [1 0; 0 1], [1, 2])
end

@testitem "trsv!, trmv!: a strided x copied into the workspace" tags = [:other] setup = [TestUtils,
                                                                        TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(174)
    # With a workspace, a strided x of a unit-stride A runs on a copy in it:
    # the bits of the call without one, for every size of the groups and
    # tails, flag, stride and algorithm; the bytes around the workspace are
    # not written.
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!),
        alg in triangular_algorithms(T)

        W, U = typeof(alg).parameters
        for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
            n in [0:(3 * U * W + 1); 4 * U * W + 3]

            A, x = triangular_operands(rng, T, uplo, diag, n)
            y = f(uplo, trans, diag, A, copy(x), alg)
            bytes = IB.trsv_workspace_size(T, n, alg)
            @test bytes == n * sizeof(T) + 63
            for (name, xv) in vector_variants(x)
                name in ("stride 2", "reversed") || continue
                buffer = fill(0xa5, bytes + 128)
                ws = view(buffer, 65:(64 + bytes))
                f(uplo, trans, diag, A, xv, ws, alg)
                @test bits_equal(collect(xv), y)
                @test all(==(0xa5), view(buffer, 1:64))
                @test all(==(0xa5), view(buffer, (65 + bytes):(128 + bytes)))
            end
        end
    end
    # The copy is taken from order 32: a zero-filled workspace then holds the
    # elements of x.
    for (n, copied) in ((31, false), (32, true))
        A, x = triangular_operands(rng, Float64, 'L', 'N', n)
        xv = view(zeros(2n), 1:2:(2n - 1))
        copyto!(xv, x)
        ws = zeros(UInt8, IB.trsv_workspace_size(Float64, n))
        IB.trmv!('L', 'N', 'N', A, xv, ws)
        @test any(!=(0), ws) == copied
    end
    A, x = triangular_operands(rng, Float64, 'L', 'N', 40)
    xv = view(zeros(80), 1:2:79)
    copyto!(xv, x)
    # Every byte offset, and a workspace one byte short raises before any write.
    for offset in 0:63
        buffer = zeros(UInt8, IB.trsv_workspace_size(Float64, 40) + 64)
        ws = view(buffer, (offset + 1):(offset + IB.trsv_workspace_size(Float64, 40)))
        copyto!(xv, x)
        IB.trsv!('L', 'N', 'N', A, xv, ws)
        @test bits_equal(collect(xv), IB.trsv!('L', 'N', 'N', A, copy(x)))
    end
    copyto!(xv, x)
    short = zeros(UInt8, IB.trsv_workspace_size(Float64, 40) - 1)
    for f in (IB.trsv!, IB.trmv!)
        @test_throws ArgumentError f('L', 'N', 'N', A, xv, short)
        @test bits_equal(collect(xv), x)
    end
    @test IB.trsv_workspace_size(Float64, 0) == 63
    @test IB.trsv_workspace_size(ComplexF32, 5, IB.Fast()) == 5 * 8 + 63
    @test IB.trsv_workspace_size(Float64, 5, IB.Reference()) == 0
end

@testitem "trsv!, trmv!: a strided x without a workspace in groups of columns" tags = [:other] setup = [
    TestUtils, TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(175)
    # Without a workspace, the column forms take a strided x in groups of
    # STRIDED_GROUP_COLUMNS columns from STRIDED_GROUP_ORDER: the bits of the
    # unit-stride call and of the reference, for every remainder of the groups
    # and of the vectors around the order.
    G, C = IB.STRIDED_GROUP_ORDER, IB.STRIDED_GROUP_COLUMNS
    @test IB.strided_groups(IB.UnitStride(), Val(4), 1000) == false
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!),
        alg in triangular_algorithms(T)

        W, U = alg isa IB.Vectorized ? typeof(alg).parameters : (4, 1)
        for uplo in ('U', 'L'), diag in ('N', 'U'),
            n in [(G - 2):(G + 3C + 1); G + 2W + 3; G + 3C * W + 1]

            A, x = triangular_operands(rng, T, uplo, diag, n)
            y = f(uplo, 'N', diag, A, copy(x), alg)
            @test bits_equal(y, f(uplo, 'N', diag, A, copy(x), IB.Reference()))
            for (name, xv) in vector_variants(x)
                name in ("stride 2", "reversed") || continue
                f(uplo, 'N', diag, A, xv, alg)
                @test bits_equal(collect(xv), y)
            end
        end
    end
end

@testitem "trmv!: overlapping last vectors of the column form" tags = [:other] setup = [TestUtils,
                                                                      TriangularCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(176)
    # From TRMV_OVERLAP_LANES lanes, W ÷ 2 or more elements after the last full
    # vector of a group take an overlapping vector: the bits of the reference
    # for every remainder, for widths below, at and above the bound, with
    # unit-stride, strided and reversed views of x.
    L = IB.TRMV_OVERLAP_LANES
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        alg in (IB.Vectorized{L ÷ 2,2}(), IB.Vectorized{L,1}(), IB.Vectorized{L,3}(),
                IB.Vectorized{2L,2}())

        W = typeof(alg).parameters[1]
        for uplo in ('U', 'L'), diag in ('N', 'U'), n in [0:(3W + 1); 5W + W ÷ 2]
            A, x = triangular_operands(rng, T, uplo, diag, n)
            y = IB.trmv!(uplo, 'N', diag, A, copy(x), IB.Reference())
            @test bits_equal(IB.trmv!(uplo, 'N', diag, A, copy(x), alg), y)
            for (name, xv) in vector_variants(x)
                name in ("stride 2", "reversed") || continue
                IB.trmv!(uplo, 'N', diag, A, xv, alg)
                @test bits_equal(collect(xv), y)
            end
        end
    end
end

@testitem "trsv!, trmv!: allocation and depth" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!)
        M, V = Matrix{T}, Vector{T}
        @test isempty(allocations(f, Char, Char, Char, M, V))
        @test isempty(allocations(f, Char, Char, Char, M, typeof(view(zeros(T, 4), 1:2:3))))
        @test isempty(allocations(f, Char, Char, Char, M, typeof(view(zeros(T, 4), 1:2:3)),
                                  Vector{UInt8}))
    end
    @test IB.rounding_depth(IB.trsv!, IB.Reference(), Float64, 7) ==
          IB.rounding_depth(IB.trsm!, IB.Reference(), Float64, 7)
    @test IB.rounding_depth(IB.trmv!, IB.Reference(), ComplexF64, 7) == 14
    @test IB.rounding_depth(IB.trmv!, IB.Vectorized{8,4}(), Float64, 1000) == 1000
    @test IB.rounding_depth(IB.trmv!, IB.Vectorized{8,4}(), Float64, 7) == 9
    @test IB.underflow_weight(IB.trmv!, IB.Reference(), Float64, 7) == 7
    @test_throws ArgumentError IB.rounding_depth(IB.trmv!, IB.Reference(), Float64, -1)
end

@testitem "trmv!: positive-zero accumulation" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64), uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
        diag in ('N', 'U'), alg in (IB.Reference(), IB.Vectorized{2,3}())
        A = ones(T, 1, 1)
        x = T[-0.0]
        @test bits_equal(IB.trmv!(uplo, trans, diag, A, x, alg), T[0.0])
    end
end
