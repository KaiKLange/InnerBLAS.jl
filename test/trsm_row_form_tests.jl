# A stored right solve with op(A) transposed and few rows of B runs the left
# tiles on the rows of B from the orders of TRSM_ROW_ORDERS, and a Float32
# left solve of an order of TRSM_LEFT_ROWS the right tile on the rows of B.
# Both forms give the bits of the reference.

@testitem "trsm!: right solves of few rows with op(A) transposed give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(11)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        orders = getfield(IB.TRSM_ROW_ORDERS, Symbol(T))
        for m in 2:(length(orders) + 2), n in orders[min(m - 1, end)] .+ (-1, 0, 1),
            uplo in ('L', 'U'), trans in ('T', 'C'), diag in ('N', 'U')
            A = randn(rng, T, n, n) ./ T(2n) + I
            B = randn(rng, T, m, n)
            ref = IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B)), ref)
        end
    end
end

# A left solve of Float32 arrays with an order of TRSM_LEFT_ROWS and enough
# right-hand sides runs the right tile on a transposed copy of chunks of B.
@testitem "trsm!: Float32 left solve grid on the rows of B give the reference bits" tags = [:structured, :sweep] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(12)
    T = Float32
    rows = IB.TRSM_LEFT_ROWS
    small, middle, large = IB.TRSM_LEFT_ROW_BYTES .÷ sizeof(T)
    # The orders at both ends of the range and next to them and around the
    # change of the buffer, and for each the counts of right-hand sides at
    # the least one, at the size of the small buffer and around one and two
    # chunks of the larger one.
    for m in (rows.least - 1, rows.least, 16, 17, 33, 64, 255, 256, 257, rows.most,
              rows.most + 1)
        chunk = (middle ÷ m) & -16
        chunk >= 32 || (chunk = (large ÷ m) & -16)
        counts = unique((rows.columns - 1, rows.columns, rows.columns + 1,
                         max(1, small ÷ m), small ÷ m + 1, chunk - 1, chunk, chunk + 1,
                         2chunk + 5))
        for n in counts, uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            A = randn(rng, T, m, m) ./ T(2m) + I
            B = randn(rng, T, m, n)
            ref = IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
            d = IB.default_algorithm(IB.trsm!, A, B)
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), d), ref)
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B)), ref)
            ws = Vector{UInt8}(undef, IB.trsm_workspace_size(T, 'L', m, n, d))
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), ws, d), ref)
        end
    end
end

@testitem "trsm!: Float32 left solves on the rows of B give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(12)
    T = Float32
    for (m, n, u, t, d) in ((8, 33, 'L', 'N', 'N'), (9, 32, 'U', 'T', 'U'),
                            (448, 65, 'L', 'C', 'N'), (449, 32, 'U', 'N', 'U'))
        A = randn(rng, T, m, m) ./ T(2m) + I
        B = randn(rng, T, m, n)
        ref = IB.trsm!('L', u, t, d, T(0.5), A, copy(B), IB.Reference())
        # Above the orders of the row form, `Fast` takes the blocks of
        # `TRSM_FAST_SINGLE` on x86-64, and the reproducible default gives
        # the bits of the reference.
        alg = IB.trsm_blocks(T, true, m, n) ? IB.default_algorithm(IB.trsm!, A, B) : IB.Fast()
        @test bits_equal(IB.trsm!('L', u, t, d, T(0.5), A, B, alg), ref)
    end
    # Views with a larger leading dimension take the form in place; the
    # elements of the parents outside the views are unchanged.
    m, n = 20, 70
    Ap = randn(rng, T, m + 3, m) ./ T(2m)
    Bp = randn(rng, T, m + 5, n + 2)
    A = view(Ap, 2:(m + 1), :)
    A .+= I(m)
    B = view(Bp, 3:(m + 2), 2:(n + 1))
    ref = IB.trsm!('L', 'L', 'N', 'N', T(2), Matrix(A), Matrix(B), IB.Reference())
    expected = copy(Bp)
    expected[3:(m + 2), 2:(n + 1)] .= ref
    IB.trsm!('L', 'L', 'N', 'N', T(2), A, B, IB.default_algorithm(IB.trsm!, A, B))
    @test bits_equal(Bp, expected)
end
