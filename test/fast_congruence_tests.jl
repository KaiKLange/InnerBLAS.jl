@testitem "Fast congruences: selection and structure" tags = [:other] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    # The workspace of each call serves both, so it holds the larger of the
    # Fast and the default queries; a Fast congruence of small orders can need
    # fewer bytes than the default.
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        @test isequal(a[1:(end - 1)], b[1:(end - 1)])
    end
    # The small routes of `sycong!` and `hecong!` round otherwise: the same
    # NaNs, the rest close to the default, and the inputs before C unchanged.
    stored(x) = x isa Union{Symmetric,Hermitian} ? parent(x) : x
    zeroed(x) = map(z -> isnan(z) ? zero(z) : z, stored(x))
    function compare_close(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        x, y = f(a..., IB.Fast()), f(b...)
        @test isequal(isnan.(stored(x)), isnan.(stored(y)))
        @test isapprox(zeroed(x), zeroed(y); rtol=sqrt(eps(real(eltype(x)))))
        @test isequal(a[1:(end - 2)], b[1:(end - 2)])
    end
    small(T, m, n) = T <: IB.BlasFloat && max(m, n) <= IB.CONGRUENCE_FAST_ORDER
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        n in ((0:49)..., 65, 257), herm in (false, true), transposed in (false, true),
        ua in ('U', 'L'), uc in ('U', 'L')
        m = n > 49 ? 7 : n
        trans = transposed ? (herm ? 'C' : 'T') : 'N'
        A = randn(rng, T, m, m)
        for j in 1:m, i in 1:m
            (ua == 'U' ? i > j : i < j) && (A[i, j] = T(NaN))
        end
        U = randn(rng, T, transposed ? (m, n) : (n, m))
        V = randn(rng, T, size(U))
        C = fill(T(NaN), n, n)
        ws = zeros(UInt8, max(IB.sycong_workspace_size(T, trans, m, n, IB.Fast()),
                             IB.sycong_workspace_size(T, trans, m, n),
                             IB.sy2cong_workspace_size(T, trans, m, n, IB.Fast())))
        f, g = herm ? (IB.hecong!, IB.he2cong!) : (IB.sycong!, IB.sy2cong!)
        (small(T, m, n) ? compare_close : compare_call)(f, uc, trans, ua, 0.7, A, U, 0, C, ws)
        compare_call(g, uc, trans, ua, 0.7, A, U, V, 0, C, ws)
        out = f(uc, trans, ua, 0.7, A, U, 0, copy(C), ws, IB.Fast())
        @test all((uc == 'U' ? i <= j : i >= j) ? isfinite(out[i, j]) :
                  isnan(out[i, j]) for j in 1:n for i in 1:n)
        herm && @test all(iszero, imag.(diag(out)))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Int, BigFloat, Float64, ComplexF64), f in (IB.sycong!, IB.hecong!)
        A, U, C = ones(T, 3, 3), ones(T, 3, 2), zeros(T, 2, 2)
        ws = zeros(UInt8, max(IB.sycong_workspace_size(T, 'C', 3, 2, IB.Fast()),
                             IB.sycong_workspace_size(T, 'C', 3, 2)))
        (small(T, 3, 2) ? compare_close : compare_call)(f, 'l', f === IB.sycong! ? 't' : 'c',
                                                        'u', 1, strided(A), strided(U), 0,
                                                        strided(C), ws)
    end
    for T in (Float16, Float64, ComplexF64, BigFloat), uf in ('U', 'L'), uc in ('U', 'L')
        F = Matrix{T}(2I, 7, 7)
        U, C = ones(T, 7, 3), fill(T(NaN), 3, 3)
        ws = zeros(UInt8, IB.pocong_workspace_size(T, 7, 3, IB.Fast()))
        compare_call(IB.pocong!, uc, uf, 0.7, strided(F), strided(U), 0, strided(C), ws)
    end
    for T in (Float64, ComplexF64), wrap in (Symmetric, Hermitian)
        A = wrap(randn(rng, T, 7, 7), :L)
        U = randn(rng, T, 7, 3)
        C = wrap(fill(T(NaN), 3, 3), :U)
        ws = zeros(UInt8, max(IB.sycong_workspace_size(T, 'C', 7, 3, IB.Fast()),
                             IB.sycong_workspace_size(T, 'C', 7, 3)))
        compare_close(IB.congruence!, 0.7, A, U, 0, C, ws)
        basis = wrap === Hermitian ? adjoint(copy(U')) : transpose(copy(transpose(U)))
        ws_basis = zeros(UInt8, max(IB.sycong_workspace_size(T, 'N', 7, 3, IB.Fast()),
                                   IB.sycong_workspace_size(T, 'N', 7, 3)))
        compare_close(IB.congruence!, 0.7, A, basis, 0, C, ws_basis)
        # The wrapper call is the flag form.
        flag = (wrap === Hermitian ? IB.hecong! : IB.sycong!)('U', wrap === Hermitian ? 'C' : 'T',
                                                             'L', 0.7, parent(A), U, 0,
                                                             fill(T(NaN), 3, 3), ws, IB.Fast())
        @test isequal(parent(IB.congruence!(0.7, A, U, 0, wrap(fill(T(NaN), 3, 3), :U), ws,
                                           IB.Fast())), flag)
    end
    F, U, C = Matrix{Float32}(2I, 7, 7), ones(7, 65), zeros(65, 65)
    bytes = IB.pocong_workspace_size(Float64, 7, 65, IB.Fast())
    @test_throws ArgumentError IB.pocong!('L', 'U', 1, F, U, 0, C,
                                         zeros(UInt8, bytes - 1), IB.Fast())
    @test iszero(C)
    compare_call(IB.pocong!, 'L', 'U', 1, F, U, 0, C, zeros(UInt8, bytes))
    A, U, V, C = ones(Float32, 7, 7), ones(7, 65), ones(Float32, 7, 65), zeros(65, 65)
    for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!)
        paired = f in (IB.sy2cong!, IB.he2cong!)
        query = paired ? IB.sy2cong_workspace_size : IB.sycong_workspace_size
        bytes = query(Float64, 'C', 7, 65, IB.Fast())
        args = paired ? (A, U, V) : (A, U)
        @test_throws ArgumentError f('U', 'C', 'L', 1, args..., 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        compare_call(f, 'U', 'C', 'L', 1, args..., 0, C, zeros(UInt8, bytes))
    end
end

@testitem "Fast congruences: bounds and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!, IB.pocong!),
            alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, 7, 257) >=
                  IB.rounding_depth(f, alg, T, 7, 257)
        end
        # The small routes: two products of inner dimension m from zero.
        for (m, n) in ((3, 3), (8, 8), (64, 16), (16, 64)), f in (IB.sycong!, IB.hecong!)
            @test IB.rounding_depth(f, IB.Fast(), T, m, n) >=
                  IB.rounding_depth(IB.gemm!, IB.Reference(), T, n, m, m) +
                  IB.rounding_depth(IB.gemm!, IB.Reference(), T, n, n, m)
        end
        M, W = Matrix{T}, Vector{UInt8}
        for f in (IB.sycong!, IB.hecong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, Int, M, W, typeof(IB.Fast())))
        end
        for f in (IB.sy2cong!, IB.he2cong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, M, Int, M, W, typeof(IB.Fast())))
        end
        @test isempty(allocations(IB.pocong!, Char, Char, Int, M, M, Int, M, W, typeof(IB.Fast())))
        for S in (Symmetric{T,M}, Hermitian{T,M})
            @test isempty(allocations(IB.congruence!, Int, S, M, Int, S, W, typeof(IB.Fast())))
        end
    end
end

@testitem "Fast congruences: shape routes" tags = [:other] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261031)
    # The route at the edges of each threshold.
    route = IB.congruence_fast_route
    split(T, left, m, n) = route(T, left, m, n) === :split
    for T in (Float32, Float64)
        @test split(T, true, 256, 32) && !split(T, true, 255, 31) && !split(T, true, 256, 33)
        @test split(T, true, 512, 128) && !split(T, true, 511, 127) &&
              !split(T, true, 512, 129)
        @test split(T, true, 1024, 512) && !split(T, true, 1023, 511) &&
              !split(T, true, 1024, 513)
    end
    for T in (ComplexF32, ComplexF64)
        @test split(T, true, 128, 32) && !split(T, true, 127, 31) && !split(T, true, 128, 33)
        @test split(T, true, 256, 128) && !split(T, true, 255, 127) &&
              !split(T, true, 256, 129)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test split(T, false, 128, 64) && !split(T, false, 127, 63) &&
              !split(T, false, 128, 65)
        @test !split(T, true, 8, 1100) && !split(T, false, 8, 1100)
    end
    # The small routes of a complex type at the edges of the two rules of the
    # composition, (a, b, c, d) for n >= a and m >= b or n >= c and m >= d;
    # real types take the tiles.
    for (T, left, (a, b, c, d)) in ((ComplexF32, false, (31, 44, 47, 24)),
                                    (ComplexF32, true, (36, 40, 47, 31)),
                                    (ComplexF64, false, (47, 44, 64, 24)),
                                    (ComplexF64, true, (31, 52, 47, 31)))
        for (n, m) in ((a, b), (c, d))
            @test route(T, left, m, n) === :composition
            @test route(T, left, m - 1, n) === :tiled
            @test route(T, left, m, n - 1) === :tiled
            @test route(real(T), left, m, n) === :tiled
        end
        @test route(T, left, 64, 64) === :composition
        @test route(T, left, 64, 23) === :tiled && route(T, left, 23, 64) === :tiled
    end
    # The column form of a real type: C of order at most 3, A of order 16 on.
    for T in (Float32, Float64), left in (false, true)
        @test route(T, left, 16, 3) === :columns && route(T, left, 64, 1) === :columns
        @test route(T, left, 15, 3) === :tiled && route(T, left, 16, 4) === :tiled
        @test route(T, left, 2, 2) === :direct && route(T, left, 65, 3) === :composition
        @test route(complex(T), left, 64, 1) === :tiled
    end
    # Each route against the reference composition within both bounds, with
    # the structure, quick-path and workspace rules, at and beside the edges.
    triangle(uc, i, j) = uc == 'U' ? i <= j : i >= j
    for T in (Float32, Float64, ComplexF32, ComplexF64), herm in (false, true),
        transposed in (true, false),
        (m, n) in (transposed ? ((256, 32), (256, 33), (128, 32), (127, 31), (8, 1100)) :
                   ((128, 64), (128, 65), (257, 64), (8, 1100)))
        T <: Real && herm && continue
        trans = transposed ? (herm ? 'C' : 'T') : 'N'
        f = herm ? IB.hecong! : IB.sycong!
        r = route(T, transposed, m, n)
        bytes = IB.sycong_workspace_size(T, trans, m, n, IB.Fast())
        @test bytes >= IB.sycong_workspace_size(T, trans, m, n, IB.default_gemm(T))
        r === :composition ||
            @test bytes >= IB.sycong_workspace_size(T, trans, m, n, IB.Split(IB.default_gemm(T)))
        D = IB.rounding_depth(f, IB.Fast(), T, m, n)
        Dref = IB.rounding_depth(f, IB.Reference(), T, m, n)
        @test D >= Dref
        r === :composition ||
            @test D >= IB.rounding_depth(f, IB.Split(IB.default_gemm(T)), T, m, n)
        for (ua, uc) in (('U', 'L'), ('L', 'U'))
            A = randn(rng, T, m, m)
            U = randn(rng, T, transposed ? (m, n) : (n, m))
            C0 = randn(rng, T, n, n)
            α, β = herm ? (0.75, -1.25) : (T(0.75), T(-1.25))
            ws = zeros(UInt8, bytes)
            got = f(uc, trans, ua, α, A, U, β, copy(C0), ws, IB.Fast())
            expected = f(uc, trans, ua, α, A, U, β, copy(C0),
                         zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n,
                                                               IB.Reference())),
                         IB.Reference())
            # Each route has the bits of the explicit algorithm it selects.
            d = r === :composition ? IB.default_gemm(T) : IB.Split(IB.default_gemm(T))
            @test isequal(got, f(uc, trans, ua, α, A, U, β, copy(C0),
                                 zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, d)), d))
            # |got - expected| <= (γ(D) + γ(Dref)) S, S in Float64 with a margin
            # for its own rounding.
            dense = [triangle(ua, i, j) ? A[i, j] : (herm ? conj(A[j, i]) : A[j, i])
                     for i in 1:m, j in 1:m]
            absA, absU = abs.(Float64.(abs.(dense))), Float64.(abs.(U))
            S = transposed ? abs(α) .* (transpose(absU) * absA * absU) :
                abs(α) .* (absU * absA * transpose(absU))
            S = (S .+ abs(β) .* Float64.(abs.(C0))) .* (1 + 1e-10)
            γ = Float64(gamma_bound(D, T) + gamma_bound(Dref, T))
            K = Float64(complex_factor(T, α, β))
            @test all(abs(got[i, j] - expected[i, j]) <= K * γ * S[i, j]
                      for j in 1:n for i in 1:n if triangle(uc, i, j))
            @test all(got[i, j] === C0[i, j] for j in 1:n for i in 1:n if !triangle(uc, i, j))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            # β == 0 does not read C; α == 0 does not read A or U.
            out = f(uc, trans, ua, α, A, U, 0, fill(T(NaN), n, n), ws, IB.Fast())
            @test all(triangle(uc, i, j) ? isfinite(out[i, j]) : isnan(out[i, j])
                      for j in 1:n for i in 1:n)
            out = f(uc, trans, ua, 0, fill(T(NaN), m, m), fill(T(NaN), size(U)), β,
                    copy(C0), ws, IB.Fast())
            b = herm ? real(T)(β) : β
            scaled = [triangle(uc, i, j) ? (herm && i == j ? T(b * real(C0[i, i])) : b * C0[i, j]) :
                      C0[i, j] for i in 1:n, j in 1:n]
            @test isapprox(out, scaled; rtol=4 * eps(real(T)))
            @test all(out[i, j] === C0[i, j] for j in 1:n for i in 1:n if !triangle(uc, i, j))
            # A short workspace raises before C is written.
            out = copy(C0)
            @test_throws ArgumentError f(uc, trans, ua, α, A, U, β, out,
                                         zeros(UInt8, bytes - 1), IB.Fast())
            @test isequal(out, C0)
        end
    end
    # Strided views take the same routes, with other layouts of the products.
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:(2size(M, 1)), 1:2:(2size(M, 2)))
    for T in (Float64, ComplexF64), (trans, m, n) in (('T', 256, 32), ('N', 128, 32))
        A = randn(rng, T, m, m)
        U = randn(rng, T, trans == 'N' ? (n, m) : (m, n))
        C0 = randn(rng, T, n, n)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, IB.Fast()))
        got = IB.sycong!('U', trans, 'L', 0.5, strided(A), strided(U), 0.25, strided(C0), ws,
                         IB.Fast())
        expected = IB.sycong!('U', trans, 'L', 0.5, A, U, 0.25, copy(C0), ws, IB.Fast())
        @test isapprox(got, expected; rtol=1e-12)
        @test all(got[i, j] === C0[i, j] for j in 1:n for i in (j + 1):n)
    end
end

@testsetup module SmallCongruenceRoutes
using InnerBLAS, LinearAlgebra, Test
export small_route_cases, small_route_accuracy
const IB = InnerBLAS
strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
triangle_of(C, uplo) = [(uplo == 'U' ? i <= j : i >= j) ? C[i, j] : zero(eltype(C))
                        for i in axes(C, 1), j in axes(C, 2)]
# The cases of the small routes for the element types `types`, with the
# helpers `h` of TestUtils; returns the set of the routes taken.
function small_route_cases(rng, types, h)
    # Every route and the orders around its thresholds: every order up to 17,
    # three times the 16 rows of the Float32 tile and the 6 columns of the
    # tiles, the edges of `congruence_fast_route` and `CONGRUENCE_FAST_ORDER`,
    # and orders of A and C apart. Each order takes two of the four pairs of
    # triangles, and the other triangle of A holds NaNs.
    square = [(k, k) for k in vcat(0:17, [23, 24, 25, 32, 33, 48, 49, 64, 65])]
    apart = [(1, 9), (9, 1), (3, 4), (4, 3), (2, 17), (32, 4), (32, 16), (33, 16), (32, 17),
             (64, 16), (64, 17), (16, 64), (65, 3), (23, 5), (24, 5), (5, 24), (6, 23),
             (24, 6), (7, 64), (31, 48), (32, 48), (48, 47), (44, 31), (40, 36),
             (24, 47), (52, 31), (60, 47), (64, 40), (64, 1), (64, 2), (48, 3), (16, 3),
             (15, 2), (17, 1), (33, 2), (16, 4)]
    routes = Set{Any}()
    for T in types, (m, n) in vcat(square, apart),
        f in (IB.sycong!, IB.hecong!)

        herm = f === IB.hecong! && T <: Complex
        uplos = isodd(m + n) ? (('U', 'U'), ('L', 'L')) : (('U', 'L'), ('L', 'U'))
        for trans in ('N', herm ? 'C' : 'T'), (ua, uc) in uplos
            left = trans != 'N'
            push!(routes, IB.congruence_fast_route(T, left, m, n))
            A = h.test_randn(rng, T, m, m)
            for j in 1:m, i in 1:m
                (ua == 'U' ? i > j : i < j) && (A[i, j] = T(NaN))
            end
            U = left ? h.test_randn(rng, T, m, n) : h.test_randn(rng, T, n, m)
            C0 = h.test_randn(rng, T, n, n)
            α = herm || T <: Real ? 0.75 : T(0.75 + 0.25im)
            β = herm || T <: Real ? -0.5 : T(-0.5 + 0.125im)
            ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, IB.Fast()))
            reference_ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n))
            # The default composition within the bounds of both depths, with
            # the other triangle of C untouched and a real diagonal of hecong!.
            got = f(uc, trans, ua, α, A, U, β, copy(C0), ws, IB.Fast())
            expected = f(uc, trans, ua, α, A, U, β, copy(C0), reference_ws)
            D = IB.rounding_depth(f, IB.Fast(), T, m, n)
            Dref = IB.rounding_depth(f, IB.default_gemm(T), T, m, n)
            dense = [(ua == 'U' ? i <= j : i >= j) ? A[i, j] : (herm ? conj(A[j, i]) : A[j, i])
                     for i in 1:m, j in 1:m]
            absA, absU = Float64.(abs.(dense)), Float64.(abs.(U))
            S = left ? transpose(absU) * absA * absU : absU * absA * transpose(absU)
            S = (abs(α) .* S .+ abs(β) .* Float64.(abs.(C0))) .* (1 + 1e-10)
            γ = Float64(h.gamma_bound(D, T) + h.gamma_bound(Dref, T))
            K = Float64(h.complex_factor(T, α, β))
            inside(i, j) = uc == 'U' ? i <= j : i >= j
            @test all(abs(got[i, j] - expected[i, j]) <= K * γ * S[i, j]
                      for j in 1:n for i in 1:n if inside(i, j))
            @test h.bits_equal(got - triangle_of(got, uc), C0 - triangle_of(C0, uc))
            herm && @test all(i -> iszero(imag(got[i, i])), 1:n)
            # The tiles and their column form give the bits of `gemm3!` with
            # the order 'L' and the dense matrix of A, a real diagonal for
            # hecong!.
            if IB.congruence_fast_route(T, left, m, n) in (:tiled, :columns)
                herm && for i in 1:m
                    dense[i, i] = real(dense[i, i])
                end
                tu = herm ? 'C' : 'T'
                tv, tw = left ? (tu, 'N') : ('N', tu)
                C3 = copy(C0)
                IB.gemm3!('L', tv, tw, α, U, dense, U, β, C3,
                          zeros(UInt8, IB.gemm3_workspace_size(T, 'L', n, m, m, n)))
                herm && for i in 1:n
                    C3[i, i] = real(C3[i, i])
                end
                @test h.bits_equal(triangle_of(got, uc), triangle_of(C3, uc))
            else
                # The loops and the composition give the bits of the default.
                @test h.bits_equal(got, expected)
            end
            # Strided views give the bits of the dense arrays, and β == 0 does
            # not read C.
            nan = fill(T(NaN), n, n)
            dense_call = f(uc, trans, ua, α, A, U, 0, copy(nan), ws, IB.Fast())
            got = f(uc, trans, ua, α, strided(A), strided(U), 0, strided(copy(nan)), ws,
                    IB.Fast())
            @test h.bits_equal(collect(got), dense_call)
            @test all(inside(i, j) ? isfinite(dense_call[i, j]) : isnan(dense_call[i, j])
                      for j in 1:n for i in 1:n)
            got = f(uc, trans, ua, α, strided(A), strided(U), β, strided(copy(C0)), ws,
                    IB.Fast())
            @test h.bits_equal(collect(got), f(uc, trans, ua, α, A, U, β, copy(C0), ws, IB.Fast()))
            # α == 0 reads neither A nor U.
            got = f(uc, trans, ua, 0, fill(T(NaN), size(A)), fill(T(NaN), size(U)), β,
                    copy(C0), ws, IB.Fast())
            @test h.bits_equal(got, f(uc, trans, ua, 0, A, U, β, copy(C0), reference_ws))
        end
    end
    return routes
end

# The accuracy query bounds every small route of the element types `types`,
# against a higher precision.
function small_route_accuracy(rng, types, h)
    worst = h.WorstRatios()
    for T in types,
        (m, n) in ((3, 3), (2, 3), (9, 12), (64, 16), (24, 24), (40, 40), (48, 3)),
        f in (IB.sycong!, IB.hecong!), trans in ('N', 'C'), uplo in ('U', 'L')

        herm = f === IB.hecong! && T <: Complex
        T <: Complex && !herm && trans == 'C' && continue
        A = h.test_randn(rng, T, m, m)
        U = trans == 'N' ? h.test_randn(rng, T, n, m) : h.test_randn(rng, T, m, n)
        C0 = h.test_randn(rng, T, n, n)
        α, β = 0.75, -1.25
        ws = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, IB.Fast()))
        got = f(uplo, trans, uplo, α, A, U, β, copy(C0), ws, IB.Fast())
        Ab = h.to_reference(dense_symmetric(A, uplo, herm))
        Ub = h.to_reference(U)
        opU = herm ? Ub' : transpose(Ub)
        exact = trans == 'N' ? α .* (Ub * Ab * opU) : α .* (opU * Ab * Ub)
        exact = exact .+ β .* h.to_reference(C0)
        herm && for i in 1:n
            exact[i, i] = real(exact[i, i])
        end
        absU = abs.(Ub)
        S = trans == 'N' ? abs(α) .* (absU * abs.(Ab) * transpose(absU)) :
            abs(α) .* (transpose(absU) * abs.(Ab) * absU)
        S = S .+ abs(β) .* abs.(h.to_reference(C0))
        D = IB.rounding_depth(f, IB.Fast(), T, m, n)
        @test D >= IB.rounding_depth(f, IB.default_gemm(T), T, m, n)
        bound = h.product_bound(S, D, h.complex_factor(T, α, β), 2m + 4, T)
        ratio = h.error_ratio(triangle_of(got, uplo), triangle_of(exact, uplo),
                              triangle_of(bound, uplo) .+ (bound .== 0))
        @test h.record!(worst, (nameof(f), T), ratio) <= 1
    end
    h.report(worst, "Fast small congruence")
    return nothing
end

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
end

@testitem "Fast congruences: small routes of real types and allocation" tags = [:other, :allocation] setup = [TestUtils, SmallCongruenceRoutes] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(20261031)
    h = (; test_randn, bits_equal, gamma_bound, complex_factor, to_reference, product_bound,
         error_ratio, record!, report, WorstRatios)
    @test small_route_cases(rng, (Float32, Float64), h) ==
          Set{Any}([:direct, :tiled, :columns, :composition])
    small_route_accuracy(rng, (Float32, Float64), h)
    # The workspace query of every route is required, and a mixed element
    # type takes the reference composition within it.
    for (m, n) in ((2, 3), (8, 8), (20, 20), (40, 40))
        bytes = IB.sycong_workspace_size(Float32, 'N', m, n, IB.Fast())
        C = zeros(Float32, n, n)
        @test_throws ArgumentError IB.hecong!('U', 'N', 'U', 1, ones(Float32, m, m),
                                              ones(Float32, n, m), 0, C,
                                              zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
    end
    A, U = ones(Float32, 5, 5), ones(5, 4)
    ws = zeros(UInt8, IB.sycong_workspace_size(Float64, 'T', 5, 4, IB.Fast()))
    @test IB.sycong!('U', 'T', 'U', 1, A, U, 0, zeros(4, 4), ws, IB.Fast()) ==
          IB.sycong!('U', 'T', 'U', 1, A, U, 0, zeros(4, 4), ws, IB.Reference())
    M, W = Matrix{Float32}, Vector{UInt8}
    V = typeof(view(zeros(Float32, 4, 4), 1:2:4, 1:2:4))
    for f in (IB.sycong!, IB.hecong!), X in (M, V)
        @test isempty(allocations(f, Char, Char, Char, Float64, X, X, Float64, X, W,
                                  typeof(IB.Fast())))
    end
end

@testitem "Fast congruences: small routes of ComplexF32" tags = [:other] setup = [TestUtils, SmallCongruenceRoutes] begin
    using StableRNGs
    assert_fp_environment()
    rng = StableRNG(20261101)
    h = (; test_randn, bits_equal, gamma_bound, complex_factor, to_reference, product_bound,
         error_ratio, record!, report, WorstRatios)
    @test small_route_cases(rng, (ComplexF32,), h) == Set{Any}([:direct, :tiled, :composition])
    small_route_accuracy(rng, (ComplexF32,), h)
end

@testitem "Fast congruences: small routes of ComplexF64" tags = [:other] setup = [TestUtils, SmallCongruenceRoutes] begin
    using StableRNGs
    assert_fp_environment()
    rng = StableRNG(20261102)
    h = (; test_randn, bits_equal, gamma_bound, complex_factor, to_reference, product_bound,
         error_ratio, record!, report, WorstRatios)
    @test small_route_cases(rng, (ComplexF64,), h) == Set{Any}([:direct, :tiled, :composition])
    small_route_accuracy(rng, (ComplexF64,), h)
end

@testitem "Fast congruences: small routes of complex types and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    # The workspace query of every route is required.
    for (m, n) in ((2, 3), (8, 8), (20, 20), (40, 40))
        bytes = IB.sycong_workspace_size(ComplexF64, 'N', m, n, IB.Fast())
        C = zeros(ComplexF64, n, n)
        @test_throws ArgumentError IB.hecong!('U', 'N', 'U', 1, ones(ComplexF64, m, m),
                                              ones(ComplexF64, n, m), 0, C,
                                              zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
    end
    M, W = Matrix{ComplexF64}, Vector{UInt8}
    V = typeof(view(zeros(ComplexF64, 4, 4), 1:2:4, 1:2:4))
    for f in (IB.sycong!, IB.hecong!), X in (M, V)
        @test isempty(allocations(f, Char, Char, Char, Float64, X, X, Float64, X, W,
                                  typeof(IB.Fast())))
    end
end
