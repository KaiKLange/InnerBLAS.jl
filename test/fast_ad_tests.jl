@testitem "Enzyme rules: Fast level 1 differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    x, y = [1.0, 2.0, 3.0], [4.0, 5.0, 6.0]
    @test ForwardDiff.gradient(v -> IB.dot(v, y, IB.Fast()), x) == y
    # A scalar with zero value still contributes its tangent to the update.
    tangent = ForwardDiff.derivative(0.0) do a
        out = zero(a) .+ y
        IB.axpy!(a, x, out, IB.Fast())
        sum(out)
    end
    @test tangent == sum(x)
    for f in (IB.dot, IB.dotu)
        test_forward(f, Duplicated, (x, Duplicated), (y, Duplicated),
                     (IB.Fast(), Const); rng)
        test_reverse(f, Active, (x, Duplicated), (y, Duplicated),
                     (IB.Fast(), Const); rng)
    end
    test_forward(IB.nrm2, Duplicated, (x, Duplicated), (IB.Fast(), Const); rng)
    test_reverse(IB.nrm2, Active, (x, Duplicated), (IB.Fast(), Const); rng)
    test_forward(IB.axpy_dot!, Duplicated, (0.7, Duplicated), (x, Duplicated),
                 (copy(y), Duplicated), (copy(x), Duplicated), (IB.Fast(), Const); rng)
    test_reverse(IB.axpy_dot!, Active, (0.7, Active), (x, Duplicated),
                 (copy(y), Duplicated), (copy(x), Duplicated), (IB.Fast(), Const); rng)
end

@testitem "Enzyme rules: Fast level 2 differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261027)
    A = [4.0 0.2 0.3; 0.2 5.0 0.1; 0.3 0.1 6.0]
    x, y = [1.0, 2.0, 3.0], [4.0, 5.0, 6.0]
    J = ForwardDiff.jacobian(x) do v
        IB.gemv!('N', 1, A, v, 0, zeros(eltype(v), 3), IB.Fast())
    end
    @test J == A
    for (f, args) in (
        (IB.gemv!, (('T', Const), (0.7, Const), (A, Duplicated), (x, Duplicated),
                    (0.2, Const), (copy(y), Duplicated))),
        (IB.symv!, (('L', Const), (0.7, Const), (A, Duplicated), (x, Duplicated),
                    (0.2, Const), (copy(y), Duplicated))),
        (IB.hemv!, (('U', Const), (0.7, Const), (complex.(A), Duplicated),
                    (complex.(x), Duplicated), (0.2, Const), (complex.(y), Duplicated))),
        (IB.ger!, ((0.7, Const), (x, Duplicated), (y, Duplicated), (copy(A), Duplicated))),
        (IB.gerc!, ((0.7, Const), (complex.(x), Duplicated), (complex.(y), Duplicated),
                    (complex.(A), Duplicated))),
        (IB.syr!, (('L', Const), (0.7, Const), (x, Duplicated), (copy(A), Duplicated))),
        (IB.her!, (('U', Const), (0.7, Const), (complex.(x), Duplicated),
                   (complex.(A), Duplicated))),
        (IB.syr2!, (('L', Const), (0.7, Const), (x, Duplicated), (y, Duplicated),
                    (copy(A), Duplicated))),
        (IB.her2!, (('U', Const), (0.7, Const), (complex.(x), Duplicated),
                    (complex.(y), Duplicated), (complex.(A), Duplicated))),
        (IB.trsv!, (('L', Const), ('T', Const), ('N', Const), (A, Duplicated),
                    (copy(x), Duplicated))),
        (IB.trmv!, (('U', Const), ('C', Const), ('N', Const), (complex.(A), Duplicated),
                    (complex.(x), Duplicated))))
        test_forward(f, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(f, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast batch differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261028)
    A = [4.0 0.2; 0.3 5.0]
    X, Y = [1.0 2.0; 3.0 4.0], [2.0 3.0; 4.0 5.0]
    As = cat(A, A; dims=3)
    tangent = ForwardDiff.derivative(0.0) do a
        out = zero(a) .+ Y
        IB.gemv_batch!('N', a, A, X, 0, out, IB.Fast())
        sum(out)
    end
    @test tangent ≈ sum(A * X)
    for (f, args) in (
        (IB.gemv_batch!, (('T', Const), (0.7, Const), (A, Duplicated),
                          (X, Duplicated), (0.2, Const), (copy(Y), Duplicated))),
        (IB.ger_batch!, ((0.7, Const), (X, Duplicated), (Y, Duplicated),
                         (copy(As), Duplicated))),
        (IB.gerc_batch!, ((0.7, Const), (complex.(X), Duplicated),
                          (complex.(Y), Duplicated), (complex.(As), Duplicated))),
        (IB.trsv_batch!, (('L', Const), ('T', Const), ('N', Const),
                          (As, Duplicated), (copy(X), Duplicated))),
        (IB.nrm2_batch!, ((zeros(2), Duplicated), (X, Duplicated))))
        test_forward(f, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(f, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast GEMM differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261029)
    A, B, C = [1.0 2.0; 3.0 4.0], [2.0 3.0; 4.0 5.0], zeros(2, 2)
    tangent = ForwardDiff.derivative(0.0) do a
        IB.gemm!('N', 'N', a, A, B, 0, zero(a) .+ C, IB.Fast()) |> sum
    end
    @test tangent ≈ sum(A * B)
    for T in (Float64, ComplexF64), ta in ('N', 'C'), tb in ('N', 'T')
        args = ((ta, Const), (tb, Const), (0.7, Const), (T.(A), Duplicated),
                (T.(B), Duplicated), (0.2, Const), (T.(C), Duplicated))
        test_forward(IB.gemm!, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(IB.gemm!, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast SYMM HEMM differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261030)
    A, B = [1.0 2.0; 3.0 4.0], [2.0 3.0; 4.0 5.0]
    for f in (IB.symm!, IB.hemm!), side in ('L', 'R')
        tangent = ForwardDiff.derivative(0.0) do a
            sum(f(side, 'U', a, A, B, 0, zeros(typeof(a), 2, 2), IB.Fast()))
        end
        @test tangent ≈ sum(f(side, 'U', 1, A, B, 0, zeros(2, 2)))
        T = f === IB.hemm! ? ComplexF64 : Float64
        args = ((side, Const), ('L', Const), (0.7, Const), (T.(A), Duplicated),
                (T.(B), Duplicated), (0.2, Const), (zeros(T, 2, 2), Duplicated))
        test_forward(f, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(f, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast SYRK HERK differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261031)
    A = [1.0 2.0; 3.0 4.0]
    for f in (IB.syrk!, IB.herk!), trans in ('N', f === IB.herk! ? 'C' : 'T')
        tangent = ForwardDiff.derivative(0.0) do a
            sum(f('U', trans, a, A, 0, zeros(typeof(a), 2, 2), IB.Fast()))
        end
        @test tangent ≈ sum(f('U', trans, 1, A, 0, zeros(2, 2)))
        T = f === IB.herk! ? ComplexF64 : Float64
        args = (('L', Const), (trans, Const), (0.7, Const), (T.(A), Duplicated),
                (0.2, Const), (zeros(T, 2, 2), Duplicated))
        test_forward(f, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(f, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast SYR2K HER2K differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261101)
    A, B = [1.0 2.0; 3.0 4.0], [2.0 3.0; 4.0 5.0]
    for f in (IB.syr2k!, IB.her2k!), trans in ('N', f === IB.her2k! ? 'C' : 'T')
        tangent = ForwardDiff.derivative(0.0) do a
            sum(f('U', trans, a, A, B, 0, zeros(typeof(a), 2, 2), IB.Fast()))
        end
        @test tangent ≈ sum(f('U', trans, 1, A, B, 0, zeros(2, 2)))
        T = f === IB.her2k! ? ComplexF64 : Float64
        alpha = T <: Complex ? T(0.7 + 0.2im) : T(0.7)
        args = (('L', Const), (trans, Const), (alpha, Const), (T.(A), Duplicated),
                (T.(B), Duplicated), (0.2, Const), (zeros(T, 2, 2), Duplicated))
        test_forward(f, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(f, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast GEMMT differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261102)
    A, B = [1.0 2.0; 3.0 4.0], [2.0 3.0; 4.0 5.0]
    tangent = ForwardDiff.derivative(0.0) do a
        sum(IB.gemmt!('U', 'N', 'N', a, A, B, 0, zeros(typeof(a), 2, 2), IB.Fast()))
    end
    @test tangent ≈ sum(IB.gemmt!('U', 'N', 'N', 1, A, B, 0, zeros(2, 2)))
    for T in (Float64, ComplexF64), (ta, tb) in (('N', 'T'), ('C', 'N'))
        args = (('L', Const), (ta, Const), (tb, Const), (0.7, Const),
                (T.(A), Duplicated), (T.(B), Duplicated), (0.2, Const),
                (zeros(T, 2, 2), Duplicated))
        test_forward(IB.gemmt!, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(IB.gemmt!, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast TRSM differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261103)
    A, B = [4.0 0.2; 0.3 5.0], [2.0 3.0; 4.0 5.0]
    tangent = ForwardDiff.derivative(0.0) do a
        sum(IB.trsm!('L', 'U', 'N', 'N', a, A, zero(a) .+ B, IB.Fast()))
    end
    @test tangent ≈ sum(IB.trsm!('L', 'U', 'N', 'N', 1, A, copy(B)))
    for T in (Float64, ComplexF64), side in ('L', 'R'),
        policy in (IB.Fast(), IB.Sided(IB.Fast(), IB.Reference()),
                   IB.Sided(IB.Reference(), IB.Fast()))
        args = ((side, Const), ('L', Const), ('C', Const), ('N', Const),
                (0.7, Const), (T.(A), Duplicated), (T.(B), Duplicated))
        test_forward(IB.trsm!, Duplicated, args..., (policy, Const); rng)
        test_reverse(IB.trsm!, Duplicated, args..., (policy, Const); rng)
    end
end

@testitem "Enzyme rules: Fast TRMM differentiation" tags = [:enzyme, :ad] begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261104)
    A, B = [4.0 0.2; 0.3 5.0], [2.0 3.0; 4.0 5.0]
    tangent = ForwardDiff.derivative(0.0) do a
        sum(IB.trmm!('L', 'U', 'N', 'N', a, A, zero(a) .+ B, IB.Fast()))
    end
    @test tangent ≈ sum(IB.trmm!('L', 'U', 'N', 'N', 1, A, copy(B)))
    for T in (Float64, ComplexF64), side in ('L', 'R')
        # The real left call packs even this small problem. Complex left
        # calls exercise Fast's workspace-validated unpacked selection.
        alg = IB.Fast(trmm_pack_order=0, trmm_pack_columns=0)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, side, 2, 2, alg))
        args = ((side, Const), ('L', Const), ('C', Const), ('U', Const),
                (0.7, Const), (T.(A), Duplicated), (T.(B), Duplicated))
        test_forward(IB.trmm!, Duplicated, args..., (ws, Const), (alg, Const); rng)
        test_reverse(IB.trmm!, Duplicated, args..., (ws, Const), (alg, Const); rng)
    end
    args = (('L', Const), ('U', Const), ('N', Const), ('N', Const))
    test_forward(IB.trmm!, Duplicated, args..., (0.7, Duplicated), (A, Duplicated),
                 (B, Duplicated), (IB.Fast(), Const); rng)
    test_reverse(IB.trmm!, Duplicated, args..., (0.7, Active), (A, Duplicated),
                 (B, Duplicated), (IB.Fast(), Const); rng)
    # B-only activity uses a separate reverse path from the A pullback.
    test_reverse(IB.trmm!, Duplicated, args..., (0.7, Const), (A, Const),
                 (B, Duplicated), (IB.Fast(), Const); rng)
end

@testitem "Enzyme rules: Fast QR schedule and differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    const Ext = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
    rng = StableRNG(20261105)
    for T in (Float64, ComplexF64, Float16), crossover in (0, 2, 64)
        policy = IB.Fast(qr_crossover=crossover)
        @test Ext.qr_pullback_algorithm(T, (Const(policy),), 9, 7) === IB.default_geqrf(T)
        for ws in (UInt8[], Memory{UInt8}(undef, 0), view(zeros(UInt8, 3), 2:1))
            @test Ext.qr_pullback_algorithm(T, (Const(ws), Const(policy)), 9, 7) ===
                  IB.fast_qr(T, policy, 9, 7)
        end
    end
    # The pullback follows the primal call: a call without an algorithm runs
    # Fast(), and Fast without a workspace runs the blocked QR from the work
    # at which it takes the workspace of the task, for the BLAS types.
    n = 96
    @test n^3 >= IB.TASK_WORKSPACE_WORK
    for T in (Float64, ComplexF64, Float16), rest in ((), (Const(IB.Fast()),))
        @test Ext.qr_pullback_algorithm(T, rest, 9, 7) === IB.default_geqrf(T)
        @test Ext.qr_pullback_algorithm(T, rest, n, n) ===
              (T === Float16 ? IB.default_geqrf(T) : IB.fast_qr(T, IB.Fast(), n, n))
        @test Ext.qr_pullback_algorithm(T, (Const(UInt8[]), rest...), 9, 7) ===
              IB.fast_qr(T, IB.Fast(), 9, 7)
    end
    for T in (Float64, ComplexF64), workspace in (false, true)
        A = randn(rng, T, 4, 3)
        policy = IB.Fast(qr_crossover=0)
        ws = zeros(UInt8, IB.geqrf_workspace_size(T, 4, 3, policy))
        rest = workspace ? ((ws, Const), (policy, Const)) : ((policy, Const),)
        test_forward(IB.geqrf!, Duplicated, (A, Duplicated), (zeros(T, 3), Duplicated),
                     rest...; rng)
        test_reverse(IB.geqrf!, Duplicated, (A, Duplicated), (zeros(T, 3), Duplicated),
                     rest...; rng)
    end
    # More than one panel: compare the actual reverse rule with the explicit
    # selected pullback, including cotangents of the stored reflectors and tau.
    for crossover in (0, 2, 64)
        m, n = 35, 34
        A = randn(rng, m, n)
        G, dtau = randn(rng, m, n), randn(rng, n)
        policy = IB.Fast(qr_crossover=crossover)
        ws = zeros(UInt8, IB.geqrf_workspace_size(Float64, m, n, policy))
        F, tau = IB.geqrf!(copy(A), zeros(n), ws, policy)
        inner = IB.fast_qr(Float64, policy, m, n)
        pws = zeros(UInt8, IB.geqrf_pullback_workspace_size(Float64, m, n, inner))
        expected = IB.geqrf_pullback!(F, tau, copy(G), copy(dtau), pws, inner)
        loss(A, tau, ws, policy, G, dtau) = begin
            IB.geqrf!(A, tau, ws, policy)
            sum(A .* G) + sum(tau .* dtau)
        end
        dA, dinputtau = zeros(m, n), zeros(n)
        autodiff(Reverse, loss, Active, Duplicated(copy(A), dA),
                 Duplicated(zeros(n), dinputtau), Const(ws), Const(policy), Const(G), Const(dtau))
        @test isequal(dA, expected)
        @test iszero(dinputtau)
        # The norm of R is the norm of the original matrix, independently of schedule.
        normloss(A, ws, policy) = begin
            factored = first(IB.geqrf!(A, zeros(size(A, 2)), ws, policy))
            sum(abs2, UpperTriangular(view(factored, 1:size(A, 2), :)))
        end
        fill!(dA, 0)
        autodiff(Reverse, normloss, Active, Duplicated(copy(A), dA), Const(ws), Const(policy))
        @test dA ≈ 2A rtol=1e-10 atol=1e-10
    end
end

# The rule of the triple products reads the algorithm for its compute type
# only (`precision_algorithm`, ext/enzyme/common.jl), and a call without an
# algorithm runs Fast, so test/enzyme_tests.jl checks the derivative code of
# these calls: `gemm3!`, `gemmw!` and `syrkw!` on real arrays, `gemm3!`,
# `gemmw!` and `herkw!` on complex ones. The items here keep the form with an
# algorithm after the workspace, and the symmetric product of complex arrays,
# whose chain transposes without conjugating.
@testitem "Enzyme rules: Fast weighted product differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261106)
    # Scratch contents are unspecified and depend on the buffer alignment.
    weighted_fast(f, args...) = f(args..., zeros(UInt8, 1 << 14), IB.Fast())
    T = ComplexF64
    A, d = T[1 2; 3 4], [0.7, -0.2]
    args = ((IB.syrkw!, Const), ('U', Const), ('T', Const), (0.7, Const), (A, Duplicated),
            (d, Duplicated), (0.2, Const), (zeros(T, 2, 2), Duplicated))
    test_forward(weighted_fast, Duplicated, args...; rng)
    test_reverse(weighted_fast, Duplicated, args...; rng)
end

@testitem "Enzyme rules: Fast triple product differentiation" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261107)
    # Scratch bytes are not part of the differentiated result.
    triple_fast(args...) = IB.gemm3!(args..., zeros(UInt8, 1 << 14), IB.Fast())
    for T in (Float64,), order in ('L', 'R')
        args = ((order, Const), ('C', Const), ('N', Const), (0.7, Const),
                (randn(rng, T, 2, 2), Duplicated), (randn(rng, T, 2, 2), Duplicated),
                (randn(rng, T, 2, 2), Duplicated), (0.2, Const),
                (randn(rng, T, 2, 2), Duplicated))
        test_forward(triple_fast, Duplicated, args...; rng)
        test_reverse(triple_fast, Duplicated, args...; rng)
    end
end
