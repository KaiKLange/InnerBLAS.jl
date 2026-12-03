@testsetup module ExceptionalProducts
using InnerBLAS
const IB = InnerBLAS
export product_algorithms, scalar_pairs, finite_value

finite_value(::Type{T}) where {T<:Real} = T(0.5)
finite_value(::Type{T}) where {T<:Complex} = T(0.5 + 0.25im)
scalar_pairs(::Type{T}) where {T} = T <: Complex ?
    ((0.5, 0.0), (0.5, -0.25), (T(0.5 + 0.25im), T(0.25 - 0.125im))) :
    ((0.5, 0.0), (0.5, -0.25))

function product_algorithms(::Type{T}) where {T}
    empty = zeros(T, 0, 0)
    default = IB.default_algorithm(IB.gemm!, empty, empty, empty)
    packed = IB.Packed{4,1,3,1}(8, 8, 6)
    threshold = IB.PackThreshold(0, 0, 0, 0)
    bysize = IB.BySize(IB.Unpacked{4,1,3,1}(), packed,
                       threshold, threshold, threshold)
    return (default, packed, bysize)
end
end

@testitem "gemm!: exceptional product operands and output" tags = [:products] setup = [TestUtils, ExceptionalProducts] begin
    const IB = InnerBLAS
    assert_fp_environment()
    function check_case(ta, tb, alpha, A, B, beta, C0, alg::Alg) where {Alg}
        m, n = size(C0)
        k = ta == 'N' ? size(A, 2) : size(A, 1)
        expected = IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), IB.Reference())
        ws = fill(0xff, IB.gemm_workspace_size(eltype(C0), m, n, k, alg))
        actual = IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), ws, alg)
        @test classes_match(actual, expected)
        if !(alg isa IB.Packed)
            actual = IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), alg)
            @test classes_match(actual, expected)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = IB.default_width(T)
        # Full tiles, row/column edges, small packed panels, and a default kc edge.
        for (m, n, k) in ((3, 2, 3), (2W + 1, 7, 11), (9, 7, 257)),
            ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = fill(finite_value(T), ta == 'N' ? (m, k) : (k, m))
            B = fill(finite_value(T), tb == 'N' ? (k, n) : (n, k))
            C = fill(finite_value(T), m, n)
            for (alpha, beta) in scalar_pairs(T), alg in product_algorithms(T)
                # Vary one operand at a time to retain finite unaffected outputs.
                for a in exceptional_copies(A)
                    check_case(ta, tb, alpha, a, B, beta, C, alg)
                end
                for b in exceptional_copies(B)
                    check_case(ta, tb, alpha, A, b, beta, C, alg)
                end
                for c in exceptional_copies(C)
                    check_case(ta, tb, alpha, A, B, beta, c, alg)
                end
            end
        end
    end
end

@testitem "syrk!, herk!: exceptional operands, triangles and diagonal" tags = [:products] setup = [TestUtils, ExceptionalProducts] begin
    const IB = InnerBLAS
    assert_fp_environment()
    function check_case(f::F, uplo, trans, alpha, A, beta, C0, alg::Alg) where {F,Alg}
        T = eltype(C0)
        n = size(C0, 1)
        k = trans == 'N' ? size(A, 2) : size(A, 1)
        expected = f(uplo, trans, alpha, A, beta, copy(C0), IB.Reference())
        ws = fill(0xff, IB.syrk_workspace_size(T, n, k, alg))
        outputs = [f(uplo, trans, alpha, A, beta, copy(C0), ws, alg)]
        alg isa IB.Packed || push!(outputs, f(uplo, trans, alpha, A, beta, copy(C0), alg))
        for actual in outputs
            @test classes_match(actual, expected)
            @test all(bits_equal(actual[i, j], C0[i, j]) for j in 1:n, i in 1:n
                      if uplo == 'U' ? i > j : i < j)
            if f === IB.herk! && T <: Complex
                @test all(bits_equal(imag(actual[i, i]), zero(real(T))) for i in 1:n)
            end
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.syrk!, IB.herk!)
        letters = T <: Real ? ('N', 'T', 'C') : f === IB.herk! ? ('N', 'C') : ('N', 'T')
        for (n, k) in ((3, 3), (2 * IB.default_width(T) + 1, 11), (9, 257)),
            uplo in ('U', 'L'), trans in letters
            A = fill(finite_value(T), trans == 'N' ? (n, k) : (k, n))
            C = fill(finite_value(T), n, n)
            pairs = f === IB.herk! ? ((0.5, 0.0), (0.5, -0.25)) : scalar_pairs(T)
            for (alpha, beta) in pairs, alg in product_algorithms(T)
                for a in exceptional_copies(A)
                    check_case(f, uplo, trans, alpha, a, beta, C, alg)
                end
                # Diagonal entries plus both off-diagonal corner entries.
                positions = (1, cld(n * n, 2), n * n, n, (n - 1) * n + 1)
                for c in exceptional_copies(C; positions)
                    check_case(f, uplo, trans, alpha, A, beta, c, alg)
                end
            end
        end
    end
end

@testitem "ger!, geru!, gerc!: exceptional operands and output" tags = [:other] setup = [TestUtils, ExceptionalProducts] begin
    const IB = InnerBLAS
    assert_fp_environment()
    function check_case(f::F, alpha, x, y, A) where {F}
        expected = f(alpha, x, y, copy(A), IB.Reference())
        @test classes_match(f(alpha, x, y, copy(A)), expected)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.ger!, IB.geru!, IB.gerc!)
        W = IB.default_width(T)
        for (m, n) in ((3, 2), (3W + 1, 7))
            x, y = fill(finite_value(T), m), fill(finite_value(T), n)
            A = fill(finite_value(T), m, n)
            alphas = T <: Complex ? (0.5, T(0.5 + 0.25im)) : (0.5,)
            for alpha in alphas
                for a in exceptional_copies(x)
                    check_case(f, alpha, a, y, A)
                end
                for b in exceptional_copies(y)
                    check_case(f, alpha, x, b, A)
                end
                for c in exceptional_copies(A)
                    check_case(f, alpha, x, y, c)
                end
            end
        end
    end
end

# A nonfinite α (design, "Exceptional values"): NaN gives NaN everywhere; with
# ±Inf an element is ±Inf with the sign of the reference, or NaN where a
# blocked product adds scaled block sums of opposite sign.
@testitem "gemm!, syrk!, symm!: nonfinite alpha" tags = [:products] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4411)
    weak(C, R) = all(i -> isnan(C[i]) || C[i] == R[i], eachindex(C, R))
    for T in (Float32, Float64), k in (8, 200, 300), α in (T(Inf), T(-Inf))
        A, B = randn(rng, T, 8, k), randn(rng, T, k, 8)
        S = randn(rng, T, k, k)
        E = randn(rng, T, k, 8)
        upper(M) = [M[i, j] for i in axes(M, 1), j in axes(M, 2) if i <= j]
        for alg in (IB.default_algorithm(IB.gemm!, T), IB.Fast())
            R = IB.gemm!('N', 'N', α, A, B, 0, zeros(T, 8, 8), IB.Reference())
            C = IB.gemm!('N', 'N', α, A, B, 0, fill(T(NaN), 8, 8), alg)
            @test all(isinf, R) && weak(C, R)
            k == 8 && @test C == R
            @test all(isnan, IB.gemm!('N', 'N', T(NaN), A, B, 0, zeros(T, 8, 8), alg))
            R = IB.syrk!('U', 'N', α, A, 0, zeros(T, 8, 8), IB.Reference())
            C = IB.syrk!('U', 'N', α, A, 0, zeros(T, 8, 8), alg)
            @test all(isinf, upper(R)) && weak(upper(C), upper(R))
            @test all(isnan, upper(IB.syrk!('U', 'N', T(NaN), A, 0, zeros(T, 8, 8), alg)))
            @test iszero(tril(C, -1))
            R = IB.symm!('L', 'U', α, S, E, 0, zeros(T, k, 8), IB.Reference())
            C = IB.symm!('L', 'U', α, S, E, 0, fill(T(NaN), k, 8), alg)
            @test all(isinf, R) && weak(C, R)
            @test all(isnan, IB.symm!('L', 'U', T(NaN), S, E, 0, zeros(T, k, 8), alg))
        end
    end
end
