# Tests of the generalized-eigenproblem reductions `sygst!` and `hegst!`:
# comparison with the LAPACK `sygst` and `hegst` through libblastrampoline,
# or with the dense reduction for the complex symmetric `sygst!`,
# the bits of the composition of two calls of `trsm!` or `trmm!`, and of
# the blocked reduction of LAPACK, the untouched other triangle, the real
# diagonal, the errors and allocation.

@testsetup module GeneralizedCases
using LinearAlgebra
using LinearAlgebra: BlasInt
using InnerBLAS: InnerBLAS
export lapack_gst!, dense_gst, reductions
# The kernels to test for the element type T: the complex symmetric sygst!
# beside hegst! for a complex T.
reductions(::Type{T}) where {T} = T <: Complex ? (InnerBLAS.hegst!, InnerBLAS.sygst!) :
                                  (InnerBLAS.sygst!,)
# The reduction in dense arithmetic in the type of As and F, for the
# complex symmetric sygst!, which LAPACK does not have: the full A of the
# triangle uplo, the triangular factor of F and transposes, or adjoints for
# herm.
function dense_gst(itype::Integer, uplo::Char, As::Matrix, F::Matrix, herm::Bool)
    op = herm ? adjoint : transpose
    s = uplo == 'L' ? :L : :U
    A = herm ? Matrix(Hermitian(As, s)) : Matrix(Symmetric(As, s))
    L = uplo == 'L' ? LowerTriangular(F) : UpperTriangular(F)
    if itype == 1
        return uplo == 'L' ? L \ A / op(L) : op(L) \ A / L
    end
    return uplo == 'L' ? op(L) * A * L : L * A * op(L)
end
# The LAPACK reduction, which Julia's LAPACK module does not wrap.
for (fname, T) in ((:dsygst_, Float64), (:ssygst_, Float32), (:zhegst_, ComplexF64),
                   (:chegst_, ComplexF32))
    @eval function lapack_gst!(itype::Integer, uplo::Char, A::Matrix{$T}, B::Matrix{$T})
        n = size(A, 1)
        info = Ref{BlasInt}()
        ccall((BLAS.@blasfunc($fname), BLAS.libblastrampoline), Cvoid,
              (Ref{BlasInt}, Ref{UInt8}, Ref{BlasInt}, Ptr{$T}, Ref{BlasInt}, Ptr{$T},
               Ref{BlasInt}, Ptr{BlasInt}, Clong), itype, uplo, n, A, max(1, n), B, max(1, n),
              info, 1)
        info[] == 0 || error("$($(string(fname))): info = $(info[])")
        return A
    end
end
end

@testitem "sygst!, hegst!: LAPACK and the bits of trsm! or trmm!" tags = [:compositions] setup = [
    TestUtils, GeneralizedCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    BLAS.set_num_threads(1)
    rng = StableRNG(4901)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    # n = 260 takes the packed drivers of trmm! from both sides; the
    # reductions pass their workspace to them, with the bits of the calls
    # without one.
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 2, 5, 17, 64, 150, 260),
        itype in 1:3, uplo in ('U', 'L')

        G = test_randn(rng, T, n, n)
        Bm = G * G' / n + I
        F = first(IB.potrf!(uplo, copy(Bm)))
        H = test_randn(rng, T, n, n)
        d = IB.default_algorithm(IB.gemm!, T)
        # For itype 2 and 3, d selects the default algorithm of trmm!.
        for f in reductions(T), alg in (IB.Reference(), d)
            herm = f === IB.hegst! && T <: Complex
            As = herm ? H + H' : H + transpose(H)
            # A NaN in the triangle that is not read.
            A = copy(As)
            n > 1 && (uplo == 'U' ? (A[n, 1] = T(NaN)) : (A[1, n] = T(NaN)))
            ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, n, alg))
            Ac = copy(A)
            got = f(itype, uplo, Ac, F, ws, alg)
            @test got === Ac
            # The other triangle is not written.
            other = uplo == 'U' ? 'L' : 'U'
            strict(X) = triangle(X, other) - Diagonal(diag(X))
            @test isequal(strict(got), strict(A))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            # The composition.
            Y = copy(As)
            inner = zeros(UInt8, length(ws))
            t = herm ? 'C' : 'T'
            if itype == 1
                IB.trsm!('L', uplo, uplo == 'L' ? 'N' : t, 'N', 1, F, Y, inner, alg)
                IB.trsm!('R', uplo, uplo == 'L' ? t : 'N', 'N', 1, F, Y, inner, alg)
            else
                p = alg isa IB.Vectorized || alg isa IB.Reference ? alg :
                    IB.default_algorithm(IB.trmm!, T)
                IB.trmm!('R', uplo, uplo == 'L' ? 'N' : t, 'N', 1, F, Y, p)
                IB.trmm!('L', uplo, uplo == 'L' ? t : 'N', 'N', 1, F, Y, p)
            end
            herm && for i in 1:n
                Y[i, i] = real(Y[i, i])
            end
            @test bits_equal(triangle(got, uplo), triangle(Y, uplo))
            # LAPACK, or the dense reduction for the complex sygst!.
            ref = T <: Complex && !herm ? dense_gst(itype, uplo, As, F, false) :
                  lapack_gst!(itype, uplo, copy(As), copy(F))
            κ = itype == 1 ? opnorm(inv(Bm)) : opnorm(Bm)
            err = maximum(abs.(triangle(got .- ref, uplo)))
            @test err <= 50 * n * eps(real(T)) * κ * maximum(abs.(triangle(ref, uplo)))
        end
    end
end

@testitem "sygst!, hegst!: Blocked is the reduction of LAPACK by blocks, and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils, GeneralizedCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    BLAS.set_num_threads(1)
    rng = StableRNG(4902)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    # The composition of LAPACK's hegst with the public kernels: the diagonal
    # blocks by the reduction of the whole block, the blocks beside them by
    # trsm! or trmm!, hemm! and her2k!.
    function composition!(f, itype, uplo, A, F, nb, up, sv, ws)
        n, T = size(A, 1), eltype(A)
        herm = f === IB.hegst! && T <: Complex
        t = herm ? 'C' : 'T'
        product, rank_2k = herm ? (IB.hemm!, IB.her2k!) : (IB.symm!, IB.syr2k!)
        p = itype == 1 || !(sv isa Union{IB.Unpacked,IB.Packed,IB.BySize}) ? sv :
            IB.default_algorithm(IB.trmm!, T)
        for k in 1:nb:n
            kb = min(nb, n - k + 1)
            K = k:(k + kb - 1)
            AK, FK = view(A, K, K), view(F, K, K)
            if itype == 1
                f(1, uplo, AK, FK, ws, sv)
                k + kb <= n || continue
                R = (k + kb):n
                if uplo == 'L'
                    X, L = view(A, R, K), view(F, R, K)
                    IB.trsm!('R', 'L', t, 'N', 1, FK, X, ws, sv)
                    product('R', 'L', -0.5, AK, L, 1, X, ws, up)
                    rank_2k('L', 'N', -1, X, L, 1, view(A, R, R), ws, up)
                    product('R', 'L', -0.5, AK, L, 1, X, ws, up)
                    IB.trsm!('L', 'L', 'N', 'N', 1, view(F, R, R), X, ws, sv)
                else
                    X, U = view(A, K, R), view(F, K, R)
                    IB.trsm!('L', 'U', t, 'N', 1, FK, X, ws, sv)
                    product('L', 'U', -0.5, AK, U, 1, X, ws, up)
                    rank_2k('U', t, -1, X, U, 1, view(A, R, R), ws, up)
                    product('L', 'U', -0.5, AK, U, 1, X, ws, up)
                    IB.trsm!('R', 'U', 'N', 'N', 1, view(F, R, R), X, ws, sv)
                end
            else
                if k > 1
                    P = 1:(k - 1)
                    if uplo == 'L'
                        X, L = view(A, K, P), view(F, K, P)
                        IB.trmm!('R', 'L', 'N', 'N', 1, view(F, P, P), X, p)
                        product('L', 'L', 0.5, AK, L, 1, X, ws, up)
                        rank_2k('L', t, 1, X, L, 1, view(A, P, P), ws, up)
                        product('L', 'L', 0.5, AK, L, 1, X, ws, up)
                        IB.trmm!('L', 'L', t, 'N', 1, FK, X, p)
                    else
                        X, U = view(A, P, K), view(F, P, K)
                        IB.trmm!('L', 'U', 'N', 'N', 1, view(F, P, P), X, p)
                        product('R', 'U', 0.5, AK, U, 1, X, ws, up)
                        rank_2k('U', 'N', 1, X, U, 1, view(A, P, P), ws, up)
                        product('R', 'U', 0.5, AK, U, 1, X, ws, up)
                        IB.trmm!('R', 'U', t, 'N', 1, FK, X, p)
                    end
                end
                f(itype, uplo, AK, FK, ws, sv)
            end
        end
        return A
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 5, 17, 64, 150),
        itype in 1:3, uplo in ('U', 'L'), nb in (1, 4, 16, 200)

        (nb == 1 && n > 17) && continue
        G = test_randn(rng, T, n, n)
        Bm = G * G' / n + I
        F = first(IB.potrf!(uplo, copy(Bm)))
        H = test_randn(rng, T, n, n)
        d = IB.default_algorithm(IB.gemm!, T)
        # A widened solve reduces each diagonal block in its compute type, as
        # the whole reduction with that solve does.
        W = IB.Widened{Float64}(IB.Reference())
        pairs = real(T) === Float32 ? ((IB.Reference(), IB.Reference()), (d, d), (W, W)) :
                ((IB.Reference(), IB.Reference()), (d, d))
        for f in reductions(T), (up, sv) in pairs
            herm = f === IB.hegst! && T <: Complex
            As = herm ? H + H' : H + transpose(H)
            A = copy(As)
            n > 1 && (uplo == 'U' ? (A[n, 1] = T(NaN)) : (A[1, n] = T(NaN)))
            alg = IB.Blocked(nb, up, sv)
            ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, n, alg))
            got = f(itype, uplo, copy(A), F, ws, alg)
            other = uplo == 'U' ? 'L' : 'U'
            strict(X) = triangle(X, other) - Diagonal(diag(X))
            @test isequal(strict(got), strict(A))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            expected = composition!(f, itype, uplo, copy(A), F, nb, up, sv,
                                    zeros(UInt8, 1 << 22))
            @test bits_equal(triangle(got, uplo), triangle(expected, uplo))
            # One block is the reduction of the whole matrix.
            if nb >= n
                whole = f(itype, uplo, copy(A), F, zeros(UInt8, 1 << 22), sv)
                @test bits_equal(triangle(got, uplo), triangle(whole, uplo))
            end
            ref = T <: Complex && !herm ? dense_gst(itype, uplo, As, F, false) :
                  lapack_gst!(itype, uplo, copy(As), copy(F))
            κ = itype == 1 ? opnorm(inv(Bm)) : opnorm(Bm)
            err = maximum(abs.(triangle(got .- ref, uplo)))
            @test err <= 50 * n * eps(real(T)) * κ * maximum(abs.(triangle(ref, uplo)))
            @test IB.rounding_depth(f, alg, T, itype, n) >= IB.rounding_depth(f, sv, T, itype, n) ÷ 2
            n == 17 && @test_throws ArgumentError f(itype, uplo, copy(A), F, ws[1:(end - 1)], alg)
        end
    end
    # The products multiply by the diagonal block only, so the query of
    # itype 2 and 3 holds no matrix of the order n: it is the largest of the
    # queries of the products, of trmm! and of the diagonal block.
    for T in (Float64, ComplexF64), itype in 2:3
        d = IB.default_algorithm(IB.gemm!, T)
        p = IB.triangular_product_algorithm(d, T)
        bytes = IB.hegst_workspace_size(T, itype, 1024, IB.Blocked(64, d, d))
        @test bytes < 1024 * 1024 * sizeof(T) ÷ 2
        @test bytes >= max(IB.trmm_workspace_size(T, 'L', 64, 1024, p),
                           IB.trmm_workspace_size(T, 'R', 1024, 64, p))
    end
    # Vectorized solves only the products; a Blocked solve is rejected.
    Q = IB.Blocked(4, IB.Reference(), IB.Vectorized{4,2}())
    @test_throws ArgumentError IB.hegst_workspace_size(Float64, 1, 8, Q)
    @test IB.hegst_workspace_size(Float64, 2, 8, Q) >= 0
    @test_throws ArgumentError IB.hegst_workspace_size(Float64, 1, 8,
                                                       IB.Blocked(4, IB.Reference(), Q))
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{UInt8}
        d = IB.default_algorithm(IB.gemm!, T)
        @test isempty(allocations(IB.hegst!, Int, Char, M, M, V, typeof(IB.Blocked(16, d, d))))
        @test isempty(allocations(IB.sygst!, Int, Char, M, M, V, typeof(IB.Blocked(16, d, d))))
    end
end

@testitem "sygst!, hegst!: the query of Blocked bounds the queries of its trmm! calls" tags = [:compositions] begin
    const IB = InnerBLAS
    # For itype 2 and 3 the block of `kb` columns after `before` columns
    # takes a product from the right and one from the left, of `kb × before`
    # for the lower triangle and of `before × kb` for the upper one. A real
    # left product packs above 64 rows and a complex one from
    # `TRMM_LEFT_PACK_ORDER`, with the blocks that the default algorithm of
    # `gemm!` gives it, also by a block rule.
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (150, 500, 1100, 2200),
        nb in (16, 64, 200), itype in 2:3

        d = IB.default_algorithm(IB.gemm!, T)
        p = IB.triangular_product_algorithm(d, T)
        bytes = IB.hegst_workspace_size(T, itype, n, IB.Blocked(nb, d, d))
        calls = 0
        for k in (nb + 1):nb:n
            kb, before = min(nb, n - k + 1), k - 1
            calls = max(calls, IB.trmm_workspace_size(T, 'R', kb, before, p),
                        IB.trmm_workspace_size(T, 'L', kb, before, p),
                        IB.trmm_workspace_size(T, 'L', before, kb, p),
                        IB.trmm_workspace_size(T, 'R', before, kb, p))
        end
        @test bytes >= calls
        packs = n > nb + (T <: Real ? 64 : IB.TRMM_LEFT_PACK_ORDER)
        packs && @test calls > 0
    end
end

@testitem "sygst!, hegst!: errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    # Blocked halves its blocks, which an integer type cannot hold: it
    # raises before any write, where the default composition runs.
    Ai, Bi = [2 1; 1 3], [2 1; 0 3]
    blocked = IB.Blocked(1, IB.Reference(), IB.Reference())
    wsi = zeros(UInt8, 1 << 12)
    Ac = copy(Ai)
    @test_throws ArgumentError IB.sygst!(2, 'U', Ac, Bi, wsi, blocked)
    @test Ac == Ai
    @test IB.sygst!(2, 'U', copy(Ai), Bi, wsi, IB.Reference())[1, :] == [15, 15]
    A, B = [2.0 1.0; 1.0 3.0], [2.0 0.5; 0.0 1.5]
    ws = zeros(UInt8, IB.hegst_workspace_size(Float64, 1, 2))
    @test IB.sygst!(1, 'U', zeros(0, 0), zeros(0, 0), ws) == zeros(0, 0)
    for itype in (0, 4)
        @test_throws ArgumentError IB.sygst!(itype, 'U', copy(A), B, ws)
        @test_throws ArgumentError IB.hegst_workspace_size(Float64, itype, 2)
    end
    @test_throws DimensionMismatch IB.sygst!(1, 'U', copy(A), ones(3, 3), ws)
    @test_throws ArgumentError IB.sygst!(1, 'U', copy(A), B, ws[1:(end - 1)])
    @test_throws ArgumentError IB.sygst!(1, 'X', copy(A), B, ws)
    # Vectorized is an algorithm of trmm!, not of trsm!.
    @test_throws ArgumentError IB.sygst!(1, 'U', copy(A), B, ws, IB.Vectorized{4,2}())
    got = IB.sygst!(2, 'U', copy(A), B, ws, IB.Vectorized{4,2}())
    E = B * A * B'
    @test [got[1, 1], got[1, 2], got[2, 2]] ≈ [E[1, 1], E[1, 2], E[2, 2]] && got[2, 1] == A[2, 1]
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.hegst!, Int, Char, M, M, V))
        @test isempty(allocations(IB.sygst!, Int, Char, M, M, V))
    end
end

@testitem "sygst!, hegst!: the reduced problem has the eigenvalues of the represented one" tags = [:compositions] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4911)
    full_of(C, uplo, herm) = herm ? Matrix(Hermitian(C, uplo == 'L' ? :L : :U)) :
                             Matrix(Symmetric(C, uplo == 'L' ? :L : :U))
    for n in (1, 4, 9), uplo in ('L', 'U'), itype in (1, 2)
        ws = zeros(UInt8, IB.hegst_workspace_size(ComplexF64, itype, n))
        # hegst!: the Hermitian A and the Cholesky factor of potrf!.
        X = test_randn(rng, ComplexF64, n, n)
        A = full_of(test_randn(rng, ComplexF64, n, n), uplo, true)
        B = X * X' + n * I
        F = copy(B)
        @test IB.potrf!(uplo, F)[2] == 0
        C = full_of(IB.hegst!(itype, uplo, copy(A), F, ws), uplo, true)
        expected = itype == 1 ? eigvals(Hermitian(A), Hermitian(B)) : eigvals(A * B)
        @test sort(real.(eigvals(Hermitian(C)))) ≈ sort(real.(expected)) rtol = 1e-9
        # sygst!: the complex symmetric A and a factor of B = L Lᵀ or Uᵀ U,
        # which potrf! does not give.
        A = full_of(test_randn(rng, ComplexF64, n, n), uplo, false)
        L = tril(test_randn(rng, ComplexF64, n, n), -1) + 3I
        G = uplo == 'L' ? L : Matrix(transpose(L))
        B = uplo == 'L' ? G * transpose(G) : transpose(G) * G
        C = full_of(IB.sygst!(itype, uplo, copy(A), G, ws), uplo, false)
        expected = itype == 1 ? eigvals(A, B) : eigvals(A * B)
        bykey(v) = sort(v; by = z -> (real(z), imag(z)))
        @test bykey(eigvals(C)) ≈ bykey(expected) rtol = 1e-8
    end
end
