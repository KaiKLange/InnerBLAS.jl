# `gemv!` with 'T' or 'C' and `Fast`: the rows after the last vector of a
# column as a masked head (`GEMV_HEAD_ROWS`).

@testitem "Fast level 2: masked heads of gemv! with 'T' and 'C', and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(48)
    # The documented evaluation of a column with a head of r rows: the
    # Vectorized{W,1} dot of the column with W - r zeros after row r, which
    # puts rows 1 to r in the first lanes of the first vector and the rows
    # after them in whole vectors.
    function head_dot(trans, col, x, W, r)
        T = eltype(col)
        pad(v) = [v[1:r]; zeros(T, W - r); v[(r + 1):end]]
        f = trans == 'C' ? IB.dotc : IB.dotu
        return f(pad(col), pad(x), IB.Vectorized{W,1}())
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = typeof(IB.default_algorithm(IB.gemv!, T)).parameters
        for k in 0:(3W + 1), n in (1, U + 1, 2U + 3), trans in ('T', 'C'),
            (α, β) in ((T(0.75), zero(T)), (T(-1.5), T(0.5)))

            A = test_randn(rng, T, k, n)
            x = test_randn(rng, T, k)
            y0 = iszero(β) ? nan_filled(T, n) : test_randn(rng, T, n)
            y = IB.gemv!(trans, α, A, x, β, copy(y0), IB.Fast())
            r = IB.head_rows(Val(W), k)
            if r == 0
                @test bits_equal(y, IB.gemv!(trans, α, A, x, β, copy(y0)))
            else
                expected = map(1:n) do j
                    s = head_dot(trans, A[:, j], x, W, r)
                    t = iszero(β) ? -zero(T) : scale_written(β, y0[j])
                    return fma_axpy_written(α, s, T(t))
                end
                @test bits_equal(y, expected)
                # A profile gives the bits of Fast().
                p = IB.gemm_profile(T, :avx512)
                @test bits_equal(IB.gemv!(trans, α, A, x, β, copy(y0), IB.Fast(p)), y)
                # The queries of Fast cover the depth of the padded dot.
                store = T <: Complex ? 2 : 1
                @test IB.rounding_depth(IB.dotc, IB.Vectorized{W,1}(), T, k + W - r) +
                      store <= IB.rounding_depth(IB.gemv!, IB.Fast(), T, n, k)
                # A strided x and y and a column stride that is not a
                # multiple of 64 bytes take the head too.
                P = test_randn(rng, T, k + 1, n)
                P[1:k, :] .= A
                xs = view(repeat(x; inner=2), 1:2:(2k))
                ys = view(repeat(y0; inner=2), 1:2:(2n))
                IB.gemv!(trans, α, view(P, 1:k, :), xs, β, ys, IB.Fast())
                @test bits_equal(collect(ys), expected)
            end
            # The rule follows the rows after the last vector only.
            @test r == (k % W >= IB.GEMV_HEAD_ROWS && (k > W || W >= 16) ? k % W : 0)
        end
        # Exceptional values in the head and in a whole vector: the classes
        # of the reference kernel.
        k = W + IB.GEMV_HEAD_ROWS
        A, x = test_randn(rng, T, k, 3), test_randn(rng, T, k)
        for p in (1, IB.GEMV_HEAD_ROWS, IB.GEMV_HEAD_ROWS + 1, k), v in (Inf, NaN)
            a = A[p, 2]
            A[p, 2] = T(v)
            ye = IB.gemv!('T', one(T), A, x, zero(T), nan_filled(T, 3), IB.Fast())
            yr = IB.gemv!('T', one(T), A, x, zero(T), nan_filled(T, 3), IB.Reference())
            @test classes_match(ye, yr)
            A[p, 2] = a
        end
        @test isempty(allocations(IB.gemv!, Char, T, Matrix{T}, Vector{T}, T, Vector{T},
                                  typeof(IB.Fast())))
    end
end
