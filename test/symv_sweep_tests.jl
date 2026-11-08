@testitem "symv!, hemv!: row widths and every remainder" tags = [:sweep, :other] setup = [
    TestUtils, SymvCases, TriangularCases,
] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()

    function check_width(::Type{T}, alg::IB.Vectorized{W}) where {T,W}
        rng = StableRNG(2310)
        V = IB.symv_row_vectors(T)
        # Every remainder after a full row block; one-vector and repeated
        # row-block boundaries also exercise the other driver loops.
        sizes = unique([0; 1; W - 1; W; W + 1; V * W - 1;
                        (V * W):(V * W + W - 1);
                        (2V * W - 1):(2V * W + 1); 2V * W + W - 1])
        for n in sizes, uplo in ('U', 'L'), f in (IB.symv!, IB.hemv!),
            (alpha, beta) in symv_scalars(T)[2:end]
            A = symmetric_matrix(rng, T, uplo, n)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            M = op_symmetric(T, A, uplo, f === IB.hemv! && T <: Complex)
            expected = IB.gemv!('N', alpha, M, x, beta, copy(y), IB.Reference())
            @test bits_equal(f(uplo, alpha, A, x, beta, copy(y), alg), expected)
            n == 0 && continue
            # Nonzero beta selects the row driver for both layouts. The
            # strided output also checks that vector stores keep to its view.
            storage = fill(T(7), 2n + 1)
            out = view(storage, 2:2:2n)
            copyto!(out, y)
            @test bits_equal(collect(f(uplo, alpha, A, x, beta, out, alg)), expected)
            @test all(==(T(7)), view(storage, 1:2:(2n + 1)))
        end
    end

    # The row driver does not use U. Sweep the power-of-two widths through
    # the largest shipped nominal width, retaining one U per width.
    for T in (Float32, Float64, ComplexF32, ComplexF64), W in (1, 2, 4, 8, 16)
        Base.invokelatest(check_width, T, IB.Vectorized{W,1}())
    end
end
