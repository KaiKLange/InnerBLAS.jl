# Tests of the Enzyme rules of the EnzymeCore extension: the forward and
# reverse rules of every kernel with rules against finite differences
# (EnzymeTestUtils), with active scalars, the saved inputs of the reverse
# pass, the algorithm of the call and reverse passes that read a returned
# factor. The items are named "Enzyme rules: ..." and run in two CI groups
# of their own, since compiling the rules dominates their time.

@testitem "Enzyme rules: gemm! and trsm! agree with finite differences" tags = [:enzyme, :ad] setup = [TestUtils] begin
    include("support/check_enzyme_products.jl")
    check_enzyme_products(; sweep=false)
end

@testitem "Enzyme rules: gemm! and trsm! agree with finite differences sweep" tags = [:sweep, :enzyme, :ad] setup = [TestUtils] begin
    include("support/check_enzyme_products.jl")
    check_enzyme_products(; sweep=true)
end

@testitem "Enzyme rules: symm!, hemm!, syrk!, herk! and trmm! agree with finite differences" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5202)
    for T in (Float64, ComplexF64)
        α, β = T <: Complex ? (T(0.7 - 0.2im), T(0.3 + 0.1im)) : (T(0.7), T(0.3))
        for f in (IB.symm!, IB.hemm!), (side, uplo) in (('L', 'U'), ('R', 'L'))
            m, n = 3, 2
            q = side == 'L' ? m : n
            A, B, C = test_randn(rng, T, q, q), test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            test_reverse(f, Duplicated, (side, Const), (uplo, Const), (α, Active),
                         (A, Duplicated), (B, Duplicated), (β, Active), (C, Duplicated); rng)
            test_forward(f, Duplicated, (side, Const), (uplo, Const), (α, Duplicated),
                         (A, Duplicated), (B, Duplicated), (β, Duplicated), (C, Duplicated); rng)
        end
        for f in (IB.syrk!, IB.herk!), uplo in ('U', 'L')
            herm = f === IB.herk! && T <: Complex
            trans = uplo == 'U' ? 'N' : (T <: Real ? 'T' : herm ? 'C' : 'T')
            A = trans == 'N' ? test_randn(rng, T, 3, 2) : test_randn(rng, T, 2, 3)
            C = test_randn(rng, T, 3, 3)
            a, b = herm || T <: Real ? (0.7, -0.4) : (α, β)
            test_reverse(f, Duplicated, (uplo, Const), (trans, Const), (a, Active),
                         (A, Duplicated), (b, Active), (C, Duplicated); rng)
            test_forward(f, Duplicated, (uplo, Const), (trans, Const), (a, Duplicated),
                         (A, Duplicated), (b, Duplicated), (C, Duplicated); rng)
        end
        for (side, uplo, ta, diag) in (('L', 'U', 'N', 'N'), ('R', 'L', 'T', 'U'),
                                       ('L', 'L', 'C', 'N'))
            m, n = 3, 2
            q = side == 'L' ? m : n
            A, B = test_randn(rng, T, q, q), test_randn(rng, T, m, n)
            for (Tα, TA) in ((Active, Duplicated), (Const, Const))
                test_reverse(IB.trmm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                             (diag, Const), (α, Tα), (A, TA), (B, Duplicated); rng)
            end
            test_forward(IB.trmm!, Duplicated, (side, Const), (uplo, Const), (ta, Const),
                         (diag, Const), (α, Duplicated), (A, Duplicated), (B, Duplicated); rng)
        end
    end
end

# One item per element type bounds the compilation of an item.
@testitem "Enzyme rules: potrf!, potrs!, getrf!, getrs!, trtri! and potri! agree with finite differences, Float64" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils,
] begin
    using Enzyme
    include("support/check_enzyme_factorizations.jl")
    check_enzyme_factorizations(Float64)
    # A reverse pass that reads the returned factor: ‖L‖² = tr(A).
    rng = StableRNG(5204)
    A0 = let X = test_randn(rng, Float64, 3, 3)
        X * X' + 3I
    end
    function g(A)
        F, _ = IB.potrf!('L', A)
        return sum(abs2, LowerTriangular(F))
    end
    dA = zeros(3, 3)
    autodiff(Reverse, g, Active, Duplicated(copy(A0), dA))
    @test dA ≈ Matrix(1.0I, 3, 3)
end

@testitem "Enzyme rules: potrf!, potrs!, getrf!, getrs!, trtri! and potri! agree with finite differences, ComplexF64" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils,
] begin
    using Enzyme
    include("support/check_enzyme_factorizations.jl")
    check_enzyme_factorizations(ComplexF64)
end

@testitem "Enzyme rules: the vector and matrix–vector kernels agree with finite differences" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5204)
    for T in (Float64, ComplexF64)
        x, y = test_randn(rng, T, 5), test_randn(rng, T, 5)
        α, β = T <: Complex ? (T(0.6 - 0.3im), T(0.2 + 0.4im)) : (T(0.6), T(0.2))
        for f in (IB.dot, IB.dotu)
            test_reverse(f, Active, (x, Duplicated), (y, Duplicated); rng)
            test_forward(f, Duplicated, (x, Duplicated), (y, Duplicated); rng)
        end
        test_reverse(IB.nrm2, Active, (x, Duplicated); rng)
        test_forward(IB.nrm2, Duplicated, (x, Duplicated); rng)
        test_reverse(IB.axpby!, Duplicated, (α, Active), (x, Duplicated), (β, Active),
                     (copy(y), Duplicated); rng)
        test_forward(IB.axpy!, Duplicated, (α, Duplicated), (x, Duplicated),
                     (copy(y), Duplicated); rng)
        test_reverse(IB.scal!, Duplicated, (α, Active), (copy(x), Duplicated); rng)
        test_reverse(IB.copy!, Duplicated, (copy(y), Duplicated), (x, Duplicated); rng)
        t = T <: Complex ? 'C' : 'T'
        A = test_randn(rng, T, 4, 3)
        test_reverse(IB.gemv!, Duplicated, ('N', Const), (α, Active), (A, Duplicated),
                     (test_randn(rng, T, 3), Duplicated), (β, Active),
                     (test_randn(rng, T, 4), Duplicated); rng)
        test_forward(IB.gemv!, Duplicated, (t, Const), (α, Duplicated), (A, Duplicated),
                     (test_randn(rng, T, 4), Duplicated), (β, Duplicated),
                     (test_randn(rng, T, 3), Duplicated); rng)
        for f in (IB.ger!, IB.gerc!)
            test_reverse(f, Duplicated, (α, Active), (test_randn(rng, T, 4), Duplicated),
                         (test_randn(rng, T, 3), Duplicated), (copy(A), Duplicated); rng)
        end
        for (f, u, tr, d) in ((IB.trsv!, 'U', 'N', 'N'), (IB.trsv!, 'L', t, 'U'),
                              (IB.trmv!, 'L', 'N', 'N'), (IB.trmv!, 'U', t, 'U'))
            M = test_randn(rng, T, 4, 4) + T(3) * I
            test_reverse(f, Duplicated, (u, Const), (tr, Const), (d, Const), (M, Duplicated),
                         (test_randn(rng, T, 4), Duplicated); rng)
            test_forward(f, Duplicated, (u, Const), (tr, Const), (d, Const), (M, Duplicated),
                         (test_randn(rng, T, 4), Duplicated); rng)
        end
    end
end

@testitem "Enzyme rules: the products on a triangle and the remaining vector kernels" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5205)
    swap_w!(x, y) = (IB.swap!(x, y); nothing)
    rot_w!(x, y, c, s) = (IB.rot!(x, y, c, s); nothing)
    for T in (Float64, ComplexF64)
        α, β = T <: Complex ? (T(0.6 - 0.3im), T(0.2 + 0.4im)) : (T(0.6), T(0.2))
        u = T <: Real ? 'U' : 'L'
        A, B, C = test_randn(rng, T, 3, 2), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 3)
        test_reverse(IB.gemmt!, Duplicated, (u, Const), ('N', Const), ('N', Const),
                     (α, Active), (A, Duplicated), (B, Duplicated), (β, Active),
                     (C, Duplicated); rng)
        test_forward(IB.gemmt!, Duplicated, (u, Const), ('N', Const), ('N', Const),
                     (α, Duplicated), (A, Duplicated), (B, Duplicated), (β, Duplicated),
                     (C, Duplicated); rng)
        for (f, b) in ((IB.syr2k!, β), (IB.her2k!, T <: Complex ? 0.2 : β))
            A2, B2 = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 2)
            test_reverse(f, Duplicated, (u, Const), ('N', Const), (α, Active),
                         (A2, Duplicated), (B2, Duplicated), (b, Active), (C, Duplicated); rng)
        end
        M, x, y = test_randn(rng, T, 3, 3), test_randn(rng, T, 3), test_randn(rng, T, 3)
        for (fv, fr, fr2, a) in ((IB.symv!, IB.syr!, IB.syr2!, α),
                                 (IB.hemv!, IB.her!, IB.her2!, T <: Complex ? 0.6 : α))
            test_reverse(fv, Duplicated, (u, Const), (α, Active), (M, Duplicated),
                         (x, Duplicated), (β, Active), (copy(y), Duplicated); rng)
            test_reverse(fr, Duplicated, (u, Const), (a, Active), (x, Duplicated),
                         (copy(M), Duplicated); rng)
            test_reverse(fr2, Duplicated, (u, Const), (α, Active), (x, Duplicated),
                         (y, Duplicated), (copy(M), Duplicated); rng)
        end
        test_reverse(swap_w!, Const, (copy(x), Duplicated), (copy(y), Duplicated); rng)
        test_reverse(IB.fill!, Duplicated, (copy(x), Duplicated), (T(0.5), Active); rng)
        s = T <: Complex ? T(0.6 + 0.48im) : T(0.6)
        test_reverse(rot_w!, Const, (copy(x), Duplicated), (copy(y), Duplicated),
                     (0.64, Active), (s, Active); rng)
        test_reverse(IB.asum, Active, (x, Duplicated); rng)
        # iamax is inactive: the gradient passes through nrm2 only.
        g(v) = IB.nrm2(v) * IB.iamax(v)
        test_reverse(g, Active, (x, Duplicated); rng)
    end
end

@testitem "Enzyme rules: QR reflector tangents across scales" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    cfg = EnzymeRules.FwdConfig{false,false,1,false,false}()
    # Central differences in higher precision keep both the perturbation
    # and the subtraction accurate at each scale.
    function reflector(x)
        α = x[1]
        β = -copysign(sqrt(sum(abs2, x)), real(α))
        return β, x[2] / (α - β), 1 - α / β
    end
    h = big(2.0)^(-80)
    for (col, dir) in (([3., 4.], [3., 4.]), ([3., 4.], [-2., 1.]),
                       (ComplexF64[3+2im, 4-im], ComplexF64[-2+im, 1+2im])),
        (scale, direction_scale) in ((1e160, 1e160), (1e-160, 1e-160), (1e160, 2.5e307))
        A = reshape(scale .* col, :, 1)
        dA = reshape(direction_scale .* dir, :, 1)
        # For the largest directions a relative perturbation avoids
        # crossing a reflector branch in the finite-difference reference.
        step = h * big(scale) / big(direction_scale)
        plus = reflector(big.(A) .+ step .* big.(dA))
        minus = reflector(big.(A) .- step .* big.(dA))
        diag, tail, coeff = (plus .- minus) ./ (2step)
        factor_scale = big(scale) / big(direction_scale)
        tau, dt = zeros(eltype(A), 1), zeros(eltype(A), 1)
        EnzymeRules.forward(cfg, Const(IB.geqrf!), Duplicated, Duplicated(A, dA),
                            Duplicated(tau, dt), Const(IB.Reference()))
        @test isapprox(dA[1] / direction_scale, diag / direction_scale; atol=3e-15, rtol=3e-15)
        @test isapprox(dA[2] * factor_scale, tail * factor_scale; atol=3e-15, rtol=3e-15)
        @test isapprox(dt[1] * factor_scale, coeff * factor_scale; atol=3e-15, rtol=3e-15)
    end
end

@testitem "Enzyme rules: QR on strided rows and identity reflectors" tags = [:enzyme, :ad] begin
    using Enzyme, InnerBLAS
    # Differentiate through the view and the public entry point. Odd rows
    # hold the matrix; even rows retain their primal values and shadows.
    function factor_odd_rows!(parent, tau)
        InnerBLAS.geqrf!(view(parent, 1:2:size(parent, 1), :), tau, InnerBLAS.Reference())
        return nothing
    end
    for T in (Float64, ComplexF64)
        parent = fill(T(17), 6, 2)
        parent[1:2:end, :] .= T[2 -1; 0 -3; 0 0]
        T <: Complex && (parent[1, 2] += 2im)
        # With real diagonal and zero tails QR takes the identity branch.
        # Its derivative passes through every factor seed, including those
        # below the diagonal, and discards the seeds of overwritten tau.
        seed = reshape(T.(1:12), 6, 2)
        T <: Complex && (seed .+= im .* reverse(seed; dims=1))
        for mode in (Forward, Reverse)
            A, dA = copy(parent), copy(seed)
            tau, dtau = fill(T(11), 2), fill(T(-7), 2)
            autodiff(mode, factor_odd_rows!, Const, Duplicated(A, dA), Duplicated(tau, dtau))
            @test A == parent
            @test dA == seed
            @test all(iszero, tau)
            @test all(iszero, dtau)
        end
    end

    # For (3,4) the diagonal is -5 and the direction (4,-3) is
    # perpendicular to the column. Differentiate beta, x/(alpha-beta)
    # and 1-alpha/beta directly to obtain the three expected tangents.
    parent = reshape([3.0, 17.0, 4.0, 17.0], 4, 1)
    direction = reshape([4.0, 6.0, -3.0, 8.0], 4, 1)
    A, dA = copy(parent), copy(direction)
    tau, dtau = [11.0], [-7.0]
    autodiff(Forward, factor_odd_rows!, Const, Duplicated(A, dA), Duplicated(tau, dtau))
    @test vec(A) == [-5.0, 17.0, 0.5, 17.0]
    @test tau ≈ [8/5]
    @test vec(dA) ≈ [0, 6, -5/8, 8]
    @test dtau ≈ [4/5]
    # Seed the stored tail by 8 and tau by 5. Their weighted derivatives
    # with respect to the two inputs are -4/25 and 3/25.
    dA .= reshape([0.0, 6.0, 8.0, 8.0], 4, 1)
    dtau .= 5
    autodiff(Reverse, factor_odd_rows!, Const, Duplicated(copy(parent), dA),
             Duplicated([11.0], dtau))
    @test vec(dA) ≈ [-4/25, 6, 3/25, 8]
    @test iszero(only(dtau))
end

@testitem "Enzyme rules: geqrf! agrees with finite differences" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5207)
    # Tall and wide, real and complex; the wide real case ends with a
    # reflector that is the identity.
    for (T, m, n) in ((Float64, 4, 3), (Float64, 3, 4), (ComplexF64, 4, 3), (ComplexF64, 3, 4))
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        test_reverse(IB.geqrf!, Duplicated, (copy(A), Duplicated), (zeros(T, k), Duplicated);
                     rng)
        test_forward(IB.geqrf!, Duplicated, (copy(A), Duplicated), (zeros(T, k), Duplicated);
                     rng)
    end
    # A reverse pass that reads the returned factor: ‖R‖² = ‖A‖², so the
    # gradient is 2A; with a blocked algorithm of two blocks, which runs the
    # blocked pullback.
    A0 = test_randn(rng, Float64, 6, 4)
    b = IB.blocked_geqrf(Float64)
    alg = IB.Blocked(2, b.update, b.solve, b.panel)
    function g(A)
        F, _ = IB.geqrf!(A, zeros(4), zeros(UInt8, 1 << 16), alg)
        return sum(abs2, UpperTriangular(view(F, 1:4, :)))
    end
    dA = zeros(6, 4)
    autodiff(Reverse, g, Active, Duplicated(copy(A0), dA))
    @test dA ≈ 2A0
    # Without a workspace the blocked call runs the reference, and its
    # cotangent has the bits of the reference call's.
    function h(A, alg)
        F, _ = IB.geqrf!(A, zeros(4), alg)
        return sum(abs2, UpperTriangular(view(F, 1:4, :)))
    end
    dB, dR = zeros(6, 4), zeros(6, 4)
    autodiff(Reverse, h, Active, Duplicated(copy(A0), dB), Const(alg))
    autodiff(Reverse, h, Active, Duplicated(copy(A0), dR), Const(IB.Reference()))
    @test bits_equal(dB, dR)
end

@testitem "Enzyme rules: axpy_dot! agrees with finite differences" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5208)
    # z may be y itself, for the squared norm of the update, or alias x.
    squared_norm!(α, x, y) = IB.axpy_dot!(α, x, y, y)
    against_x!(α, x, y) = IB.axpy_dot!(α, x, y, x)
    for T in (Float64, ComplexF64)
        α = T <: Complex ? T(0.6 - 0.3im) : T(0.6)
        x, y, z = test_randn(rng, T, 5), test_randn(rng, T, 5), test_randn(rng, T, 5)
        test_reverse(IB.axpy_dot!, Active, (α, Active), (x, Duplicated), (copy(y), Duplicated),
                     (z, Duplicated); rng)
        test_forward(IB.axpy_dot!, Duplicated, (α, Duplicated), (x, Duplicated),
                     (copy(y), Duplicated), (z, Duplicated); rng)
        for f in (squared_norm!, against_x!)
            test_reverse(f, Active, (α, Active), (x, Duplicated), (copy(y), Duplicated); rng)
            test_forward(f, Duplicated, (α, Duplicated), (x, Duplicated), (copy(y), Duplicated);
                         rng)
        end
    end
end

@testitem "Enzyme rules: the batches agree with finite differences" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5209)
    for T in (Float64, ComplexF64)
        α, β = T <: Complex ? (T(0.6 - 0.3im), T(0.2 + 0.4im)) : (T(0.6), T(0.2))
        A, X, Y = test_randn(rng, T, 3, 2), test_randn(rng, T, 2, 4), test_randn(rng, T, 3, 4)
        test_reverse(IB.gemv_batch!, Duplicated, ('N', Const), (α, Active), (A, Duplicated),
                     (X, Duplicated), (β, Active), (copy(Y), Duplicated); rng)
        test_forward(IB.gemv_batch!, Duplicated, ('N', Const), (α, Duplicated),
                     (A, Duplicated), (X, Duplicated), (β, Duplicated), (copy(Y), Duplicated);
                     rng)
        tc = T <: Complex ? 'C' : 'T'
        test_reverse(IB.gemv_batch!, Duplicated, (tc, Const), (α, Active),
                     (copy(A'), Duplicated), (X, Duplicated), (β, Active),
                     (copy(Y), Duplicated); rng)
        Xg, Yg = test_randn(rng, T, 3, 2), test_randn(rng, T, 4, 2)
        Ag = test_randn(rng, T, 3, 4, 2)
        for f in (IB.ger_batch!, IB.gerc_batch!)
            test_reverse(f, Duplicated, (α, Active), (Xg, Duplicated), (Yg, Duplicated),
                         (copy(Ag), Duplicated); rng)
            test_forward(f, Duplicated, (α, Duplicated), (Xg, Duplicated), (Yg, Duplicated),
                         (copy(Ag), Duplicated); rng)
        end
        At = test_randn(rng, T, 3, 3, 2) ./ 3
        for i in 1:2
            At[:, :, i] += 2I
        end
        Xt = test_randn(rng, T, 3, 2)
        for (u, t, d) in (('L', 'N', 'N'), ('U', tc, 'U'))
            test_reverse(IB.trsv_batch!, Duplicated, (u, Const), (t, Const), (d, Const),
                         (At, Duplicated), (copy(Xt), Duplicated); rng)
            test_forward(IB.trsv_batch!, Duplicated, (u, Const), (t, Const), (d, Const),
                         (At, Duplicated), (copy(Xt), Duplicated); rng)
        end
        Xn = test_randn(rng, T, 4, 3)
        test_reverse(IB.nrm2_batch!, Duplicated, (zeros(3), Duplicated), (Xn, Duplicated); rng)
        test_forward(IB.nrm2_batch!, Duplicated, (zeros(3), Duplicated), (Xn, Duplicated); rng)
    end
end

@testsetup module TripleRules
using Enzyme, EnzymeTestUtils
export both, ws
ws() = zeros(UInt8, 1 << 18)
# Both modes with the scalars Active in reverse and Duplicated forward.
function both(f, ret, args...; rng)
    test_reverse(f, ret, args...; rng)
    test_forward(f, ret, map(a -> a[2] === Active ? (a[1], Duplicated) : a, args)...; rng)
end
end

# One case per kernel, to bound the compilation of the rules: the
# symmetric kernels on real arrays and the Hermitian ones, whose real case is
# the symmetric one, on complex arrays.
@testitem "Enzyme rules: the real triple products agree with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5210)
    T = Float64
    α, β = 0.6, 0.2
    V, A, U = test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 4), test_randn(rng, T, 2, 4)
    C = test_randn(rng, T, 2, 2)
    both(IB.gemm3!, Duplicated, ('L', Const), ('N', Const), ('T', Const), (α, Active),
         (V, Duplicated), (A, Duplicated), (U, Duplicated), (β, Active), (copy(C), Duplicated),
         (ws(), Const); rng)
    Ag, Bg, Cg = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 3)
    both(IB.gemmw!, Duplicated, ('N', Const), ('T', Const), (α, Active), (Ag, Duplicated),
         (test_randn(rng, T, 2), Duplicated), (Bg, Duplicated), (β, Active),
         (copy(Cg), Duplicated), (ws(), Const); rng)
    both(IB.syrkw!, Duplicated, ('L', Const), ('N', Const), (α, Active), (Ag, Duplicated),
         (test_randn(rng, T, 2), Duplicated), (β, Active), (copy(Cg), Duplicated), (ws(), Const);
         rng)
    As, Us, Vs = test_randn(rng, T, 3, 3), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 2)
    both(IB.sycong!, Duplicated, ('U', Const), ('N', Const), ('L', Const), (α, Active),
         (As, Duplicated), (Us, Duplicated), (β, Active), (copy(C), Duplicated), (ws(), Const);
         rng)
    both(IB.sy2cong!, Duplicated, ('L', Const), ('T', Const), ('U', Const), (α, Active),
         (As, Duplicated), (copy(Us'), Duplicated), (Vs, Duplicated), (β, Active),
         (copy(C), Duplicated), (ws(), Const); rng)
    # Every problem type and both triangles, as values of one compiled rule.
    X = test_randn(rng, T, 3, 3)
    reduce!(itype, uplo, A, B, w) = (IB.sygst!(itype, uplo, A, B, w); nothing)
    for itype in 1:3, uplo in ('U', 'L')
        F = IB.potrf!(uplo, X * X' + 3I)[1]
        both(reduce!, Const, (itype, Const), (uplo, Const), (copy(As), Duplicated),
             (F, Duplicated), (ws(), Const); rng)
    end
end

# Separate kernels so each compiler integration check has its own timeout
# and failure report. Each item checks forward and reverse finite differences.
@testitem "Enzyme rules: complex triple gemm3! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5211)
    T = ComplexF64
    α, β = T(0.6 - 0.3im), T(0.2 + 0.4im)
    V, A, U = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 4), test_randn(rng, T, 4, 2)
    C = test_randn(rng, T, 2, 2)
    both(IB.gemm3!, Duplicated, ('R', Const), ('C', Const), ('N', Const), (α, Active),
         (V, Duplicated), (A, Duplicated), (U, Duplicated), (β, Active), (copy(C), Duplicated),
         (ws(), Const); rng)
    # One array as V and U, the congruence of a general A: the contributions
    # of both roles add in its shadow.
    congruence!(order, α, U, A, β, C, w) = IB.gemm3!(order, 'C', 'N', α, U, A, U, β, C, w)
    Ua, Aa = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 3)
    for order in ('L', 'R')
        both(congruence!, Duplicated, (order, Const), (α, Active), (Ua, Duplicated),
             (Aa, Duplicated), (β, Active), (copy(C), Duplicated), (ws(), Const); rng)
    end
end

@testitem "Enzyme rules: complex triple gemmw! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5211)
    T = ComplexF64
    α, β = T(0.6 - 0.3im), T(0.2 + 0.4im)
    V, A, U = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 4), test_randn(rng, T, 4, 2)
    C = test_randn(rng, T, 2, 2)
    Ag, Bg, Cg = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 3)
    # Real weights with complex matrices take the real part of their cotangent.
    dw = test_randn(rng, Float64, 2)
    both(IB.gemmw!, Duplicated, ('N', Const), ('C', Const), (α, Active), (Ag, Duplicated),
         (dw, Duplicated), (Bg, Duplicated), (β, Active), (copy(Cg), Duplicated), (ws(), Const);
         rng)
end

@testitem "Enzyme rules: complex triple herkw! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5211)
    T = ComplexF64
    α, β = T(0.6 - 0.3im), T(0.2 + 0.4im)
    V, A, U = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 4), test_randn(rng, T, 4, 2)
    C = test_randn(rng, T, 2, 2)
    Ag, Bg, Cg = test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 2), test_randn(rng, T, 3, 3)
    # Real weights with complex matrices take the real part of their cotangent.
    dw = test_randn(rng, Float64, 2)
    both(IB.herkw!, Duplicated, ('U', Const), ('C', Const), (0.6, Active),
         (copy(Ag'), Duplicated), (dw, Duplicated), (0.2, Active), (copy(Cg), Duplicated),
         (ws(), Const); rng)
end

@testitem "Enzyme rules: complex triple hecong! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5213)
    T = ComplexF64
    α = T(0.6 - 0.3im)
    C = test_randn(rng, T, 2, 2)
    As, Us, Vs = test_randn(rng, T, 3, 3), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 2)
    both(IB.hecong!, Duplicated, ('L', Const), ('C', Const), ('U', Const), (0.6, Active),
         (As, Duplicated), (copy(Us'), Duplicated), (0.2, Active), (copy(C), Duplicated),
         (ws(), Const); rng)
end

@testitem "Enzyme rules: complex triple he2cong! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5213)
    T = ComplexF64
    α = T(0.6 - 0.3im)
    C = test_randn(rng, T, 2, 2)
    As, Us, Vs = test_randn(rng, T, 3, 3), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 2)
    both(IB.he2cong!, Duplicated, ('U', Const), ('N', Const), ('L', Const), (α, Active),
         (As, Duplicated), (Us, Duplicated), (copy(Vs'), Duplicated), (0.2, Active),
         (copy(C), Duplicated), (ws(), Const); rng)
end

@testitem "Enzyme rules: complex triple pocong! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5213)
    T = ComplexF64
    α = T(0.6 - 0.3im)
    C = test_randn(rng, T, 2, 2)
    As, Us, Vs = test_randn(rng, T, 3, 3), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 2)
    X = test_randn(rng, T, 3, 3)
    F = IB.potrf!('L', X * X' + T(3) * I)[1]
    both(IB.pocong!, Duplicated, ('U', Const), ('L', Const), (-1.0, Active), (F, Duplicated),
         (test_randn(rng, T, 3, 2), Duplicated), (0.5, Active), (copy(C), Duplicated),
         (ws(), Const); rng)
end

@testitem "Enzyme rules: complex triple hegst! agrees with finite differences" tags = [:enzyme_factorizations, :ad] setup = [
    TestUtils, TripleRules,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5213)
    T = ComplexF64
    α = T(0.6 - 0.3im)
    C = test_randn(rng, T, 2, 2)
    As, Us, Vs = test_randn(rng, T, 3, 3), test_randn(rng, T, 2, 3), test_randn(rng, T, 3, 2)
    # Every problem type and both triangles, as values of one compiled rule.
    X = test_randn(rng, T, 3, 3)
    reduce!(itype, uplo, A, B, w) = (IB.hegst!(itype, uplo, A, B, w); nothing)
    for itype in 1:3, uplo in ('U', 'L')
        F = IB.potrf!(uplo, X * X' + T(3) * I)[1]
        both(reduce!, Const, (itype, Const), (uplo, Const), (copy(As), Duplicated),
             (F, Duplicated), (ws(), Const); rng)
    end
end

@testitem "Enzyme rules: the wrapper forms agree with finite differences" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme, EnzymeTestUtils
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5212)
    trsv_w!(W, x) = (IB.trsv!(W, x); nothing)
    trmv_w!(W, x) = (IB.trmv!(W, x); nothing)
    # The flags from the wrappers, real for the products and complex for
    # the triangular kernels, whose wrappers of adjoints conjugate.
    A, B, C = test_randn(rng, Float64, 3, 2), test_randn(rng, Float64, 4, 3),
              test_randn(rng, Float64, 2, 4)
    test_reverse(IB.gemm!, Duplicated, (0.6, Active), (transpose(A), Duplicated),
                 (adjoint(B), Duplicated), (0.2, Active), (copy(C), Duplicated); rng)
    test_forward(IB.gemm!, Duplicated, (0.6, Duplicated), (transpose(A), Duplicated),
                 (B', Duplicated), (0.2, Duplicated), (copy(C), Duplicated); rng)
    T = ComplexF64
    α, β = T(0.6 - 0.3im), T(0.2 + 0.4im)
    Ac, x, y = test_randn(rng, T, 3, 2), test_randn(rng, T, 3), test_randn(rng, T, 2)
    test_reverse(IB.gemv!, Duplicated, (α, Active), (adjoint(Ac), Duplicated), (x, Duplicated),
                 (β, Active), (copy(y), Duplicated); rng)
    M = test_randn(rng, T, 3, 3) / 3 + 2I
    test_reverse(trsv_w!, Const, (UnitLowerTriangular(transpose(copy(M))), Duplicated),
                 (copy(x), Duplicated); rng)
    test_forward(trmv_w!, Const, (adjoint(LowerTriangular(copy(M))), Duplicated),
                 (copy(x), Duplicated); rng)
    Bm = test_randn(rng, T, 3, 2)
    test_reverse(IB.trsm!, Duplicated, ('L', Const), (α, Active),
                 (UpperTriangular(copy(M)), Duplicated), (copy(Bm), Duplicated); rng)
    test_reverse(IB.trmm!, Duplicated, ('R', Const), (α, Active),
                 (transpose(UnitUpperTriangular(copy(M))), Duplicated),
                 (copy(Bm'), Duplicated); rng)
end

@testitem "Enzyme rules: several directions in one call agree with finite differences" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme
    include("support/check_enzyme_batches.jl")
    check_enzyme_batch_products()
end

# The layer of several directions (ext/enzyme/batch_directions.jl) calls the
# rule of one direction for each and has no element type of its own: the
# complex rules, which also conjugate, check it.
@testitem "Enzyme rules: several directions in one call agree with finite differences, ComplexF64 rules" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme
    include("support/check_enzyme_batches.jl")
    check_enzyme_batch_rules(ComplexF64)
end

@testitem "Enzyme rules: batched norms before output rounding" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    X = reshape([3.0, 1e-45, 1e-60, -1e60, 0.0], 1, :)
    expected = sign.(vec(X))
    for policy in ((), (Const(IB.Vectorized{2,1}()),), (Const(IB.Widened{Float64}(IB.Reference())),))
        r, dr = zeros(Float32, size(X, 2)), zeros(Float32, size(X, 2))
        fwd = EnzymeRules.FwdConfig{true,true,1,false,false}()
        EnzymeRules.forward(fwd, Const(IB.nrm2_batch!), Duplicated, Duplicated(r, dr),
                            Duplicated(X, ones(size(X))), policy...)
        @test r == Float32.(abs.(vec(X)))
        @test dr == expected

        fill!(dr, 1)
        dX = zeros(size(X))
        args = (Duplicated(r, dr), Duplicated(X, dX), policy...)
        rev = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1 + length(args)),false,false}()
        aug = EnzymeRules.augmented_primal(rev, Const(IB.nrm2_batch!), Const, args...)
        EnzymeRules.reverse(rev, Const(IB.nrm2_batch!), Const, aug.tape, args...)
        @test vec(dX) == expected
        @test all(iszero, dr)
    end
end

@testitem "Enzyme rules: real inputs of complex calls, extreme norms and widened solves" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme
    using LinearAlgebra
    const IB = InnerBLAS
    # A real input of a complex computation takes the real part of its
    # cotangent.
    x, dx, y = [1.0], [0.0], ComplexF64[1 + 1im]
    autodiff(Reverse, (x, y) -> real(IB.dotc(x, y)), Active, Duplicated(x, dx), Const(y))
    @test dx == [1.0]
    A, dA = [1.0 2.0; 3.0 4.0], zeros(2, 2)
    B, C, dC = ComplexF64[1+2im 3; -1im 2-1im], zeros(ComplexF64, 2, 2), zeros(ComplexF64, 2, 2)
    loss(A, B, C) = (IB.gemm!('N', 'N', 1.0, A, B, 0.0, C); real(sum(C)))
    autodiff(Reverse, loss, Active, Duplicated(A, dA), Const(B), Duplicated(C, dC))
    @test dA ≈ real.(ones(2, 2) * B')
    # The derivatives of a norm whose squares overflow or whose seed
    # divided by it underflows.
    x = [1e300]
    @test only(autodiff(Forward, IB.nrm2, Duplicated(x, [1e300]))) == 1e300
    dx = [0.0]
    autodiff(Reverse, x -> 1e-100 * IB.nrm2(x), Active, Duplicated(x, dx))
    @test dx ≈ [1e-100]
    X, dX = [1e300 1.0; 1e300 2.0], zeros(2, 2)
    r, dr = zeros(2), zeros(2)
    autodiff(Forward, IB.nrm2_batch!, Duplicated(r, dr), Duplicated(X, [1e300 0.0; 0.0 0.0]))
    @test dr[1] ≈ 1e300 / sqrt(2)
    # The tangents of the triangular kernels compute in the type of a
    # widening algorithm: 1e-8 is zero in Float16, its product with 65504
    # is not.
    alg = IB.Widened{Float32}(IB.Reference())
    for f in (IB.trmm!, IB.trsm!)
        A16, B16, dB16 = Float16[1;;], Float16[65504;;], Float16[65504;;]
        autodiff(Forward, f, Const('L'), Const('U'), Const('N'), Const('N'), Const(1e-8),
                 Const(A16), Duplicated(B16, dB16), Const(alg))
        @test B16[1] == Float16(1e-8 * 65504)
        @test dB16[1] == Float16(1e-8 * 65504)
    end
end

@testitem "Enzyme rules: compute-type solve tangents, real projections and norm ranges" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme
    using LinearAlgebra
    const IB = InnerBLAS
    # The tangent of a widened solve is assembled and solved in the compute
    # type and rounded once: α dB overflows Float16, (α dB) / A does not, and
    # α dB underflows it, (α dB) / A does not.
    alg = IB.Widened{Float32}(IB.Reference())
    B, dB = Float16[40000;;], Float16[40000;;]
    autodiff(Forward, IB.trsm!, Const('L'), Const('U'), Const('N'), Const('N'), Const(2.0),
             Const(Float16[2;;]), Duplicated(B, dB), Const(alg))
    @test B[1] == 40000 && dB[1] == 40000
    B, dB = Float16[1;;], Float16[1;;]
    autodiff(Forward, IB.trsm!, Const('L'), Const('U'), Const('N'), Const('N'), Const(1e-8),
             Const(Float16[2.0^-10;;]), Duplicated(B, dB), Const(alg))
    # The result is subnormal in Float16, with steps of about 0.6 percent.
    @test dB[1] ≈ 1e-8 * 2^10 rtol = 1e-2
    # With the scalar and the matrix active: (dα B + α dB - dA X) / A.
    B, dB = Float16[40000;;], Float16[40000;;]
    autodiff(Forward, IB.trsm!, Const('L'), Const('U'), Const('N'), Const('N'),
             Duplicated(2.0, 1.0), Duplicated(Float16[2;;], Float16[1;;]), Duplicated(B, dB),
             Const(alg))
    @test dB[1] == Float16((40000 + 2 * 40000 - 40000) / 2)
    # The real input of a complex AXPY or GER takes the real part of its
    # cotangent.
    x, dx = [1.0], [0.0]
    y, dy = ComplexF64[2 + 1im], ComplexF64[0]
    f(x, y) = (IB.axpy!(1.0, x, y); real(y[1]) + imag(y[1]))
    autodiff(Reverse, f, Active, Duplicated(x, dx), Duplicated(y, dy))
    @test dx == [1.0]
    x, dx = [1.0], [0.0]
    g(x, y, A) = (IB.ger!(1.0, x, y, A); real(A[1]))
    autodiff(Reverse, g, Active, Duplicated(x, dx), Const(ComplexF64[1 + 1im]),
             Duplicated(ComplexF64[0;;], ComplexF64[0;;]))
    @test dx == [1.0]
    # The cotangent of x takes α as the primal computes with it: 1e-8 is zero
    # in Float16, which leaves the output independent of x, and a Float32
    # compute type keeps it.
    for alg in ((), (IB.Widened{Float32}(IB.Reference()),))
        calls = ((x, y, A) -> IB.axpy!(1e-8, x, y, alg...),
                 (x, y, A) -> IB.axpby!(1e-8, x, 1.0, y, alg...),
                 (x, y, A) -> IB.axpy_dot!(1e-8, x, y, Float16[1], alg...),
                 (x, y, A) -> IB.ger!(1e-8, x, Float16[1], A, alg...),
                 (x, y, A) -> IB.gerc!(1e-8, x, Float16[1], A, alg...),
                 (x, y, A) -> IB.gemv!('N', 1e-8, Float16[1;;], x, 1.0, y, alg...),
                 (x, y, A) -> IB.gemv_batch!('N', 1e-8, Float16[1;;], reshape(x, 1, 1), 1.0,
                                             reshape(y, 1, 1), alg...))
        for call in calls
            h(x, y, A) = (call(x, y, A); 65504.0f0 * (Float32(y[1]) + Float32(A[1])))
            x, dx = Float16[1], Float16[0]
            autodiff(Reverse, Const(h), Active, Duplicated(x, dx),
                     Duplicated(Float16[2], Float16[0]), Duplicated(Float16[2;;], Float16[0;;]))
            if isempty(alg)
                @test dx[1] == 0
            else
                @test dx[1] ≈ 1e-8 * 65504 rtol = 1e-2
            end
        end
        # The cotangent of the y before the call takes β as the primal does.
        for call in ((A, y) -> IB.gemv!('N', 1.0, A, Float16[1], 1e-8, y, alg...),
                     (A, y) -> IB.gemv_batch!('N', 1.0, A, Float16[1;;], 1e-8,
                                              reshape(y, 1, 1), alg...))
            k(A, y) = (call(A, y); 65504.0f0 * Float32(y[1]))
            y, dy = Float16[1], Float16[0]
            autodiff(Reverse, Const(k), Active, Duplicated(Float16[1;;], Float16[0;;]),
                     Duplicated(y, dy))
            if isempty(alg)
                @test dy[1] == 0
            else
                @test dy[1] ≈ 1e-8 * 65504 rtol = 1e-2
            end
        end
    end
    # Norm derivatives whose contributions are small beside the norm.
    @test only(autodiff(Forward, IB.nrm2, Duplicated(Float16[60000, 0.001],
                                                    Float16[0, 60000]))) ≈ 0.001 rtol = 1e-2
    @test only(autodiff(Forward, IB.nrm2, Duplicated([1e300, 1e-100], [0, 1e300]))) ≈ 1e-100
    x, dx = [1e300, 1e-100], [0.0, 0.0]
    autodiff(Reverse, x -> 1e300 * IB.nrm2(x), Active, Duplicated(x, dx))
    @test dx ≈ [1e300, 1e-100]
end

@testitem "Enzyme rules: widened triangular vector solves keep the tangent in the compute type" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB = InnerBLAS
    # dx - op(dA) x = [2048, 2049] is not a Float16 value. The tangent
    # assembled and solved in Float32 is [2048, 1]; rounded to Float16 before
    # the solve it would be [2048, 0].
    for alg in (IB.Widened{Float32}(IB.Reference()), IB.Widened{Float32}(IB.Fast())),
        (u, t) in (('L', 'N'), ('U', 'T'), ('U', 'C'))

        A, dA = Float16[1 0; 1 1], Float16[0 0; -1 0]
        u == 'U' && (A = copy(A'); dA = copy(dA'))
        x, dx = Float16[2048, 2048], Float16[2048, 1]
        autodiff(Forward, IB.trsv!, Const(u), Const(t), Const('N'), Duplicated(A, dA),
                 Duplicated(x, dx), Const(alg))
        @test x == [2048, 0]
        @test dx == [2048, 1]
        X, dX = reshape(Float16[2048, 2048], 2, 1), reshape(Float16[2048, 1], 2, 1)
        autodiff(Forward, IB.trsv_batch!, Const(u), Const(t), Const('N'),
                 Duplicated(reshape(A, 2, 2, 1), reshape(dA, 2, 2, 1)), Duplicated(X, dX),
                 Const(alg))
        @test vec(X) == [2048, 0]
        @test vec(dX) == [2048, 1]
        # dx - op(dA) x = [65504, 129024] overflows Float16, and the solved
        # tangent [65504, 63520] does not.
        dA = Float16[0 0; -63 0]
        u == 'U' && (dA = copy(dA'))
        x, dx = Float16[2048, 2048], Float16[65504, 0]
        autodiff(Forward, IB.trsv!, Const(u), Const(t), Const('N'), Duplicated(A, dA),
                 Duplicated(x, dx), Const(alg))
        @test dx == [65504, 63520]
        X, dX = reshape(Float16[2048, 2048], 2, 1), reshape(Float16[65504, 0], 2, 1)
        autodiff(Forward, IB.trsv_batch!, Const(u), Const(t), Const('N'),
                 Duplicated(reshape(A, 2, 2, 1), reshape(dA, 2, 2, 1)), Duplicated(X, dX),
                 Const(alg))
        @test vec(dX) == [65504, 63520]
    end
end

@testitem "Enzyme rules: β terms in the compute type of mixed native types" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB = InnerBLAS
    # A Float32 operand makes Float32 the compute type of a Float16 output,
    # and the terms of β and of the y before the call take it: 1e-8 is zero
    # in Float16, its product with 65504 is not, and 2 * 65504 overflows
    # Float16 only.
    expected = Float16(1.0f-8 * 65504.0f0)
    x, A = Float32[1], Float32[1;;]
    calls = ((β, y) -> IB.axpby!(0.0, x, β, y),
             (β, y) -> IB.gemv!('N', 0.0, A, x, β, y),
             (β, y) -> IB.gemv_batch!('N', 0.0, A, A, β, reshape(y, 1, 1)),
             (β, y) -> IB.symv!('U', 0.0, A, x, β, y),
             (β, y) -> IB.hemv!('U', 0.0, A, x, β, y),
             (β, y) -> IB.gemm!('N', 'N', 0.0, A, A, β, reshape(y, 1, 1)),
             (β, y) -> IB.symm!('L', 'U', 0.0, A, A, β, reshape(y, 1, 1)),
             (β, y) -> IB.hemm!('L', 'U', 0.0, A, A, β, reshape(y, 1, 1)))
    for call in calls
        k(β, y) = (call(β, y); 65504.0f0 * Float32(y[1]))
        y, dy = Float16[65504], Float16[-65504]
        autodiff(Forward, Const(call), Duplicated(Float16(1), Float16(2)), Duplicated(y, dy))
        @test dy[1] == Float16(65504)
        y, dy = Float16[2], Float16[0]
        dβ = only(autodiff(Reverse, Const(k), Active, Active(1e-8), Duplicated(y, dy)))[1]
        @test dy[1] == expected
        @test dβ == 2 * 65504
        y, dy = Float16[1], Float16[65504]
        autodiff(Forward, Const(call), Const(1e-8), Duplicated(y, dy))
        @test dy[1] == expected
        y, dy = Float16[65504], Float16[0]
        autodiff(Forward, Const(call), Duplicated(1e-8, 1e-8), Duplicated(y, dy))
        @test dy[1] == expected
    end
end

@testitem "Enzyme rules: strided views agree with contiguous arrays" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme
    using EnzymeCore: EnzymeRules
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5231)
    # A view of every second element in each dimension, inside a zero parent.
    function strided(v::AbstractVector)
        p = zeros(eltype(v), 2length(v) + 1)
        p[2:2:end] .= v
        return view(p, 2:2:2length(v))
    end
    function strided(M::AbstractMatrix)
        p = zeros(eltype(M), 2size(M, 1) + 1, 2size(M, 2) + 1)
        p[2:2:end, 2:2:end] .= M
        return view(p, 2:2:2size(M, 1), 2:2:2size(M, 2))
    end
    function padding_zero(v::SubArray)
        p = copy(parent(v))
        p[parentindices(v)...] .= 0
        return iszero(p)
    end
    function integration(mode, f, args)
        autodiff(mode, Const(f), Const, args...)
    end
    # Dense arrays exercise the same rule bodies without compiling a second
    # derivative of every call. The return value is unused in both modes.
    function dense_rule(mode, f, args)
        if mode === Forward
            config = EnzymeRules.FwdConfig{false,false,1,false,false}()
            EnzymeRules.forward(config, Const(f), Const, args...)
        else
            overwritten = ntuple(_ -> false, length(args) + 1)
            config = EnzymeRules.RevConfig{false,false,1,overwritten,false,false}()
            aug = EnzymeRules.augmented_primal(config, Const(f), Const, args...)
            EnzymeRules.reverse(config, Const(f), Const, aug.tape, args...)
        end
    end
    function agree(f, mk; dense_call=dense_rule)
        for mode in (Forward, Reverse)
            dense, views = mk(copy), mk(strided)
            dense_call(mode, f, dense)
            integration(mode, f, views)
            for (a, b) in zip(dense, views)
                b isa Duplicated || continue
                @test b.val ≈ a.val rtol = 1e-12
                @test b.dval ≈ a.dval rtol = 1e-12
                @test padding_zero(b.val) && padding_zero(b.dval)
            end
        end
    end
    D(w, M, dM) = Duplicated(w(M), w(dM))
    function operands(T, m, n)
        r(dims...) = test_randn(rng, T, dims...)
        return (; A=r(m, n), dA=r(m, n), x=r(n), dx=r(n), y=r(m), dy=r(m),
                L=tril(r(n, n)) + 4I, dL=r(n, n), B=r(m, n), dB=r(m, n), C=r(m, m),
                dC=r(m, m))
    end
    # The layouts of the rules do not depend on the element type, and each
    # kernel takes one type to bound the compilation time of the item.
    (; A, dA, x, dx, y, dy, L, dL, B, dB, C, dC) = operands(Float64, 5, 4)
    agree(IB.axpy!, w -> (Const(0.5), D(w, x, dx), D(w, L[:, 1], dL[:, 1])))
    # The scalar result is consumed by another differentiated operation.
    agree((x, y, s) -> (s[1] = IB.dot(x, y); nothing),
          w -> (D(w, x, dx), D(w, L[:, 1], dL[:, 1]), D(w, [0.0], [1.0]));
          dense_call=integration)
    agree(IB.gemv!, w -> (Const('T'), Const(0.5), D(w, A, dA), D(w, y, dy),
                          Const(0.25), D(w, x, dx)))
    agree(IB.gemm!, w -> (Const('N'), Const('T'), Const(0.5), D(w, A, dA), D(w, B, dB),
                          Const(0.25), D(w, C, dC)))
    agree(IB.trsm!, w -> (Const('R'), Const('L'), Const('T'), Const('N'), Const(0.5),
                          D(w, L, dL), D(w, B, dB)))
    F, ipiv = copy(L') + I, zeros(Int, 4)
    IB.getrf!(F, ipiv)
    agree(IB.getrs!, w -> (Const('T'), D(w, F, dL), Const(ipiv), D(w, copy(B'), copy(dB'))))
    (; A, dA, x, dx, y, dy, L, dL, B, dB, C, dC) = operands(ComplexF64, 5, 4)
    agree(IB.trsv!, w -> (Const('L'), Const('C'), Const('N'), D(w, L, dL), D(w, x, dx)))
    agree(IB.gerc!, w -> (Const(0.5 - 0.25im), D(w, y, dy), D(w, x, dx), D(w, A, dA)))
    # The reverse rule of hemv! passes x and its shadow as one-column views.
    agree(IB.hemv!, w -> (Const('L'), Const(0.5), D(w, L, dL), D(w, x, dx), Const(0.25),
                          D(w, L[:, 2], dL[:, 2])))
    agree(IB.herk!, w -> (Const('U'), Const('N'), Const(0.5), D(w, B, dB), Const(0.25),
                          D(w, C, dC)))
    # A widened solve on Float16 views forms its tangent in a Float32 copy.
    agree(IB.trsv!, w -> (Const('L'), Const('N'), Const('N'),
                          D(w, Float16[1 0; 1 1], Float16[0 0; -1 0]),
                          D(w, Float16[4, 4], Float16[4, 1]),
                          Const(IB.Widened{Float32}(IB.Reference()))))
end

@testitem "Enzyme rules: strided triangular multiplication satisfies the adjoint identity" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5309)

    function padded(x)
        p = fill(-71.0, (2 .* size(x) .+ 1)...)
        v = view(p, (2:2:2n for n in size(x))...)
        return copyto!(v, x)
    end
    function intact(v)
        p = copy(parent(v))
        p[parentindices(v)...] .= -71
        return all(==(-71), p)
    end

    A, dA = randn(rng, 4, 4), randn(rng, 4, 4)
    for vector in (true, false)
        X = vector ? randn(rng, 4) : randn(rng, 3, 4)
        dX, seed = randn(rng, size(X)), randn(rng, size(X))
        if vector
            f, flags = IB.trmv!, (Const('U'), Const('T'), Const('U'))
            M = transpose(UnitUpperTriangular(A))
            primal = M * X
            tangent = M * dX + transpose(triu(dA, 1)) * X
        else
            f, flags = IB.trmm!, (Const('R'), Const('L'), Const('N'), Const('N'), Const(-0.5))
            M = LowerTriangular(A)
            primal = -0.5 * X * M
            tangent = -0.5 * (dX * M + X * tril(dA))
        end
        for mode in (Forward, Reverse)
            a, x = padded(A), padded(X)
            da = padded(mode === Forward ? dA : zero(A))
            dx = padded(mode === Forward ? dX : seed)
            autodiff(mode, Const(f), Const, flags..., Duplicated(a, da), Duplicated(x, dx))
            @test x ≈ primal
            @test a == A
            @test all(intact, (a, da, x, dx))
            if mode === Forward
                @test dx ≈ tangent
                @test da == dA
            else
                @test dot(seed, tangent) ≈ dot(da, dA) + dot(dx, dX)
                @test iszero(vector ? tril(da) : triu(da, 1))
            end
        end
    end
end
