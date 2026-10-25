@testitem "Enzyme rules: Fast level 1 differentiation" begin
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

@testitem "Enzyme rules: Fast level 2 differentiation" begin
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

@testitem "Enzyme rules: Fast batch differentiation" begin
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

@testitem "Enzyme rules: Fast GEMM differentiation" begin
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

@testitem "Enzyme rules: Fast SYMM HEMM differentiation" begin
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

@testitem "Enzyme rules: Fast SYRK HERK differentiation" begin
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

@testitem "Enzyme rules: Fast SYR2K HER2K differentiation" begin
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

@testitem "Enzyme rules: Fast GEMMT differentiation" begin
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

@testitem "Enzyme rules: Fast TRSM differentiation" begin
    using ForwardDiff, Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261103)
    A, B = [4.0 0.2; 0.3 5.0], [2.0 3.0; 4.0 5.0]
    tangent = ForwardDiff.derivative(0.0) do a
        sum(IB.trsm!('L', 'U', 'N', 'N', a, A, zero(a) .+ B, IB.Fast()))
    end
    @test tangent ≈ sum(IB.trsm!('L', 'U', 'N', 'N', 1, A, copy(B)))
    for T in (Float64, ComplexF64), side in ('L', 'R')
        args = ((side, Const), ('L', Const), ('C', Const), ('N', Const),
                (0.7, Const), (T.(A), Duplicated), (T.(B), Duplicated))
        test_forward(IB.trsm!, Duplicated, args..., (IB.Fast(), Const); rng)
        test_reverse(IB.trsm!, Duplicated, args..., (IB.Fast(), Const); rng)
    end
end

@testitem "Enzyme rules: Fast TRMM differentiation" begin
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
