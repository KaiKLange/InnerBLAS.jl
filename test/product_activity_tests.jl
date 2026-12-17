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
                       (IB.gemv_batch!, (N,)), (IB.gemv!, (N,)))
        operand = f === IB.gemv! ? ones(ComplexF64, 1) : ones(ComplexF64, 1, 1)
        Z = Duplicated(zero(operand), fill(complex(Inf, 3.), size(operand)))
        pull(f, flags..., Const(1.), X, Const(operand), Const(2.), Z, Const(IB.Reference()))
        @test only(Z.dval) == complex(Inf, 6.)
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
