@testitem "product shadows with zero and real scalars" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    function pull(f, args...)
        cfg = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1 + length(args)),false,false}()
        aug = EnzymeRules.augmented_primal(cfg, Const(f), Const, args...)
        EnzymeRules.reverse(cfg, Const(f), Const, aug.tape, args...)
    end
    ws = zeros(UInt8, IB.gemmw_workspace_size(Float64, 1, 1, 1))
    A = Duplicated(ones(1, 1), fill(7., 1, 1))
    C = Duplicated(ones(1, 1), ones(1, 1))
    N = Const('N')
    pull(IB.gemmw!, N, N, Const(0.), A, Const([2.]), Const(fill(floatmax(Float64), 1, 1)),
         Const(0.), C, Const(ws), Const(IB.Reference()))
    @test only(A.dval) == 7
    @test iszero(only(C.dval))
    X = Const(ones(ComplexF64, 1, 1))
    for (f, flags) in ((IB.gemm!, (N, N)), (IB.symm!, (Const('L'), Const('U'))),
                       (IB.gemv_batch!, (N,)), (IB.gemv!, (N,)), (IB.symv!, (Const('L'),)),
                       (IB.hemv!, (Const('L'),)))
        vector = f in (IB.gemv!, IB.symv!, IB.hemv!)
        operand = vector ? ones(ComplexF64, 1) : ones(ComplexF64, 1, 1)
        # Without an algorithm, hemv! takes its direct branch.
        for alg in (vector ? ((Const(IB.Reference()),), ()) : ((Const(IB.Reference()),),))
            Z = Duplicated(zero(operand), fill(complex(Inf, 3.), size(operand)))
            pull(f, flags..., Const(1.), X, Const(operand), Const(2.), Z, alg...)
            @test only(Z.dval) == complex(Inf, 6.)
        end
    end
    for db in (0., 1e-100)
        Y = Duplicated(fill(NaN32, 1, 1), fill(NaN32, 1, 1))
        B = Const(ones(Float32, 1, 1))
        cfg = EnzymeRules.FwdConfig{false,false,1,false,false}()
        EnzymeRules.forward(cfg, Const(IB.gemmt!), Duplicated, Const('L'), N, N,
                            Const(1.), B, B, Duplicated(0., db), Y, Const(IB.Reference()))
        @test iszero(only(Y.dval))
        for (f, flags) in ((IB.gemm!, (N, N)), (IB.symm!, (Const('L'), Const('U'))),
                           (IB.gemv_batch!, (N,)), (IB.gemv!, (N,)))
            operand = f === IB.gemv! ? ones(Float32, 1) : ones(Float32, 1, 1)
            shadow = Duplicated(fill(NaN32, size(operand)), fill(NaN32, size(operand)))
            EnzymeRules.forward(cfg, Const(f), Duplicated, flags..., Const(1.), B,
                                Const(operand), Duplicated(0., db), shadow, Const(IB.Reference()))
            @test iszero(only(shadow.dval))
        end
    end
end

@testitem "product tapes preserve overwritten inputs and active beta" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Active, Const, Duplicated
    const IB = InnerBLAS
    N, L = Const('N'), Const('L')
    for (f, flags) in ((IB.gemv!, (N,)), (IB.symv!, (L,)), (IB.hemv!, (L,)),
                       (IB.gemv_batch!, (N,)), (IB.gemmt!, (L, N, N)))
        dims = f in (IB.gemv!, IB.symv!, IB.hemv!) ? (1,) : (1, 1)
        A = Duplicated(fill(2., 1, 1), zeros(1, 1))
        x = Duplicated(fill(3., dims), zeros(dims))
        y = Duplicated(fill(5., dims), ones(dims))
        args = (flags..., Active(1.), A, x, Active(2.), y, Const(IB.Reference()))
        # Simulate writes to both inputs between the primal and reverse passes.
        first_input = length(flags) + 3
        ow = ntuple(i -> i in (first_input, first_input + 1), length(args) + 1)
        cfg = EnzymeRules.RevConfig{false,false,1,ow,false,false}()
        aug = EnzymeRules.augmented_primal(cfg, Const(f), Const, args...)
        fill!(A.val, NaN)
        fill!(x.val, NaN)
        grads = EnzymeRules.reverse(cfg, Const(f), Const, aug.tape, args...)
        @test grads[length(flags) + 1] == 6
        @test grads[length(flags) + 4] == 5
        @test only(A.dval) == 3
        @test only(x.dval) == 2
        @test only(y.dval) == 2
    end
end
