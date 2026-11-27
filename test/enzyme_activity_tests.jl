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
