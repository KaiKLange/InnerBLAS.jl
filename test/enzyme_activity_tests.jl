# Activity forms of the Enzyme rules beyond Const and Duplicated: an argument
# that is constant at run time under run-time activity, whose shadow is its
# primal array, takes no derivative; `DuplicatedNoNeed` carries a shadow as
# `Duplicated` does; and her! with a constant zero scalar leaves the
# derivative of the imaginary diagonal untouched, as the kernel leaves `A`.

@testitem "Enzyme rules: run-time activity, DuplicatedNoNeed and a zero her! scalar" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme
    using EnzymeCore: EnzymeRules
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(32)
    function loss(cond, A, K, B)
        M = cond ? A : K
        C = zeros(size(M, 1), size(B, 2))
        IB.gemm!('N', 'N', 1.0, M, B, 0.0, C)
        s = 0.0
        for v in C
            s += v
        end
        return s
    end
    A, K, B = randn(rng, 4, 3), randn(rng, 4, 3), randn(rng, 3, 2)
    for cond in (true, false)
        Ac, Kc, Bc = copy(A), copy(K), copy(B)
        dA, dB = zero(A), zero(B)
        autodiff(set_runtime_activity(Reverse), loss, Active, Const(cond), Duplicated(Ac, dA),
                 Const(Kc), Duplicated(Bc, dB))
        @test Kc == K && Ac == A
        @test dB ≈ (cond ? A : K)' * ones(4, 2)
        @test dA ≈ (cond ? ones(4, 2) * B' : zero(A))
    end
    # A shadow that is the primal array, in direct calls of the rules.
    fwd = EnzymeRules.FwdConfig{true,true,1,true,false}()
    Kc, dBf, C = copy(K), randn(rng, 3, 2), zeros(4, 2)
    dC = zeros(4, 2)
    EnzymeRules.forward(fwd, Const(IB.gemm!), Duplicated, Const('N'), Const('N'), Const(1.0),
                        Duplicated(Kc, Kc), Duplicated(copy(B), dBf), Const(0.0),
                        Duplicated(C, dC))
    @test Kc == K && C ≈ K * B && dC ≈ K * dBf
    # A constant output: its shadow is the output itself.
    C1 = randn(rng, 4, 2)
    C0 = copy(C1)
    r = EnzymeRules.forward(fwd, Const(IB.gemm!), Duplicated, Const('N'), Const('N'), Const(1.0),
                            Const(K), Const(B), Const(1.0), Duplicated(C1, C1))
    @test C1 ≈ K * B + C0 && r isa Duplicated && r.val === C1 && r.dval === C1

    # A number equal to its tangent is active: only a shadow that is the
    # primal array marks a constant.
    double(α) = (v = [2.0]; IB.scal!(α, v); v[1])
    @test only(autodiff(set_runtime_activity(Forward), double, Duplicated(1.0, 1.0))) ≈ 2
    xs, dxs = [2.0, -1.0], zeros(2)
    EnzymeRules.forward(fwd, Const(IB.scal!), Duplicated, Duplicated(1.0, 1.0),
                        Duplicated(xs, dxs))
    @test xs == [2.0, -1.0] && dxs == [2.0, -1.0]
    # A returned pair with one constant array keeps the shadow of the active
    # one; the shadow of the constant array is the array.
    xr, yr, dyr = [1.0, 2.0], [3.0, -1.0], [0.5, 4.0]
    x0, y0, dy0 = copy(xr), copy(yr), copy(dyr)
    c, s = 0.6, 0.8
    r = EnzymeRules.forward(fwd, Const(IB.rot!), Duplicated, Duplicated(xr, xr),
                            Duplicated(yr, dyr), Const(c), Const(s))
    @test xr ≈ c .* x0 .+ s .* y0 && yr ≈ c .* y0 .- s .* x0
    @test r isa Duplicated && r.val === (xr, yr)
    @test r.dval[1] === xr && r.dval[2] === dyr && dyr ≈ c .* dy0
    # With static activity the shadow of the constant array is a new array
    # of zeros of its type, not the primal: for an array and for a view,
    # whose shadow is a view of a parent of zeros, and of a view of a view.
    static = EnzymeRules.FwdConfig{true,true,1,false,false}()
    reverse_static = EnzymeRules.RevConfig{true,true,1,ntuple(_ -> false, 5),false,false}()
    storage(z) = parent(z) === z ? z : storage(parent(z))
    for xc in ([1.0, 2.0], view([1.0, 2.0, 9.0], 1:2),
               view(view([7.0, 1.0, 5.0, 2.0, 9.0], 2:5), 1:2:3))
        yc, dyc = [3.0, -1.0], [0.5, 4.0]
        r = EnzymeRules.forward(static, Const(IB.rot!), Duplicated, Const(xc),
                                Duplicated(yc, dyc), Const(c), Const(s))
        @test r isa Duplicated && r.val === (xc, yc) && r.dval[2] === dyc
        @test r.dval[1] !== xc && typeof(r.dval[1]) === typeof(xc) && iszero(r.dval[1])
        @test !Base.mightalias(r.dval[1], xc)
        @test iszero(storage(r.dval[1])) && size(storage(r.dval[1])) == size(storage(xc))
        aug = EnzymeRules.augmented_primal(reverse_static, Const(IB.rot!), Duplicated,
                                           Const(xc), Duplicated(yc, dyc), Const(c), Const(s))
        @test aug.shadow[1] !== xc && iszero(aug.shadow[1]) && aug.shadow[2] === dyc
        @test !Base.mightalias(aug.shadow[1], xc)
        @test iszero(storage(aug.shadow[1]))
        # A configuration that needs no shadow gets none.
        for needs_primal in (true, false)
            plain = EnzymeRules.FwdConfig{needs_primal,false,1,false,false}()
            yp = copy(y0)
            r = EnzymeRules.forward(plain, Const(IB.rot!), Duplicated, Const(xc),
                                    Duplicated(yp, copy(dy0)), Const(c), Const(s))
            @test needs_primal ? r === (xc, yp) : r === nothing
        end
    end
    rotated(t) = (u = [1.0, 2.0]; w = [t, 3t]; IB.rot!(u, w, 0.6, 0.8)[2][2])
    @test only(autodiff(set_runtime_activity(Forward), rotated, Duplicated(1.0, 1.0))) ≈ 1.8

    f!(y, x, M) = (IB.gemv!('N', 1.0, M, x, 0.0, y); nothing)
    M, x = randn(rng, 4, 3), randn(rng, 3)
    for ann in (Duplicated, DuplicatedNoNeed)
        dx, dy = randn(rng, 3), fill(7.0, 4)
        autodiff(Forward, f!, Const, ann(zeros(4), dy), Duplicated(copy(x), dx), Const(M))
        @test dy ≈ M * dx
        ybar, xbar = randn(rng, 4), zeros(3)
        w = copy(ybar)
        autodiff(Reverse, f!, Const, ann(zeros(4), ybar), Duplicated(copy(x), xbar), Const(M))
        @test xbar ≈ M' * w
    end
    nrm(x) = IB.nrm2(x)
    v = randn(rng, 5)
    dv = randn(rng, 5)
    t = autodiff(Forward, nrm, DuplicatedNoNeed(copy(v), dv))
    @test only(t) ≈ sum(v .* dv) / IB.nrm2(v)

    # her! and her2! with a constant α == 0 return A untouched: the tangent
    # and the cotangent of A keep their imaginary diagonal.
    H, z, y2 = randn(rng, ComplexF32, 3, 3), randn(rng, ComplexF32, 3), randn(rng, ComplexF32, 3)
    dH = randn(rng, ComplexF32, 3, 3)
    for (g, args) in ((IB.her!, (z,)), (IB.her2!, (z, y2))), scalar in (0.0, 1e-50)
        d0 = copy(dH)
        f1 = EnzymeRules.FwdConfig{true,true,1,false,false}()
        EnzymeRules.forward(f1, Const(g), Duplicated, Const('U'), Const(scalar), map(Const, args)...,
                            Duplicated(copy(H), d0))
        @test d0 == dH
        rev = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 4 + length(args)),false,
                                    false}()
        b0 = copy(dH)
        annotations = (Const('U'), Const(scalar), map(Const, args)..., Duplicated(copy(H), b0))
        aug = EnzymeRules.augmented_primal(rev, Const(g), Const, annotations...)
        EnzymeRules.reverse(rev, Const(g), Const, aug.tape, annotations...)
        @test b0 == dH
        d1 = copy(dH)
        EnzymeRules.forward(f1, Const(g), Duplicated, Const('U'), Const(0.5), map(Const, args)...,
                            Duplicated(copy(H), d1))
        @test all(i -> imag(d1[i, i]) == 0, 1:3)
        if scalar != 0
            widened = Const(IB.Widened{Float64}(IB.Reference()))
            dw = copy(dH)
            EnzymeRules.forward(f1, Const(g), Duplicated, Const('U'), Const(scalar),
                                map(Const, args)..., Duplicated(copy(H), dw), widened)
            @test all(i -> iszero(imag(dw[i, i])), 1:3)
        end
    end
end

# A zero scalar makes the primal skip its operand, so the rules add nothing
# through it: a nonfinite seed or shadow leaves the other derivatives exact.
@testitem "Enzyme rules: zero scalars do not multiply nonfinite seeds" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Active, Const, Duplicated
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(7203)
    function reverse_rule(f, args...)
        rev = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1 + length(args)),false,
                                    false}()
        aug = EnzymeRules.augmented_primal(rev, Const(f), Const, args...)
        return EnzymeRules.reverse(rev, Const(f), Const, aug.tape, args...)
    end
    n = 3
    for T in (Float32, ComplexF32), α in (0.0, 1e-60)
        seed() = T[Inf, 1, NaN]
        seeds() = (G = ones(T, n, n); G[1, 1] = Inf; G[2, 3] = NaN; G)
        x, y = randn(rng, T, n), randn(rng, T, n)
        x̄ = zeros(T, n)
        reverse_rule(IB.axpy!, Const(α), Duplicated(copy(x), x̄), Duplicated(copy(y), seed()))
        @test all(iszero, x̄)
        x̄ = zeros(T, n)
        reverse_rule(IB.axpby!, Const(α), Duplicated(copy(x), x̄), Const(1.0),
                     Duplicated(copy(y), seed()))
        @test all(iszero, x̄)
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            x̄, ȳ = zeros(T, n), zeros(T, n)
            reverse_rule(f, Const(α), Duplicated(copy(x), x̄), Duplicated(copy(y), ȳ),
                         Duplicated(randn(rng, T, n, n), seeds()))
            @test all(iszero, x̄) && all(iszero, ȳ)
        end
        X, Y = randn(rng, T, n, 2), randn(rng, T, n, 2)
        for f in (IB.ger_batch!, IB.gerc_batch!)
            X̄, Ȳ = zeros(T, n, 2), zeros(T, n, 2)
            S = ones(T, n, n, 2)
            S[1, 1, 1] = Inf
            S[2, 3, 2] = NaN
            reverse_rule(f, Const(α), Duplicated(copy(X), X̄), Duplicated(copy(Y), Ȳ),
                         Duplicated(randn(rng, T, n, n, 2), S))
            @test all(iszero, X̄) && all(iszero, Ȳ)
        end
        # trsm! with α == 0 writes zeros without reading A.
        fwd = EnzymeRules.FwdConfig{false,false,1,false,false}()
        A = randn(rng, T, n, n)
        B = Duplicated(randn(rng, T, n, 2), ones(T, n, 2))
        EnzymeRules.forward(fwd, Const(IB.trsm!), Duplicated, Const('L'), Const('L'),
                            Const('N'), Const('N'), Const(α),
                            Duplicated(A, fill(T(NaN), n, n)), B)
        @test all(iszero, B.val) && all(iszero, B.dval)
        # With a zero or constant dα the tangent is zero without a solve:
        # for a nonfinite or singular A and for nonfinite dA, B and dB.
        for bad in (T(NaN), zero(T)), αarg in (Const(α), Duplicated(α, 0.0))
            B = Duplicated(fill(T(NaN), n, 2), fill(T(NaN), n, 2))
            EnzymeRules.forward(fwd, Const(IB.trsm!), Duplicated, Const('L'), Const('L'),
                                Const('N'), Const('N'), αarg,
                                Duplicated(fill(bad, n, n), fill(T(NaN), n, n)), B)
            @test all(iszero, B.val) && all(iszero, B.dval)
        end
        # A nonzero primal scale does not make a zero dα read the infinite B.
        B = Duplicated(fill(T(Inf), 1, 1), ones(T, 1, 1))
        EnzymeRules.forward(fwd, Const(IB.trsm!), Duplicated, Const('L'), Const('L'),
                            Const('N'), Const('N'), Duplicated(1.0, α), Const(ones(T, 1, 1)), B)
        @test only(B.dval) == one(T)
        if T <: Complex && iszero(α)
            # A real α and dα stay real, as in the primal: an infinite
            # component of dB or B leaves the other component finite. An α
            # of one does not multiply. The unit diagonal takes the
            # right-hand side without a division.
            for (αarg, b, db, expected) in
                ((Duplicated(2.0, 0.0), one(T), T(Inf, 3), T(Inf, 6)),
                 (Const(2.0), one(T), T(3, -Inf), T(6, -Inf)),
                 (Duplicated(2.0, 1.0), T(Inf, 5), T(0, 1), T(Inf, 7)),
                 (Const(1.0), one(T), T(Inf, 3), T(Inf, 3)),
                 (Const(one(T)), one(T), T(Inf, 3), T(Inf, 3)))
                B = Duplicated(fill(b, 1, 1), fill(db, 1, 1))
                EnzymeRules.forward(fwd, Const(IB.trsm!), Duplicated, Const('L'), Const('L'),
                                    Const('N'), Const('U'), αarg, Const(ones(T, 1, 1)), B)
                @test only(B.dval) === expected
            end
        end
        # A nonzero dα keeps the solve: dX = dα op(A)⁻¹ B, without dB and dA.
        L = randn(rng, T, n, n)
        foreach(i -> (L[i, i] += 3), 1:n)
        B0 = randn(rng, T, n, 2)
        B = Duplicated(copy(B0), fill(T(NaN), n, 2))
        EnzymeRules.forward(fwd, Const(IB.trsm!), Duplicated, Const('L'), Const('L'),
                            Const('N'), Const('N'), Duplicated(α, 2.0),
                            Duplicated(L, fill(T(NaN), n, n)), B)
        @test all(iszero, B.val)
        @test B.dval ≈ IB.trsm!('L', 'L', 'N', 'N', 2.0, L, copy(B0), IB.Reference())
    end
    # The α of her! is real: a complex number that carries it has a real
    # cotangent, equal to that of the real number.
    z = randn(rng, ComplexF64, n)
    H, G = randn(rng, ComplexF64, n, n), randn(rng, ComplexF64, n, n)
    dc = reverse_rule(IB.her!, Const('U'), Active(0.5 + 0im), Const(z),
                      Duplicated(copy(H), copy(G)))[2]
    dr = reverse_rule(IB.her!, Const('U'), Active(0.5), Const(z),
                      Duplicated(copy(H), copy(G)))[2]
    @test dc isa ComplexF64 && imag(dc) == 0 && real(dc) == dr
end

@testitem "Enzyme rules: rank updates count the stored diagonal twice" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(7645)
    function pull(f, args...)
        config = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1 + length(args)),
                                       false,false}()
        aug = EnzymeRules.augmented_primal(config, Const(f), Const, args...)
        EnzymeRules.reverse(config, Const(f), Const, aug.tape, args...)
    end
    for T in (Float64, ComplexF64), u in "LU", n in (1, 17, 81), herm in (false, true)
        herm && T === Float64 && continue
        x, y = randn(rng, T, n), randn(rng, T, n)
        S = randn(rng, T, n, n)
        C = u == 'L' ? tril(S) : triu(S)
        # Poison both the unused half and the discarded imaginary diagonal.
        for j in 1:n, i in 1:n
            (u == 'L' ? i < j : i > j) && (S[i,j] = T(NaN))
            if herm && i == j
                C[i,i] = real(C[i,i])
                S[i,i] = complex(real(S[i,i]), NaN)
            end
        end
        M = C + (herm ? C' : transpose(C))
        op(v) = herm ? v : conj(v)
        X = Duplicated(x, ones(T, n))
        Y = Duplicated(y, ones(T, n))
        seed() = Duplicated(zeros(T,n,n), copy(S))
        pull(herm ? IB.her! : IB.syr!, Const(u), Const(0.5), X, seed())
        @test X.dval ≈ ones(T,n) + 0.5 * M * op(x) rtol = 16n * eps()
        fill!(X.dval, one(T))
        a = T === Float64 ? 0.5 : 0.5 + 0.25im
        pull(herm ? IB.her2! : IB.syr2!, Const(u), Const(a), X, Y, seed())
        @test X.dval ≈ ones(T,n) + conj(a) * M * op(y) rtol = 16n * eps()
        @test Y.dval ≈ ones(T,n) + (herm ? a : conj(a)) * M * op(x) rtol = 16n * eps()
    end
end
