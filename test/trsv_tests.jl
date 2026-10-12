# Tests of `trsv!` and `trmv!`: the orders of the reference kernels against
# forms written out in the test and against `trsm!`; the bits of the reference
# kernels for every algorithm, size, flag and the column forms; accuracy in
# higher precision and against LinearAlgebra.BLAS; the other triangle and a
# unit diagonal not read; layouts, errors, allocation and the depth functions.

@testsetup module TriangularCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export triangular_operands, triangular_algorithms, op_dense, residual_ratio, trmv_dots
# A triangular A of order n and a vector x, with NaN in the other triangle and,
# for a unit diagonal, on the diagonal, which the kernels must not read; the
# off-diagonal elements are divided by n and the diagonal ones are at least 1
# in modulus, so that op(A) is well conditioned.
function triangular_operands(rng, ::Type{T}, uplo, diag, n) where {T}
    A = fill(T(NaN), n, n)
    for j in 1:n, i in 1:n
        if i == j
            diag == 'N' && (A[i, i] = (1 + rand(rng, real(T))) * rand(rng, (-1, 1)) +
                                      (T <: Complex ? im * randn(rng, real(T)) : 0))
        elseif (uplo == 'U') == (i < j)
            A[i, j] = randn(rng, T) / max(n, 1)
        end
    end
    return A, randn(rng, T, n)
end
# op(A) as a dense matrix in the precision of `to`, zeros in the other
# triangle and ones on a unit diagonal.
function op_dense(to, A, uplo, trans, diag)
    n = size(A, 1)
    M = [(uplo == 'U') == (i <= j) || i == j ? to(A[i, j]) : zero(to(A[1, 1])) for i in 1:n,
         j in 1:n]
    diag == 'U' && foreach(i -> (M[i, i] = one(eltype(M))), 1:n)
    return trans == 'N' ? M : trans == 'T' ? transpose(M) : adjoint(M)
end
# The largest ratio of a residual computed in the reference precision to its
# bound.
residual_ratio(res, bound) =
    maximum((iszero(r) ? 0.0 : iszero(b) ? Inf : Float64(abs(r) / b) for (r, b) in zip(res, bound));
            init=0.0)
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

@testitem "trsv!, trmv!: the reference orders" setup = [TestUtils, TriangularCases] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(170)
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

@testitem "trsv!, trmv!: the bits of the reference kernels" setup = [TestUtils, TriangularCases] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(171)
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
            # trmv! with op(A) transposed: the inner products in lanes.
            expected(B, y) = f === IB.trmv! && trans != 'N' ?
                             trmv_dots(W, uplo, trans, diag, B, y, fma_dot_written) :
                             f(uplo, trans, diag, B, copy(y), IB.Reference())
            for xx in exceptional_copies(x)
                @test bits_equal(f(uplo, trans, diag, A, copy(xx)), expected(A, xx);
                                 nan_bits=false)
            end
            for Ax in exceptional_copies(A)
                @test bits_equal(f(uplo, trans, diag, Ax, copy(x)), expected(Ax, x);
                                 nan_bits=false)
            end
        end
    end
end

@testitem "trsv!, trmv!: accuracy" setup = [TestUtils, TriangularCases] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(172)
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

@testitem "trsv!, trmv!: layouts, quick paths and errors" setup = [TestUtils, TriangularCases] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(173)
    # Every layout of A and x gives the bits of the unit-stride call.
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!)
        W, U = typeof(IB.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0))).parameters
        for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
            n in (0, 3, 2W + 5, 3U * W + 1)
            A, x = triangular_operands(rng, T, uplo, diag, n)
            y = f(uplo, trans, diag, A, copy(x))
            As = matrix_variants(A)
            for (i, (_, xv)) in enumerate(vector_variants(x))
                Av = As[mod1(i, length(As))][2]
                f(uplo, trans, diag, Av, xv)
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
    A, x = randn(3, 3), zeros(3)
    for f in (IB.trsv!, IB.trmv!)
        @test_throws DimensionMismatch f('L', 'N', 'N', A, zeros(2))
        @test_throws DimensionMismatch f('L', 'N', 'N', randn(3, 2), x)
        @test_throws ArgumentError f('X', 'N', 'N', A, x)
        @test_throws ArgumentError f('L', 'X', 'N', A, x)
        @test_throws ArgumentError f('L', 'N', 'X', A, x)
        @test_throws ArgumentError f('L', 'N', 'N', randn(ComplexF64, 3, 3), x)
        @test_throws ArgumentError f('L', 'N', 'N', Real[1.0;;], zeros(1))
        @test_throws ArgumentError f('L', 'N', 'N', A, Float32.(x), IB.Vectorized{8,4}())
        @test_throws ArgumentError f('L', 'N', 'N', A, x, IB.Unpacked{8,1,6,1}())
    end
    @test_throws ArgumentError IB.trsv!('L', 'N', 'N', [1 0; 0 1], [1, 2])
end

@testitem "trsv!, trmv!: allocation and depth" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.trsv!, IB.trmv!)
        M, V = Matrix{T}, Vector{T}
        @test isempty(allocations(f, Char, Char, Char, M, V))
        @test isempty(allocations(f, Char, Char, Char, M, typeof(view(zeros(T, 4), 1:2:3))))
    end
    @test IB.rounding_depth(IB.trsv!, IB.Reference(), Float64, 7) ==
          IB.rounding_depth(IB.trsm!, IB.Reference(), Float64, 7)
    @test IB.rounding_depth(IB.trmv!, IB.Reference(), ComplexF64, 7) == 14
    @test IB.rounding_depth(IB.trmv!, IB.Vectorized{8,4}(), Float64, 1000) == 1000
    @test IB.rounding_depth(IB.trmv!, IB.Vectorized{8,4}(), Float64, 7) == 9
    @test IB.underflow_weight(IB.trmv!, IB.Reference(), Float64, 7) == 7
    @test_throws ArgumentError IB.rounding_depth(IB.trmv!, IB.Reference(), Float64, -1)
end

@testitem "trmv!: positive-zero accumulation" setup = [TestUtils] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64), uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
        diag in ('N', 'U'), alg in (IB.Reference(), IB.Vectorized{2,3}())
        A = ones(T, 1, 1)
        x = T[-0.0]
        @test bits_equal(IB.trmv!(uplo, trans, diag, A, x, alg), T[0.0])
    end
end
