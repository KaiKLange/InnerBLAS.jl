# Tests of the congruence updates `sycong!` and `hecong!`: the bits of the
# composition of `symm!`/`hemm!` and `gemmt!`, accuracy against a higher
# precision with the depth of the composition, the untouched other triangle,
# the real diagonal of `hecong!`, the quick paths, the errors and allocation.

@testsetup module CongruenceCases
using InnerBLAS, LinearAlgebra
export dense_symmetric, triangle_of, congruence_kernels
const IB = InnerBLAS
# Both entries use the symmetric arithmetic when the compute type is real.
congruence_kernels(T) = T <: Real ? (IB.sycong!,) : (IB.sycong!, IB.hecong!)
# The dense matrix of the stored triangle of A.
function dense_symmetric(A, uplo, herm)
    m = size(A, 1)
    D = [(uplo == 'U' ? i <= j : i >= j) ? A[i, j] : (herm ? conj(A[j, i]) : A[j, i])
         for i in 1:m, j in 1:m]
    herm && for i in 1:m
        D[i, i] = real(D[i, i])
    end
    return D
end
triangle_of(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                        for i in axes(C, 1), j in axes(C, 2)]
end

@testitem "real Hermitian congruences: stored triangle and transpose flags" tags = [:compositions] begin
    const IB = InnerBLAS
    for T in (Float32, Float64)
        A = T[2 1; NaN 4]
        U = T[1 2; 0 1; -1 0]
        V = T[2 0; 1 1; 0 -1]
        dense = T[2 1; 1 4]
        single = U * dense * transpose(U)
        pair = U * dense * transpose(V) + V * dense * transpose(U)
        for trans in ('N', 'T', 'C')
            X, Y = trans == 'N' ? (U, V) : (permutedims(U), permutedims(V))
            for alg in (IB.Reference(), IB.Split(IB.Reference()), IB.Fast())
                ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, 2, 3, alg))
                out = IB.hecong!('L', trans, 'U', 1, A, X, 0, fill(T(-17), 3, 3), ws, alg)
                @test all(out[i, j] == (i >= j ? single[i, j] : -17) for i in 1:3, j in 1:3)
            end
            for alg in (IB.Reference(), IB.Fast())
                ws = zeros(UInt8, IB.sy2cong_workspace_size(T, trans, 2, 3, alg))
                out = IB.he2cong!('L', trans, 'U', 1, A, X, Y, 0, fill(T(-17), 3, 3), ws, alg)
                @test all(out[i, j] == (i >= j ? pair[i, j] : -17) for i in 1:3, j in 1:3)
            end
        end
    end
end

@testitem "sycong!, hecong!: the bits of symm! followed by gemmt!" tags = [:compositions] setup = [
    TestUtils, CongruenceCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4601)
    inner = zeros(UInt8, 1 << 22)
    # C of order 300 takes two panels (`CONGRUENCE_PANEL`).
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (5, 7), (40, 9),
                                                                    (9, 40), (70, 33),
                                                                    (20, 300)),
        f in congruence_kernels(T), uploA in ('U', 'L'), uploC in ('U', 'L')

        herm = f === IB.hecong!
        d = IB.default_algorithm(IB.gemm!, T)
        for trans in ('N', herm ? 'C' : 'T'), alg in (IB.Reference(), d)
            A = test_randn(rng, T, m, m)
            U = trans == 'N' ? test_randn(rng, T, n, m) : test_randn(rng, T, m, n)
            C0 = test_randn(rng, T, n, n)
            α, β = herm ? (0.5, -0.25) : (T(0.5), T(-0.25))
            ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, alg))
            got = f(uploC, trans, uploA, α, A, U, β, copy(C0), ws, alg)
            # The composition on the whole of Y, with the workspaces of the
            # two kernels.
            product = herm ? IB.hemm! : IB.symm!
            t = herm ? 'C' : 'T'
            if trans == 'N'
                Y = product('R', uploA, 1, A, U, 0, zeros(T, n, m), inner, alg)
                expected = IB.gemmt!(uploC, 'N', t, α, Y, U, β, copy(C0), inner, alg)
            else
                Y = product('L', uploA, 1, A, U, 0, zeros(T, m, n), inner, alg)
                expected = IB.gemmt!(uploC, t, 'N', α, U, Y, β, copy(C0), inner, alg)
            end
            herm && for i in 1:n
                expected[i, i] = real(expected[i, i])
            end
            @test bits_equal(got, expected)
            # The other triangle is not written.
            @test bits_equal(got - triangle_of(got, uploC), C0 - triangle_of(C0, uploC))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
        end
    end
end

@testitem "sycong!, hecong!: 'N' at small orders has the bits of the composition" tags = [:compositions] setup = [
    TestUtils, CongruenceCases,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4611)
    # Orders up to 64 take the small register tiles when the algorithm sums
    # the inner dimension in one block; the default Packed tile with `kc = 8`
    # composes from m = 9. Every case must give the bits of symm! or hemm!
    # followed by gemmt!. Strided views take the default algorithm only,
    # which bounds the number of compiled compositions.
    function composition(f, uploC, uploA, α, A, U, β, C, alg, inner)
        herm = f === IB.hecong!
        n, m = size(U)
        Y = (herm ? IB.hemm! : IB.symm!)('R', uploA, 1, A, U, 0, zeros(eltype(A), n, m), inner,
                                          alg)
        IB.gemmt!(uploC, 'N', herm ? 'C' : 'T', α, Y, U, β, C, inner, alg)
        herm && for i in 1:n
            C[i, i] = real(C[i, i])
        end
        return C
    end
    inner = zeros(UInt8, 1 << 20)
    orders = (1, 2, 3, 4, 5, 7, 8, 9, 13, 16, 17, 24, 31, 33, 48, 64, 65)
    routes = Set{Symbol}()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.gemm!, T)
        algs = (d, d.unpacked, typeof(d.packed)(d.packed.mc, 8, d.packed.nc))
        for m in orders, n in orders, f in congruence_kernels(T)
            herm = f === IB.hecong!
            for (k, alg) in enumerate(algs)
                # The other algorithms on a sample of the shapes.
                k > 1 && (m + n) % 3 != 0 && continue
                route = IB.congruence_small_route(alg, T, false, m, n)
                push!(routes, route)
                uploA, uploC = rand(rng, ('U', 'L')), rand(rng, ('U', 'L'))
                # Unit-stride arrays, and views with other strides.
                strided = k == 1 && isodd(m + n)
                A = test_randn(rng, T, m, m)
                U = test_randn(rng, T, n, m)
                if strided
                    A = view(test_randn(rng, T, 2m, m), 1:2:(2m), :)
                    U = view(test_randn(rng, T, n + 3, 2m), 2:(n + 1), 1:2:(2m))
                end
                α = herm ? 0.75 : T(0.75)
                for β in (herm ? (0.0, -1.25) : (zero(T), T(-1.25)))
                    C0 = iszero(β) ? fill(T(NaN), n, n) : test_randn(rng, T, n, n)
                    ws = zeros(UInt8, IB.sycong_workspace_size(T, 'N', m, n, alg))
                    got = f(uploC, 'N', uploA, α, A, U, β, copy(C0), ws, alg)
                    expected = composition(f, uploC, uploA, α, A, U, β, copy(C0), alg, inner)
                    @test bits_equal(triangle_of(got, uploC), triangle_of(expected, uploC))
                    # The other triangle is not written.
                    other = [uploC == 'U' ? i > j : i < j for i in 1:n, j in 1:n]
                    @test isequal(got[other], C0[other])
                end
            end
        end
    end
    @test routes == Set([:direct, :columns, :tiled, :composition])
    # The query covers the tiles, and the transposed form keeps composing.
    for T in (Float64, ComplexF64), (m, n) in ((3, 3), (16, 2), (40, 40), (64, 64))
        d = IB.default_algorithm(IB.gemm!, T)
        route = IB.congruence_small_route(d, T, false, m, n)
        @test IB.congruence_small_route(d, T, true, m, n) === :composition
        route === :composition && continue
        @test IB.sycong_workspace_size(T, 'N', m, n) >=
              IB.small_congruence_bytes(T, route, m, n)
    end
end

@testitem "sycong!, hecong!: accuracy" tags = [:compositions] setup = [TestUtils, CongruenceCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4602)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((3, 4), (30, 17), (64, 64)),
        f in congruence_kernels(T), trans in ('N', f === IB.hecong! ? 'C' : 'T'), uplo in ('U', 'L')

        herm = f === IB.hecong!
        alg = IB.default_algorithm(f, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
        A = test_randn(rng, T, m, m)
        U = trans == 'N' ? test_randn(rng, T, n, m) : test_randn(rng, T, m, n)
        C0 = test_randn(rng, T, n, n)
        α, β = 0.75, -1.25
        ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, alg))
        got = f(uplo, trans, uplo, α, A, U, β, copy(C0), ws, alg)
        Ab = to_reference(dense_symmetric(A, uplo, herm))
        Ub = to_reference(U)
        opU = herm ? Ub' : transpose(Ub)
        exact = trans == 'N' ? α .* (Ub * Ab * opU) : α .* (opU * Ab * Ub)
        exact = exact .+ β .* to_reference(C0)
        herm && for i in 1:n
            exact[i, i] = real(exact[i, i])
        end
        absU = abs.(Ub)
        S = trans == 'N' ? abs(α) .* (absU * abs.(Ab) * transpose(absU)) :
            abs(α) .* (transpose(absU) * abs.(Ab) * absU)
        S = S .+ abs(β) .* abs.(to_reference(C0))
        D = IB.rounding_depth(f, alg, T, m, n)
        bound = product_bound(S, D, complex_factor(T, α, β), 2m + 4, T)
        ratio = error_ratio(triangle_of(got, uplo), triangle_of(exact, uplo),
                            triangle_of(bound, uplo) .+ (bound .== 0))
        @test record!(worst, (nameof(f), T), ratio) <= 1
    end
    report(worst, "congruence")
end

@testitem "sycong!, hecong!: quick paths, errors and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        A, U, C = ones(T, 4, 4), ones(T, 4, 3), ones(T, 3, 3)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', 4, 3))
        # α == 0 scales the triangle without reading A or U; β == 0 does not
        # read C.
        got = IB.sycong!('U', 'T', 'U', 0, fill(T(NaN), 4, 4), fill(T(NaN), 4, 3), 2, copy(C),
                         ws)
        @test got[1, 1] == 2 && got[1, 3] == 2 && got[3, 1] == 1
        got = IB.sycong!('L', 'T', 'U', 1, A, U, 0, fill(T(NaN), 3, 3), ws)
        @test !any(isnan, [got[i, j] for i in 1:3, j in 1:3 if i >= j])
        @test IB.sycong!('U', 'T', 'U', 1, ones(T, 4, 4), zeros(T, 4, 0), 1, zeros(T, 0, 0), ws) ==
              zeros(T, 0, 0)
        Cc = copy(C)
        @test_throws DimensionMismatch IB.sycong!('U', 'T', 'U', 1, A, ones(T, 3, 3), 1, Cc, ws)
        @test_throws ArgumentError IB.sycong!('X', 'T', 'U', 1, A, U, 1, Cc, ws)
        @test_throws ArgumentError IB.sycong!('U', 'T', 'U', 1, A, U, 1, Cc, ws[1:(end - 1)])
        @test_throws ArgumentError IB.sycong!('U', 'T', 'U', 1, A, U, 1, Cc, ws,
                                              IB.Vectorized{4,2}())
        T <: Complex && @test_throws ArgumentError IB.sycong!('U', 'C', 'U', 1, A, U, 1, Cc, ws)
        T <: Complex && @test_throws ArgumentError IB.hecong!('U', 'T', 'U', 1, A, U, 1, Cc, ws)
        T <: Complex && @test_throws ArgumentError IB.hecong!('U', 'C', 'U', 1im, A, U, 1, Cc, ws)
        @test Cc == C
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.sycong!, Char, Char, Char, T, M, M, T, M, V))
        @test isempty(allocations(IB.hecong!, Char, Char, Char, real(T), M, M, real(T), M, V))
    end
    @test_throws ArgumentError IB.sycong_workspace_size(Float64, 'T', -1, 2)
    # Byte counts of extreme dimensions raise instead of wrapping around.
    for alg in (IB.Reference(), IB.Split(IB.Reference()))
        @test_throws ArgumentError IB.sycong_workspace_size(Float64, 'T', 1 << 62, 1 << 62, alg)
    end
    @test_throws ArgumentError IB.sy2cong_workspace_size(ComplexF64, 'N', 1 << 62, 1 << 62)
    @test_throws ArgumentError IB.gemmw_workspace_size(ComplexF64, 4, 1 << 62, 1 << 62,
                                                       IB.Reference())
    @test IB.sycong_workspace_size(Float64, 'N', 0, 0) >= 0
end

@testitem "congruence!: rows backed by vectors" tags = [:compositions] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for v in ([1.0, 2.0], ComplexF64[1+im, 2-im]), U in (transpose(v), adjoint(v)),
        W in (Symmetric, Hermitian), alg in (IB.Reference(), IB.Fast())
        T = eltype(v)
        A = W(fill(T(2), 1, 1))
        C = W(fill(T(NaN), 2, 2))
        op = W === Hermitian ? adjoint : transpose
        flag = W === Hermitian ? 'C' : 'T'
        ws = zeros(UInt8, IB.sycong_workspace_size(T, flag, 1, 2, alg))
        @test IB.congruence!(1, A, U, 0, C, ws, alg) === C
        @test Matrix(C) == op(Matrix(U)) * Matrix(A) * Matrix(U)
    end
end

@testitem "congruence!: the bits of the flag form of the wrappers, and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4603)
    m, n = 9, 6
    # One real and one complex type: each wrapper form compiles the flag
    # form for its wrapper types.
    for T in (Float64, ComplexF32), herm in (false, true),
        uploA in ('U', 'L'), uploC in ('U', 'L'), basis in (:plain, :transpose, :adjoint)

        W = herm ? Hermitian : Symmetric
        P = test_randn(rng, T, m, m)
        C0 = test_randn(rng, T, n, n)
        # U*A*U' for a wrapper of the kind, U'*A*U otherwise.
        V = basis === :plain ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
        U = basis === :plain ? V : basis === :transpose ? transpose(V) : adjoint(V)
        f = herm ? IB.hecong! : IB.sycong!
        kind = basis === (herm ? :adjoint : :transpose) || (T <: Real && basis !== :plain)
        trans = kind ? 'N' : (herm ? 'C' : 'T')
        F = kind ? V : U
        α, β = herm ? (0.5, -0.25) : (T(0.5), T(-0.25))
        ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n))
        expected = f(uploC, trans, uploA, α, P, F, β, copy(C0), ws)
        C = copy(C0)
        @test IB.congruence!(α, W(P, Symbol(uploA)), U, β, W(C, Symbol(uploC)), ws) isa W
        @test bits_equal(C, expected)
        if T <: Complex
            # A complex C of the other kind than A.
            O = herm ? Symmetric : Hermitian
            @test_throws ArgumentError IB.congruence!(α, W(P), U, β, O(copy(C0)), ws)
        else
            # A real A takes the kind of C, which is the same update.
            C = copy(C0)
            IB.congruence!(α, Symmetric(P, Symbol(uploA)), U, β, Hermitian(C, Symbol(uploC)), ws)
            @test bits_equal(C, expected)
        end
    end
    # A real A takes the kind of C, also in a Hermitian wrapper.
    Pr, Vc = [2.0 1; 1 3], ComplexF64[1 im; 1 2]
    ws2 = zeros(UInt8, IB.sycong_workspace_size(ComplexF64, 'T', 2, 2))
    Cs, Ch = zeros(ComplexF64, 2, 2), zeros(ComplexF64, 2, 2)
    IB.congruence!(1.0, Hermitian(Pr), Vc, 0.0, Symmetric(Cs), ws2)
    IB.congruence!(1.0, Symmetric(Pr), Vc, 0.0, Symmetric(Ch), ws2)
    @test bits_equal(Cs, Ch) && Cs[1, 2] == 8 + 3im
    # A real A with a Hermitian complex C is the Hermitian update.
    P, V, C0 = randn(StableRNG(1), 5, 5), test_randn(rng, ComplexF64, 5, 3),
               test_randn(rng, ComplexF64, 3, 3)
    ws = zeros(UInt8, IB.sycong_workspace_size(ComplexF64, 'C', 5, 3))
    C = copy(C0)
    IB.congruence!(1.0, Symmetric(P), V, 0.5, Hermitian(C), ws)
    @test bits_equal(C, IB.hecong!('U', 'C', 'U', 1.0, P, V, 0.5, copy(C0), ws))
    M, Vb = Matrix{Float64}, Vector{UInt8}
    @test isempty(allocations(IB.congruence!, Float64, Symmetric{Float64,M}, M, Float64,
                              Symmetric{Float64,M}, Vb))
end

@testitem "pocong!: the bits of trsm! and herk!, accuracy and allocation" tags = [:compositions, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4603)
    triangle(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                         for i in axes(C, 1), j in axes(C, 2)]
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (5, 7), (40, 9),
                                                                    (300, 20)),
        uploF in ('U', 'L'), uploC in ('U', 'L')

        G = test_randn(rng, T, m, m)
        A = G * G' / m + I
        F = first(IB.potrf!(uploF, copy(A)))
        U, C0 = test_randn(rng, T, m, n), test_randn(rng, T, n, n)
        d = IB.default_algorithm(IB.gemm!, T)
        for alg in (IB.Reference(), d)
            ws = zeros(UInt8, IB.pocong_workspace_size(T, m, n, alg))
            got = IB.pocong!(uploC, uploF, -1, F, U, 0.5, copy(C0), ws, alg)
            # The composition.
            inner = zeros(UInt8, length(ws))
            t = T <: Complex ? 'C' : 'T'
            Y = copy(U)
            uploF == 'L' ? IB.trsm!('L', 'L', 'N', 'N', 1, F, Y, inner, alg) :
            IB.trsm!('L', 'U', t, 'N', 1, F, Y, inner, alg)
            expected = T <: Complex ? IB.herk!(uploC, 'C', -1, Y, 0.5, copy(C0), inner, alg) :
                       IB.syrk!(uploC, 'T', -1, Y, 0.5, copy(C0), inner, alg)
            @test bits_equal(got, expected)
            @test bits_equal(got - triangle(got, uploC), C0 - triangle(C0, uploC))
            # Against a higher precision: the solve and the product.
            exact = -(to_reference(U)' * (to_reference(A) \ to_reference(U))) .+
                    0.5 .* to_reference(C0)
            # The Hermitian update ignores the imaginary part of the diagonal.
            T <: Complex && for i in 1:n
                exact[i, i] = real(exact[i, i])
            end
            err = maximum(abs.(triangle(to_reference(got) .- exact, uploC)))
            @test err <= 100 * m * eps(real(T)) * (maximum(abs.(exact)) + 1)
        end
    end
    A, U, C = Matrix(4.0I, 3, 3), ones(3, 2), ones(2, 2)
    ws = zeros(UInt8, IB.pocong_workspace_size(Float64, 3, 2))
    @test_throws DimensionMismatch IB.pocong!('U', 'U', 1, A, ones(2, 2), 1, copy(C), ws)
    @test_throws ArgumentError IB.pocong!('U', 'U', 1, A, U, 1, copy(C), ws[1:(end - 1)])
    @test_throws ArgumentError IB.pocong!('U', 'U', 1im, ComplexF64.(A), ComplexF64.(U), 1,
                                          ComplexF64.(C), zeros(UInt8, 1 << 14))
    @test IB.pocong!('U', 'U', 0, fill(NaN, 3, 3), fill(NaN, 3, 2), 2, copy(C), ws) ==
          [2.0 2.0; 1.0 2.0]
    M, V = Matrix{Float64}, Vector{UInt8}
    @test isempty(allocations(IB.pocong!, Char, Char, Float64, M, M, Float64, M, V))
end

@testitem "sy2cong!, he2cong!: the bits of symm! followed by syr2k!, accuracy and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils, CongruenceCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4604)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (5, 7), (40, 9),
                                                                    (9, 40)),
        f in (T <: Real ? (IB.sy2cong!,) : (IB.sy2cong!, IB.he2cong!)), uploA in ('U', 'L'), uploC in ('U', 'L')

        herm = f === IB.he2cong!
        d = IB.default_algorithm(IB.gemm!, T)
        for trans in ('N', herm ? 'C' : 'T'), alg in (IB.Reference(), d)
            A = test_randn(rng, T, m, m)
            U = trans == 'N' ? test_randn(rng, T, n, m) : test_randn(rng, T, m, n)
            V = test_randn(rng, T, size(U)...)
            C0 = test_randn(rng, T, n, n)
            α = T <: Complex ? T(0.5 + 0.375im) : T(0.5)
            β = herm ? -0.25 : T(-0.25)
            ws = zeros(UInt8, IB.sy2cong_workspace_size(T, trans, m, n, alg))
            got = f(uploC, trans, uploA, α, A, U, V, β, copy(C0), ws, alg)
            # The composition.
            inner = zeros(UInt8, length(ws))
            product = herm ? IB.hemm! : IB.symm!
            rank_2k = herm ? IB.her2k! : IB.syr2k!
            if trans == 'N'
                X = product('R', uploA, 1, A, V, 0, zeros(T, n, m), inner, alg)
                expected = rank_2k(uploC, 'N', α, X, U, β, copy(C0), inner, alg)
            else
                Y = product('L', uploA, 1, A, U, 0, zeros(T, m, n), inner, alg)
                expected = rank_2k(uploC, herm ? 'C' : 'T', α, V, Y, β, copy(C0), inner, alg)
            end
            @test bits_equal(got, expected)
            @test bits_equal(got - triangle_of(got, uploC), C0 - triangle_of(C0, uploC))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            # Against a higher precision.
            Ab = to_reference(dense_symmetric(A, uploA, herm))
            Ub, Vb = to_reference(U), to_reference(V)
            op(X) = herm ? X' : transpose(X)
            cα = herm ? conj(α) : α
            exact = trans == 'N' ? α .* (Vb * Ab * op(Ub)) .+ cα .* (Ub * Ab * op(Vb)) :
                    α .* (op(Vb) * Ab * Ub) .+ cα .* (op(Ub) * Ab * Vb)
            exact = exact .+ β .* to_reference(C0)
            herm && for i in 1:n
                exact[i, i] = real(exact[i, i])
            end
            err = maximum(abs.(triangle_of(to_reference(got) .- exact, uploC)))
            @test err <= 100 * m * eps(real(T)) * maximum(abs.(exact))
        end
    end
    A, U, C = ones(4, 4), ones(4, 3), ones(3, 3)
    ws = zeros(UInt8, IB.sy2cong_workspace_size(Float64, 'T', 4, 3))
    @test_throws DimensionMismatch IB.sy2cong!('U', 'T', 'U', 1, A, U, ones(4, 2), 1, copy(C),
                                               ws)
    @test_throws ArgumentError IB.sy2cong!('U', 'T', 'U', 1, A, U, U, 1, copy(C),
                                           ws[1:(end - 1)])
    got = IB.sy2cong!('U', 'T', 'U', 0, fill(NaN, 4, 4), fill(NaN, 4, 3), fill(NaN, 4, 3), 2,
                      copy(C), ws)
    @test got[1, 3] == 2 && got[3, 1] == 1
    M, V = Matrix{Float64}, Vector{UInt8}
    @test isempty(allocations(IB.sy2cong!, Char, Char, Char, Float64, M, M, M, Float64, M, V))
    MC = Matrix{ComplexF64}
    @test isempty(allocations(IB.he2cong!, Char, Char, Char, ComplexF64, MC, MC, MC, Float64,
                              MC, V))
end

@testitem "sycong!, hecong!: Split is trmm! and a rank-2k product, and allocation" tags = [:compositions, :allocation] setup = [
    TestUtils, CongruenceCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4605)
    inner_ws = zeros(UInt8, 1 << 22)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((1, 1), (5, 7), (40, 9),
                                                                    (9, 40), (70, 33)),
        f in congruence_kernels(T), uploA in ('U', 'L'), uploC in ('U', 'L')

        herm = f === IB.hecong!
        d = IB.default_algorithm(IB.gemm!, T)
        for trans in ('N', herm ? 'C' : 'T'), inner in (IB.Reference(), d, IB.Fast())
            alg = IB.Split(inner)
            A = test_randn(rng, T, m, m)
            U = trans == 'N' ? test_randn(rng, T, n, m) : test_randn(rng, T, m, n)
            C0 = test_randn(rng, T, n, n)
            α, β = herm ? (0.5, -0.25) : (T(0.5), T(-0.25))
            ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, alg))
            got = f(uploC, trans, uploA, α, A, U, β, copy(C0), ws, alg)
            # H with the halved diagonal, Y = H*U or U*H, and the rank-2k
            # product.
            H = T[(uploA == 'U' ? i <= j : i >= j) ?
                  (i == j ? (herm ? real(A[i, i]) : A[i, i]) / 2 : A[i, j]) : zero(T)
                  for i in 1:m, j in 1:m]
            p = inner isa IB.Reference ? inner : IB.default_algorithm(IB.trmm!, T)
            Y = copy(U)
            if trans == 'N'
                IB.trmm!('R', uploA, 'N', 'N', 1, H, Y, p)
                expected = (herm ? IB.her2k! : IB.syr2k!)(uploC, 'N', α, Y, U, β, copy(C0),
                                                          inner_ws, inner)
            else
                IB.trmm!('L', uploA, 'N', 'N', 1, H, Y, p)
                rank_2k = herm ? IB.her2k! : IB.syr2k!
                expected = rank_2k(uploC, herm ? 'C' : 'T', α, U, Y, β, copy(C0), inner_ws,
                                   inner)
            end
            @test bits_equal(triangle_of(got, uploC), triangle_of(expected, uploC))
            @test bits_equal(got - triangle_of(got, uploC), C0 - triangle_of(C0, uploC))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            # Against a higher precision, with the bound of the composition.
            Ab = to_reference(dense_symmetric(A, uploA, herm))
            Ub = to_reference(U)
            opU = herm ? Ub' : transpose(Ub)
            exact = trans == 'N' ? α .* (Ub * Ab * opU) : α .* (opU * Ab * Ub)
            exact = exact .+ β .* to_reference(C0)
            herm && for i in 1:n
                exact[i, i] = real(exact[i, i])
            end
            absU = abs.(Ub)
            S = trans == 'N' ? abs(α) .* (absU * abs.(Ab) * transpose(absU)) :
                abs(α) .* (transpose(absU) * abs.(Ab) * absU)
            S = S .+ abs(β) .* abs.(to_reference(C0))
            D = IB.rounding_depth(f, alg, T, m, n)
            bound = product_bound(S, D, complex_factor(T, α, β), 2m + 4, T)
            ratio = error_ratio(triangle_of(got, uploC), triangle_of(exact, uploC),
                                triangle_of(bound, uploC) .+ (bound .== 0))
            @test record!(worst, (nameof(f), T), ratio) <= 1
        end
    end
    report(worst, "split congruence")
    # The diagonal is halved in the compute type: in Float16 the half of
    # 2^-24 underflows, and computed in Float32 it does not.
    A16, U16 = Float16[2.0^-24;;], Float16[2.0^12;;]
    for (alg, value) in ((IB.Split(IB.Widened{Float32}(IB.Reference())), 1),
                         (IB.Split(IB.Reference()), 0), (IB.Reference(), 1))
        ws = zeros(UInt8, IB.sycong_workspace_size(Float16, 'T', 1, 1, alg))
        @test IB.sycong!('U', 'T', 'U', 1, A16, U16, 0, zeros(Float16, 1, 1), ws,
                         alg)[1, 1] == value
    end
    # Integer types cannot halve an odd diagonal, and the paired congruences
    # take no split.
    ws = zeros(UInt8, 1 << 16)
    @test_throws ArgumentError IB.sycong!('U', 'T', 'U', 1, [3;;], [1;;], 0, [0;;], ws,
                                          IB.Split(IB.Reference()))
    @test_throws ArgumentError IB.sy2cong!('U', 'T', 'U', 1, ones(2, 2), ones(2, 2),
                                           ones(2, 2), 0, ones(2, 2), ws,
                                           IB.Split(IB.Reference()))
    @test_throws ArgumentError IB.sycong!('U', 'T', 'U', 1, ones(2, 2), ones(2, 2), 0,
                                          ones(2, 2), ws, IB.Split(IB.Vectorized{4,2}()))
    for T in (Float64, ComplexF32)
        M, V = Matrix{T}, Vector{UInt8}
        Sd = typeof(IB.Split(IB.default_algorithm(IB.gemm!, T)))
        @test isempty(allocations(IB.sycong!, Char, Char, Char, T, M, M, T, M, V, Sd))
        @test isempty(allocations(IB.hecong!, Char, Char, Char, real(T), M, M, real(T), M,
                                  V, Sd))
    end
end

@testitem "congruence rounding depths with an empty basis" tags = [:compositions] begin
    const IB = InnerBLAS
    R = IB.Reference()
    for T in (Float64, ComplexF64), f in (IB.sycong!, IB.hecong!, IB.sy2cong!,
                                          IB.he2cong!, IB.pocong!)
        symmetric = f === IB.sycong! || f === IB.sy2cong!
        expected = symmetric && T <: Complex ? 2 : 1
        algs = (R, IB.Fast(), IB.Widened{Float64}(IB.Fast()))
        if f === IB.sycong! || f === IB.hecong!
            algs = (algs..., IB.Tuned(), IB.Split(R), IB.Split(IB.Fast()))
        end
        for alg in algs
            @test IB.rounding_depth(f, alg, T, 0, 2) == expected
            @test IB.rounding_depth(f, alg, T, 2, 0) == 0
            @test IB.rounding_depth(f, alg, T, 0, 0) == 0
        end
    end
end

@testitem "congruence rounding depths at the Int limit" tags = [:compositions] begin
    const IB = InnerBLAS
    R = IB.Reference()
    N = IB.MAX_DEPTH_DIM
    # Complex reference products count two roundings per inner step. The
    # constant counts the extra scaling, triangular or rank-2k stores.
    for (f, alg, extra) in ((IB.sycong!, R, 4), (IB.hecong!, R, 4),
                            (IB.sycong!, IB.Split(R), 6), (IB.hecong!, IB.Split(R), 6),
                            (IB.sy2cong!, R, 6), (IB.he2cong!, R, 6), (IB.pocong!, R, 6))
        last = (typemax(Int) - extra) ÷ 4
        @test IB.rounding_depth(f, alg, ComplexF64, big(last), 1) === Int(4 * big(last) + extra)
        @test_throws ArgumentError IB.rounding_depth(f, alg, ComplexF64, last + 1, 1)
        @test IB.rounding_depth(f, alg, ComplexF64, N, 0) === 0
    end
    for alg in (IB.Fast(), IB.Tuned(), IB.Split(IB.Fast()))
        @test_throws ArgumentError IB.rounding_depth(IB.hecong!, alg, ComplexF64, N, 1)
    end
    # Eight times the number of columns can overflow even for a short, wide basis.
    @test IB.congruence_fast_route(Float64, true, 256, N) === :composition

    for f in (IB.sygst!, IB.hegst!), itype in 1:3
        # A complex reference side has depth 2n+4 for a solve, 2n+2 for a product.
        offset = itype == 1 ? 4 : 2
        last = min(N, (typemax(Int) - 2 * offset) ÷ 4)
        @test IB.rounding_depth(f, R, ComplexF64, itype, last) === Int(4 * big(last) + 2 * offset)
        if last < N
            @test_throws ArgumentError IB.rounding_depth(f, R, ComplexF64, itype, last + 1)
        end

        # A width-one block contributes a diagonal of 2(2+offset), two
        # sides of 2n+offset, two panels of depth 4, and n updates of depth 6.
        blocked = IB.Blocked(1, R, R)
        constant = 2 * (2 + offset) + 2 * offset + 8
        last_blocked = (typemax(Int) - constant) ÷ 10
        @test IB.rounding_depth(f, blocked, ComplexF64, itype, big(last_blocked)) ===
              Int(10 * big(last_blocked) + constant)
        @test_throws ArgumentError IB.rounding_depth(f, blocked, ComplexF64, itype, last_blocked + 1)
        @test_throws ArgumentError IB.rounding_depth(f, blocked, ComplexF64, itype, N)
        @test IB.rounding_depth(f, blocked, ComplexF64, itype, 0) === 0
    end
end
