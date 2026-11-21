# Tests of Fast with a profile: `Fast(Tuned())` and `Fast(p)` for a
# `GemmProfile` p take the selections and routes of `Fast()` with the tiles of
# the profile, and give the bits of `Fast()`, whose kc every profile shares.

@testitem "Fast profile: construction and resolution" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    fast = IB.Fast()
    @test fast isa IB.Fast{Nothing}
    @test isbitstype(typeof(fast))
    @test fast === IB.Fast(nothing)
    tuned = IB.Fast(IB.Tuned(); qr_crossover=7, trmm_pack_order=3, gemv_batch_rows=65,
                    gemm_dots_max=16)
    @test tuned isa IB.Fast{IB.Tuned}
    @test tuned isa IB.Fast
    @test (tuned.qr_crossover, tuned.trmm_pack_order, tuned.trmm_pack_columns,
           tuned.gemv_batch_rows, tuned.gemm_dots_max) == (7, 3, 128, 65, 16)
    @test IB.with_policy_profile(tuned, nothing) ===
          IB.Fast(; qr_crossover=7, trmm_pack_order=3, gemv_batch_rows=65, gemm_dots_max=16)
    @test_throws ArgumentError IB.Fast(IB.Tuned(); qr_crossover=-1)
    @test_throws MethodError IB.Fast(IB.Reference())
    # The profile of an element type without tiles holds Reference, whose gemm!
    # does not give the bits of Fast().
    @test_throws ArgumentError IB.Fast(IB.gemm_profile(Float16, :avx2))
    p = IB.gemm_profile(Float64, :avx2)
    @test IB.Fast(p) isa IB.Fast{typeof(p)}
    # A profile with another kc changes the association of the products.
    packed = typeof(p.packed)(p.packed.mc, 2 * IB.PROFILE_KC, p.packed.nc)
    q = IB.GemmProfile(:avx2, p.unpacked, packed, p.unpacked,
                       IB.GEMM_THRESHOLDS.default.Float64, IB.TRSM_THRESHOLDS.default.Float64)
    @test_throws ArgumentError IB.Fast(q)
    r = IB.GemmProfile(:avx2, p.unpacked, p.packed, p.bysize, IB.Sided(p.trsm.left, q.trsm.right))
    @test_throws ArgumentError IB.Fast(r)
    r = IB.GemmProfile(:avx2, p.unpacked, p.packed, p.bysize, IB.Sided(p.trsm.left, IB.Reference()))
    @test_throws ArgumentError IB.Fast(r)
    # Fast() resolves to the defaults at compile time.
    for T in (Float32, ComplexF64)
        d = IB.default_gemm(T)
        @test (@inferred IB.fast_tiles(fast, d, T)) === d
        @test (@inferred IB.fast_tiles(IB.Fast(p), d, T)) === p.bysize
        @test (@inferred IB.fast_tiles(IB.Fast(p), IB.default_trsm(T), T)) === p.trsm
        @test (@inferred IB.fast_triangular(IB.Fast(p), IB.default_triangular(T), T)) ===
              p.bysize
        b = IB.fast_tiles(IB.Fast(p), IB.default_potrf(T), T)
        @test b.update === p.bysize && b.solve === p.trsm
        @test b.nb == IB.default_potrf(T).nb
        # The inverses also take the profile's BySize as the panel.
        v = IB.fast_inversion(IB.Fast(p), IB.default_trtri(T), T)
        @test v.update === p.bysize && v.solve === p.trsm && v.panel === p.bysize
        @test IB.fast_inversion(fast, IB.default_trtri(T), T) === IB.default_trtri(T)
        # Other defaults and the reference fallback stay.
        @test IB.fast_tiles(IB.Fast(p), IB.Reference(), T) === IB.Reference()
        @test IB.fast_tiles(IB.Fast(p), IB.default_triangular(T), T) ===
              IB.default_triangular(T)
        @test IB.fast_tiles(tuned, d, T) === IB.tuned_profile(T).bysize
        @test IB.fast_tiles(tuned, IB.default_trsm(T), T) === IB.tuned_profile(T).trsm
    end
    # The roles of Blocked and Sided resolve with the profile.
    r = IB.resolve_factorization(IB.potrf!, IB.Blocked(16, tuned, tuned), Float64)
    @test r.update === IB.tuned_profile(Float64).bysize
    @test r.solve === IB.tuned_profile(Float64).trsm
    # A profile of one BLAS type gives the bits of Fast() for another.
    rng = StableRNG(20261034)
    T = ComplexF32
    A, B, C = test_randn(rng, T, 20, 300), test_randn(rng, T, 300, 9), test_randn(rng, T, 20, 9)
    L = tril(test_randn(rng, T, 20, 20)) + T(20) * I
    ws = zeros(UInt8, max(IB.gemm_workspace_size(T, 20, 9, 300, IB.Fast(p)),
                          IB.gemm_workspace_size(T, 20, 9, 300, fast),
                          IB.trsm_workspace_size(T, 'L', 20, 9, IB.Fast(p)),
                          IB.trsm_workspace_size(T, 'L', 20, 9, fast)))
    @test bits_equal(IB.gemm!('N', 'N', 1, A, B, 0.5, copy(C), ws, IB.Fast(p)),
                     IB.gemm!('N', 'N', 1, A, B, 0.5, copy(C), ws, fast))
    @test bits_equal(IB.trsm!('L', 'L', 'N', 'N', 1, L, copy(C), ws, IB.Fast(p)),
                     IB.trsm!('L', 'L', 'N', 'N', 1, L, copy(C), ws, fast))
end

@testitem "Fast profile: the bits and workspace of Fast()" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_type(::Type{T}) where {T}
        rng = StableRNG(20261031)
        fast = IB.Fast()
        profile = IB.tuned_profile(T)
        α, β = real(T)(0.75), real(T)(-0.5)
        for alg in (IB.Fast(IB.Tuned()), IB.Fast(profile))
            # The products, with and without a workspace, beyond kc.
            m, n, k = 70, 45, IB.PROFILE_KC + 44
            A, B, C = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
            bytes = IB.gemm_workspace_size(T, m, n, k, alg)
            @test bytes == IB.gemm_workspace_size(T, m, n, k, profile.bysize)
            @test IB.gemm_workspace_size(T, alg) == IB.gemm_workspace_size(T, profile.bysize)
            ws, wd = zeros(UInt8, bytes), zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, fast))
            for ta in ('N', 'C')
                X = ta == 'N' ? A : copy(A')
                @test bits_equal(IB.gemm!(ta, 'N', α, X, B, β, copy(C), ws, alg),
                                 IB.gemm!(ta, 'N', α, X, B, β, copy(C), wd, fast))
                @test bits_equal(IB.gemm!(ta, 'N', α, X, B, β, copy(C), alg),
                                 IB.gemm!(ta, 'N', α, X, B, β, copy(C), fast))
            end
            S = test_randn(rng, T, m, m)
            ws = zeros(UInt8, IB.symm_workspace_size(T, 'L', m, n, alg))
            wd = zeros(UInt8, IB.symm_workspace_size(T, 'L', m, n, fast))
            for f in (IB.symm!, IB.hemm!)
                @test bits_equal(f('L', 'U', α, S, C, β, copy(C), ws, alg),
                                 f('L', 'U', α, S, C, β, copy(C), wd, fast))
            end
            Q = test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, alg))
            wd = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, fast))
            @test bits_equal(IB.gemmt!('L', 'C', 'N', α, B, B, β, copy(Q), ws, alg),
                             IB.gemmt!('L', 'C', 'N', α, B, B, β, copy(Q), wd, fast))
            for (f, t) in ((IB.syrk!, 'T'), (IB.herk!, 'C'))
                @test bits_equal(f('U', t, α, B, β, copy(Q), ws, alg),
                                 f('U', t, α, B, β, copy(Q), wd, fast))
            end
            for (f, t) in ((IB.syr2k!, 'T'), (IB.her2k!, 'C'))
                @test bits_equal(f('U', t, α, B, B, β, copy(Q), ws, alg),
                                 f('U', t, α, B, B, β, copy(Q), wd, fast))
            end
            # The solves, the triangular product, its packing rule and the
            # factor solves.
            L = tril(test_randn(rng, T, m, m)) + T(4m) * I
            for side in ('L', 'R')
                X = side == 'L' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
                bytes = IB.trsm_workspace_size(T, side, size(X)..., alg)
                @test bytes == IB.trsm_workspace_size(T, side, size(X)..., profile.trsm)
                ws = zeros(UInt8, bytes)
                wd = zeros(UInt8, IB.trsm_workspace_size(T, side, size(X)..., fast))
                @test bits_equal(IB.trsm!(side, 'L', 'N', 'N', α, L, copy(X), ws, alg),
                                 IB.trsm!(side, 'L', 'N', 'N', α, L, copy(X), wd, fast))
                @test bits_equal(IB.trsm!(side, 'L', 'C', 'U', α, L, copy(X), alg),
                                 IB.trsm!(side, 'L', 'C', 'U', α, L, copy(X), fast))
                ws = zeros(UInt8, IB.trmm_workspace_size(T, side, size(X)..., alg))
                wd = zeros(UInt8, IB.trmm_workspace_size(T, side, size(X)..., fast))
                for t in ('N', 'T', 'C')
                    @test bits_equal(IB.trmm!(side, 'L', t, 'N', α, L, copy(X), ws, alg),
                                     IB.trmm!(side, 'L', t, 'N', α, L, copy(X), wd, fast))
                    @test bits_equal(IB.trmm!(side, 'L', t, 'N', α, L, copy(X), alg),
                                     IB.trmm!(side, 'L', t, 'N', α, L, copy(X), fast))
                end
            end
            P = L * L'
            F = first(IB.potrf!('L', copy(P)))
            Y = test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.potrs_workspace_size(T, m, n, alg))
            @test bits_equal(IB.potrs!('L', F, copy(Y), ws, alg), IB.potrs!('L', F, copy(Y), fast))
            ipiv = zeros(Int, m)
            G = first(IB.getrf!(copy(S) + T(4m) * I, ipiv))
            ws = zeros(UInt8, IB.getrs_workspace_size(T, m, n, alg))
            @test bits_equal(IB.getrs!('C', G, ipiv, copy(Y), ws, alg),
                             IB.getrs!('C', G, ipiv, copy(Y), fast))
            # The factorizations, inverses, QR and the other compositions with
            # their profile roles, for one type to bound the compilation.
            T === Float64 || continue
            N = 150
            P = Matrix(Hermitian(test_randn(rng, T, N, N))) + T(2N) * I
            ws = zeros(UInt8, IB.potrf_workspace_size(T, N, alg))
            wd = zeros(UInt8, IB.potrf_workspace_size(T, N, fast))
            @test all(map(bits_equal, IB.potrf!('U', copy(P), ws, alg),
                                 IB.potrf!('U', copy(P), wd, fast)))
            @test all(map(bits_equal, IB.potrf!('U', copy(P), alg), IB.potrf!('U', copy(P), fast)))
            ws = zeros(UInt8, IB.getrf_workspace_size(T, N, N, alg))
            wd = zeros(UInt8, IB.getrf_workspace_size(T, N, N, fast))
            p1, p2 = zeros(Int, N), zeros(Int, N)
            @test all(map(bits_equal, IB.getrf!(copy(P), p1, ws, alg),
                                 IB.getrf!(copy(P), p2, wd, fast)))
            @test p1 == p2
            ws = zeros(UInt8, IB.trtri_workspace_size(T, N, alg))
            wd = zeros(UInt8, IB.trtri_workspace_size(T, N, fast))
            for u in ('L', 'U')
                S0 = u == 'L' ? tril(P) : triu(P)
                @test all(map(bits_equal, IB.trtri!(u, 'N', copy(S0), ws, alg),
                                     IB.trtri!(u, 'N', copy(S0), wd, fast)))
                @test all(map(bits_equal, IB.trtri!(u, 'N', copy(S0), alg),
                                     IB.trtri!(u, 'N', copy(S0), fast)))
            end
            ws = zeros(UInt8, IB.potri_workspace_size(T, N, alg))
            wd = zeros(UInt8, IB.potri_workspace_size(T, N, fast))
            for u in ('L', 'U')
                F1 = first(IB.potrf!(u, copy(P)))
                @test all(map(bits_equal, IB.potri!(u, copy(F1), ws, alg),
                                     IB.potri!(u, copy(F1), wd, fast)))
                @test all(map(bits_equal, IB.potri!(u, copy(F1), alg),
                                     IB.potri!(u, copy(F1), fast)))
            end
            ws = zeros(UInt8, IB.geqrf_workspace_size(T, N, 100, alg))
            wd = zeros(UInt8, IB.geqrf_workspace_size(T, N, 100, fast))
            t1, t2 = zeros(T, 100), zeros(T, 100)
            @test all(map(bits_equal, IB.geqrf!(P[:, 1:100], t1, ws, alg),
                                 IB.geqrf!(P[:, 1:100], t2, wd, fast)))
            # The weighted and triple products and the generalized reduction.
            d = test_randn(rng, real(T), k)
            ws = zeros(UInt8, IB.gemmw_workspace_size(T, m, n, k, alg))
            wd = zeros(UInt8, IB.gemmw_workspace_size(T, m, n, k, fast))
            @test bits_equal(IB.gemmw!('N', 'N', α, A, d, B, β, copy(C), ws, alg),
                             IB.gemmw!('N', 'N', α, A, d, B, β, copy(C), wd, fast))
            ws = zeros(UInt8, IB.gemm3_workspace_size(T, 'L', m, m, k, n, alg))
            wd = zeros(UInt8, IB.gemm3_workspace_size(T, 'L', m, m, k, n, fast))
            @test bits_equal(IB.gemm3!('L', 'N', 'N', α, S, A, B, β, copy(C), ws, alg),
                             IB.gemm3!('L', 'N', 'N', α, S, A, B, β, copy(C), wd, fast))
            for itype in (1, 2)
                ws = zeros(UInt8, IB.hegst_workspace_size(T, itype, N, alg))
                wd = zeros(UInt8, IB.hegst_workspace_size(T, itype, N, fast))
                F0 = first(IB.potrf!('L', copy(P)))
                @test bits_equal(IB.hegst!(itype, 'L', copy(P), F0, ws, alg),
                                 IB.hegst!(itype, 'L', copy(P), F0, wd, fast))
            end
        end
    end
    for T in (Float64, ComplexF32)
        Base.invokelatest(check_type, T)
    end
end

@testitem "Fast profile: congruence routes" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    function check_type(::Type{T}) where {T}
        rng = StableRNG(20261032)
        fast = IB.Fast()
        profile = IB.tuned_profile(T)
        α, β = real(T)(0.75), real(T)(-0.5)
        f, g = T <: Real ? (IB.sycong!, IB.sy2cong!) : (IB.hecong!, IB.he2cong!)
        t = T <: Real ? 'T' : 'C'
        switched = 0
        for alg in (IB.Fast(IB.Tuned()), IB.Fast(profile))
            # A small route, small orders where a profile takes the composition,
            # the composition, and the split form of a tall basis.
            for (m, n) in ((9, 26), (40, 40), (56, 56), (300, 97), (600, 70)),
                trans in ('N', t)
                left = trans != 'N'
                route = IB.congruence_fast_route(T, left, m, n, true)
                # Where the profile takes the composition and Fast() a small
                # route, the call gives the bits of the default call.
                default = route === :composition &&
                          IB.congruence_fast_route(T, left, m, n) !== :composition
                switched += default
                inner = route === :split ? IB.Split(profile.bysize) : profile.bysize
                bytes = IB.sycong_workspace_size(T, trans, m, n, alg)
                route === :composition &&
                    @test bytes == IB.panel_workspace_size(T, trans, m, n, profile.bysize,
                                                           IB.FAST_CONGRUENCE_PANEL)
                route === :split &&
                    @test bytes >= IB.sycong_workspace_size(T, trans, m, n, inner)
                ws = zeros(UInt8, bytes)
                ref = default ? IB.default_gemm(T) : fast
                wd = zeros(UInt8, IB.sycong_workspace_size(T, trans, m, n, ref))
                A = test_randn(rng, T, m, m)
                U = test_randn(rng, T, (left ? (m, n) : (n, m))...)
                C = test_randn(rng, T, n, n)
                for (uc, ua) in (('U', 'L'), ('L', 'U'))
                    @test bits_equal(f(uc, trans, ua, α, A, U, β, copy(C), ws, alg),
                                     f(uc, trans, ua, α, A, U, β, copy(C), wd, ref))
                end
                Cn = fill(T(NaN), n, n)
                @test bits_equal(f('L', trans, 'U', α, A, U, 0, copy(Cn), ws, alg),
                                 f('L', trans, 'U', α, A, U, 0, copy(Cn), wd, ref))
                @test_throws ArgumentError f('L', trans, 'U', α, A, U, β, copy(C),
                                             zeros(UInt8, bytes - 1), alg)
                @test IB.rounding_depth(f, alg, T, m, n) == IB.rounding_depth(f, fast, T, m, n)
                # The split form with the profile gives the bits of Split(Fast()).
                split = IB.Split(alg)
                s = IB.sycong_workspace_size(T, trans, m, n, split)
                @test s == IB.sycong_workspace_size(T, trans, m, n, IB.Split(profile.bysize))
                sd = IB.sycong_workspace_size(T, trans, m, n, IB.Split(fast))
                @test bits_equal(f('U', trans, 'L', α, A, U, β, copy(C), zeros(UInt8, s), split),
                                 f('U', trans, 'L', α, A, U, β, copy(C), zeros(UInt8, sd),
                                   IB.Split(fast)))
                @test IB.rounding_depth(f, split, T, m, n) ==
                      IB.rounding_depth(f, IB.Split(fast), T, m, n)
                V = test_randn(rng, T, size(U)...)
                ws = zeros(UInt8, IB.sy2cong_workspace_size(T, trans, m, n, alg))
                wd = zeros(UInt8, IB.sy2cong_workspace_size(T, trans, m, n, fast))
                @test bits_equal(g('U', trans, 'L', α, A, U, V, β, copy(C), ws, alg),
                                 g('U', trans, 'L', α, A, U, V, β, copy(C), wd, fast))
            end
            m, n = 120, 50
            F = first(IB.potrf!('L', Matrix(Hermitian(test_randn(rng, T, m, m))) + T(2m) * I))
            U, C = test_randn(rng, T, m, n), test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.pocong_workspace_size(T, m, n, alg))
            wd = zeros(UInt8, IB.pocong_workspace_size(T, m, n, fast))
            @test bits_equal(IB.pocong!('U', 'L', α, F, U, β, copy(C), ws, alg),
                             IB.pocong!('U', 'L', α, F, U, β, copy(C), wd, fast))
        end
        @test switched > 0
    end
    for T in (Float64, ComplexF32)
        Base.invokelatest(check_type, T)
    end
    # Mixed element types take the composition of the reference, as with Fast().
    rng = StableRNG(20261033)
    A, U = test_randn(rng, Float32, 4, 4), test_randn(rng, Float64, 4, 3)
    ws = zeros(UInt8, IB.sycong_workspace_size(Float64, 'T', 4, 3, IB.Fast(IB.Tuned())))
    @test bits_equal(IB.sycong!('U', 'T', 'U', 1.0, A, U, 0.5, ones(3, 3), ws,
                                IB.Fast(IB.Tuned())),
                     IB.sycong!('U', 'T', 'U', 1.0, A, U, 0.5, ones(3, 3), ws, IB.Fast()))
end

@testitem "Fast profile: no allocation through a function barrier" tags = [:other, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra
    const IB = InnerBLAS
    function check_allocations(::Type{T}) where {T}
        M, W = Matrix{T}, Vector{UInt8}
        P = typeof(IB.Fast(IB.tuned_profile(T)))
        R = real(T)
        f = T <: Real ? IB.sycong! : IB.hecong!
        @test isempty(allocations(f, Char, Char, Char, R, M, M, R, M, W, P))
        if T <: Real
            @test isempty(allocations(IB.gemm!, Char, Char, R, M, M, R, M, W, P))
            @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, R, M, M, W, P))
            @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, R, M, M, W, P))
            @test isempty(allocations(IB.potrf!, Char, M, W, P))
            @test isempty(allocations(IB.trmm_workspace_size, Type{T}, Char, Int, Int, P))
            @test isempty(allocations(IB.potrf_workspace_size, Type{T}, Int, P))
            # The inverses take the profile's BySize as the panel.
            @test isempty(allocations(IB.trtri!, Char, Char, M, W, P))
            @test isempty(allocations(IB.potri!, Char, M, W, P))
            @test isempty(allocations(IB.trtri_workspace_size, Type{T}, Int, P))
            @test isempty(allocations(IB.potri_workspace_size, Type{T}, Int, P))
        end
        # Fast(Tuned()) resolves through the boxed profile; dynamic dispatch can
        # allocate small boxes of scalars, results and the policy, not the
        # algorithms of the profile, which take up to 1.5 KB each.
        A, U, C = Matrix{T}(I, 80, 80), Matrix{T}(I, 70, 80), zeros(T, 70, 70)
        # A tall basis of 30 columns takes the split route for both types.
        S, V, E = Matrix{T}(I, 300, 300), Matrix{T}(I, 300, 30), zeros(T, 30, 30)
        D, L = zeros(T, 80, 80), Matrix{T}(I, 80, 80)
        P0 = Matrix{T}(4I, 80, 80)
        tuned = IB.Fast(IB.Tuned())
        t = T <: Real ? 'T' : 'C'
        ws = zeros(UInt8, max(IB.sycong_workspace_size(T, 'N', 80, 70, tuned),
                             IB.sycong_workspace_size(T, t, 300, 30, tuned),
                             IB.sycong_workspace_size(T, t, 300, 30, IB.Split(tuned)),
                             IB.gemm_workspace_size(T, 80, 80, 80, tuned),
                             IB.trmm_workspace_size(T, 'L', 80, 80, tuned),
                             IB.potrf_workspace_size(T, 80, tuned),
                             IB.getrf_workspace_size(T, 80, 80, tuned),
                             IB.geqrf_workspace_size(T, 80, 80, tuned),
                             IB.trtri_workspace_size(T, 80, tuned),
                             IB.potri_workspace_size(T, 80, tuned)))
        alpha, beta = Ref(R(0.75)), Ref(R(0.25))
        tau, ipiv = zeros(T, 80), zeros(Int, 80)
        cong() = f('U', 'N', 'U', alpha[], A, U, beta[], C, ws, tuned)
        @test IB.congruence_fast_route(T, true, 300, 30) === :split
        split() = f('U', t, 'U', alpha[], S, V, beta[], E, ws, tuned)
        splitalg() = f('U', t, 'U', alpha[], S, V, beta[], E, ws, IB.Split(tuned))
        gemm() = IB.gemm!('N', 'N', alpha[], A, A, beta[], D, ws, tuned)
        trmm() = IB.trmm!('L', 'L', t, 'N', alpha[], L, D, ws, tuned)
        potrf() = IB.potrf!('L', copyto!(D, P0), ws, tuned)
        getrf() = IB.getrf!(copyto!(D, P0), ipiv, ws, tuned)
        geqrf() = IB.geqrf!(copyto!(D, P0), tau, ws, tuned)
        trtri() = IB.trtri!('L', 'N', copyto!(D, P0), ws, tuned)
        potri() = IB.potri!('L', copyto!(D, P0), ws, tuned)
        query() = IB.potrf_workspace_size(T, 80, tuned)
        for g in (gemm, cong, split, splitalg, trmm, potrf, getrf, geqrf, trtri, potri,
                  query)
            g(); g()
            @test minimum(@allocated(g()) for _ in 1:5) <= 256
        end
    end
    foreach(check_allocations, (Float64, ComplexF32))
end

@testitem "Fast profile: derivative kernels select as Fast()" tags = [:enzyme, :ad] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using EnzymeCore
    const IB = InnerBLAS
    const Ext = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
    d = IB.default_gemm(Float64)
    for profile in (IB.Tuned(), IB.gemm_profile(Float64, :avx2))
        alg = IB.Fast(profile; qr_crossover=5, trmm_pack_order=7)
        @test Ext.derivative_algorithm(d, (Const(alg),)) ===
              IB.Fast(; qr_crossover=5, trmm_pack_order=7)
        @test Ext.derivative_algorithm(d, (Const(UInt8[]), Const(IB.Split(alg)))) ===
              IB.Split(IB.Fast(; qr_crossover=5, trmm_pack_order=7))
    end
    @test Ext.derivative_algorithm(d, (Const(IB.Fast()),)) === IB.Fast()
    @test Ext.derivative_algorithm(d, (Const(IB.Tuned()),)) === d
end
