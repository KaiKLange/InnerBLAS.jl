@testsetup module MatrixStrideCases
using InnerBLAS
export read_variants, write_variants
function write_variants(A)
    m, n = size(A)
    return (view(reverse(A; dims=2), :, n:-1:1),
            view(reverse(A; dims=1), m:-1:1, :))
end
function read_variants(A)
    # A repeated column is valid only for an input: output entries would alias.
    return (write_variants(A)..., view(A, :, Base.StepRangeLen(1, 0, size(A, 2))))
end
end

@testitem "matrix kernels: negative and zero column strides, Float64 and ComplexF32" tags = [:contracts] setup = [
    TestUtils, MatrixStrideCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    # Keep inference local to each concrete kernel call.
    call(f, args...) = Base.invokelatest(f, args...)
    function check_type(::Type{T}) where {T}
        rng = StableRNG(164)
        for (m, n) in ((3, 5), (33, 19))
            A = test_randn(rng, T, m, n)
            reversed_columns, reversed_rows, repeated = read_variants(A)
            @test IB.layout(reversed_columns) isa IB.UnitStride
            @test IB.layout(reversed_rows) isa IB.NonUnitStride
            @test IB.layout(repeated) isa IB.UnitStride
            @test stride(reversed_columns, 2) < 0 && stride(repeated, 2) == 0
            for Av in read_variants(A), trans in ('N', 'T', 'C'), beta in (0.0, -0.5)
                rows, cols = trans == 'N' ? (m, n) : (n, m)
                x, y = test_randn(rng, T, cols), test_randn(rng, T, rows)
                @test bits_equal(call(IB.gemv!, trans, 0.75, Av, x, beta, copy(y)),
                                 call(IB.gemv!, trans, 0.75, copy(Av), x, beta, copy(y)))
            end
            for f in (IB.ger!, IB.geru!, IB.gerc!), Av in write_variants(A)
                x, y = test_randn(rng, T, m), test_randn(rng, T, n)
                expected = call(f, 0.75, x, y, copy(Av))
                @test bits_equal(call(f, 0.75, x, y, Av), expected)
            end
        end
        m, n, k = 17, 13, 19
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = test_randn(rng, T, (ta == 'N' ? (m, k) : (k, m))...)
            B = test_randn(rng, T, (tb == 'N' ? (k, n) : (n, k))...)
            C = test_randn(rng, T, m, n)
            default = IB.default_algorithm(IB.gemm!, A, B, C)
            for alg in (default, default.packed), Av in read_variants(A), Bv in read_variants(B),
                Cv in write_variants(C), beta in (0.0, -0.5)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                expected = call(IB.gemm!, ta, tb, 0.75, copy(Av), copy(Bv), beta, copy(Cv), ws, alg)
                @test bits_equal(call(IB.gemm!, ta, tb, 0.75, Av, Bv, beta, Cv, ws, alg), expected)
            end
        end
        for f in (IB.syrk!, IB.herk!), uplo in ('L', 'U')
            letters = T <: Real ? ('N', 'T', 'C') : f === IB.herk! ? ('N', 'C') : ('N', 'T')
            for trans in letters
                A = test_randn(rng, T, (trans == 'N' ? (n, k) : (k, n))...)
                C = test_randn(rng, T, n, n)
                default = IB.default_algorithm(f, A, C)
                for alg in (default, default.packed), Av in read_variants(A), Cv in write_variants(C)
                    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
                    expected = call(f, uplo, trans, 0.75, copy(Av), -0.5, copy(Cv), ws, alg)
                    @test bits_equal(call(f, uplo, trans, 0.75, Av, -0.5, Cv, ws, alg), expected)
                end
            end
        end
        # The input variants need not store a triangular matrix: the flags
        # choose which entries belong to the solve, and every diagonal is nonzero.
        R = real(T)
        A = (T <: Complex ? complex.(rand(rng, R, n, n), rand(rng, R, n, n)) :
             rand(rng, R, n, n)) .+ T(2)
        for Av in read_variants(A), uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            x = test_randn(rng, T, n)
            for f in (IB.trsv!, IB.trmv!)
                @test bits_equal(call(f, uplo, trans, diag, Av, copy(x)),
                                 call(f, uplo, trans, diag, copy(Av), copy(x)))
            end
            for side in ('L', 'R')
                B = test_randn(rng, T, (side == 'L' ? (n, m) : (m, n))...)
                default = IB.default_algorithm(IB.trsm!, A, B)
                packed = side == 'L' ? default.left.packed : default.right.packed
                for alg in (default, packed), Bv in write_variants(B)
                    ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., alg))
                    expected = call(IB.trsm!, side, uplo, trans, diag, 0.75, copy(Av), copy(Bv), ws, alg)
                    @test bits_equal(call(IB.trsm!, side, uplo, trans, diag, 0.75, Av, Bv, ws, alg), expected)
                end
            end
        end
    end
    for T in (Float64, ComplexF32)
        @info "matrix stride type" T
        Base.invokelatest(check_type, T)
    end
end

# The other two BLAS types compile the same kernels with other tiles; the
# sweep tier runs them.
@testitem "matrix kernels: negative and zero column strides, Float32 and ComplexF64" tags = [:sweep, :contracts] setup = [TestUtils, MatrixStrideCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    # Keep inference local to each concrete kernel call.
    call(f, args...) = Base.invokelatest(f, args...)
    function check_type(::Type{T}) where {T}
        rng = StableRNG(164)
        for (m, n) in ((3, 5), (33, 19))
            A = test_randn(rng, T, m, n)
            reversed_columns, reversed_rows, repeated = read_variants(A)
            @test IB.layout(reversed_columns) isa IB.UnitStride
            @test IB.layout(reversed_rows) isa IB.NonUnitStride
            @test IB.layout(repeated) isa IB.UnitStride
            @test stride(reversed_columns, 2) < 0 && stride(repeated, 2) == 0
            for Av in read_variants(A), trans in ('N', 'T', 'C'), beta in (0.0, -0.5)
                rows, cols = trans == 'N' ? (m, n) : (n, m)
                x, y = test_randn(rng, T, cols), test_randn(rng, T, rows)
                @test bits_equal(call(IB.gemv!, trans, 0.75, Av, x, beta, copy(y)),
                                 call(IB.gemv!, trans, 0.75, copy(Av), x, beta, copy(y)))
            end
            for f in (IB.ger!, IB.geru!, IB.gerc!), Av in write_variants(A)
                x, y = test_randn(rng, T, m), test_randn(rng, T, n)
                expected = call(f, 0.75, x, y, copy(Av))
                @test bits_equal(call(f, 0.75, x, y, Av), expected)
            end
        end
        m, n, k = 17, 13, 19
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = test_randn(rng, T, (ta == 'N' ? (m, k) : (k, m))...)
            B = test_randn(rng, T, (tb == 'N' ? (k, n) : (n, k))...)
            C = test_randn(rng, T, m, n)
            default = IB.default_algorithm(IB.gemm!, A, B, C)
            for alg in (default, default.packed), Av in read_variants(A), Bv in read_variants(B),
                Cv in write_variants(C), beta in (0.0, -0.5)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                expected = call(IB.gemm!, ta, tb, 0.75, copy(Av), copy(Bv), beta, copy(Cv), ws, alg)
                @test bits_equal(call(IB.gemm!, ta, tb, 0.75, Av, Bv, beta, Cv, ws, alg), expected)
            end
        end
        for f in (IB.syrk!, IB.herk!), uplo in ('L', 'U')
            letters = T <: Real ? ('N', 'T', 'C') : f === IB.herk! ? ('N', 'C') : ('N', 'T')
            for trans in letters
                A = test_randn(rng, T, (trans == 'N' ? (n, k) : (k, n))...)
                C = test_randn(rng, T, n, n)
                default = IB.default_algorithm(f, A, C)
                for alg in (default, default.packed), Av in read_variants(A), Cv in write_variants(C)
                    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
                    expected = call(f, uplo, trans, 0.75, copy(Av), -0.5, copy(Cv), ws, alg)
                    @test bits_equal(call(f, uplo, trans, 0.75, Av, -0.5, Cv, ws, alg), expected)
                end
            end
        end
        # The input variants need not store a triangular matrix: the flags
        # choose which entries belong to the solve, and every diagonal is nonzero.
        R = real(T)
        A = (T <: Complex ? complex.(rand(rng, R, n, n), rand(rng, R, n, n)) :
             rand(rng, R, n, n)) .+ T(2)
        for Av in read_variants(A), uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            x = test_randn(rng, T, n)
            for f in (IB.trsv!, IB.trmv!)
                @test bits_equal(call(f, uplo, trans, diag, Av, copy(x)),
                                 call(f, uplo, trans, diag, copy(Av), copy(x)))
            end
            for side in ('L', 'R')
                B = test_randn(rng, T, (side == 'L' ? (n, m) : (m, n))...)
                default = IB.default_algorithm(IB.trsm!, A, B)
                packed = side == 'L' ? default.left.packed : default.right.packed
                for alg in (default, packed), Bv in write_variants(B)
                    ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., alg))
                    expected = call(IB.trsm!, side, uplo, trans, diag, 0.75, copy(Av), copy(Bv), ws, alg)
                    @test bits_equal(call(IB.trsm!, side, uplo, trans, diag, 0.75, Av, Bv, ws, alg), expected)
                end
            end
        end
    end
    for T in (Float32, ComplexF64)
        @info "matrix stride type" T
        Base.invokelatest(check_type, T)
    end
end
