@testitem "Fast congruences: selection and structure" begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        @test isequal(a[1:(end - 1)], b[1:(end - 1)])
    end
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
                             IB.sy2cong_workspace_size(T, trans, m, n, IB.Fast())))
        f, g = herm ? (IB.hecong!, IB.he2cong!) : (IB.sycong!, IB.sy2cong!)
        compare_call(f, uc, trans, ua, 0.7, A, U, 0, C, ws)
        compare_call(g, uc, trans, ua, 0.7, A, U, V, 0, C, ws)
        out = f(uc, trans, ua, 0.7, A, U, 0, copy(C), ws, IB.Fast())
        @test all((uc == 'U' ? i <= j : i >= j) ? isfinite(out[i, j]) :
                  isnan(out[i, j]) for j in 1:n for i in 1:n)
        herm && @test all(iszero, imag.(diag(out)))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Int, BigFloat, Float64, ComplexF64), f in (IB.sycong!, IB.hecong!)
        A, U, C = ones(T, 3, 3), ones(T, 3, 2), zeros(T, 2, 2)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'C', 3, 2, IB.Fast()))
        compare_call(f, 'l', f === IB.sycong! ? 't' : 'c', 'u', 1,
                     strided(A), strided(U), 0, strided(C), ws)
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
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'C', 7, 3, IB.Fast()))
        compare_call(IB.congruence!, 0.7, A, U, 0, C, ws)
        basis = wrap === Hermitian ? adjoint(copy(U')) : transpose(copy(transpose(U)))
        ws_basis = zeros(UInt8, IB.sycong_workspace_size(T, 'N', 7, 3, IB.Fast()))
        compare_call(IB.congruence!, 0.7, A, basis, 0, C, ws_basis)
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

@testitem "Fast congruences: bounds and allocation" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!, IB.pocong!),
            alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, 7, 257) >=
                  IB.rounding_depth(f, alg, T, 7, 257)
        end
        M, W = Matrix{T}, Vector{UInt8}
        for f in (IB.sycong!, IB.hecong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, Int, M, W, IB.Fast))
        end
        for f in (IB.sy2cong!, IB.he2cong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, M, Int, M, W, IB.Fast))
        end
        @test isempty(allocations(IB.pocong!, Char, Char, Int, M, M, Int, M, W, IB.Fast))
        for S in (Symmetric{T,M}, Hermitian{T,M})
            @test isempty(allocations(IB.congruence!, Int, S, M, Int, S, W, IB.Fast))
        end
    end
end

@testitem "Fast congruences: shape routes" setup = [TestUtils] begin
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
