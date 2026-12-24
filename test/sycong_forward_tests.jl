@testitem "Enzyme rules: symmetric congruence with two active scalar directions" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, BatchDuplicated, Const
    using LinearAlgebra
    const IB = InnerBLAS
    cfg = EnzymeRules.FwdConfig{true,true,2,false,false}()
    alg = IB.Reference()
    A = ComplexF64[2 im 1; NaN 3 2im; NaN NaN 4]
    S = Matrix(Symmetric(A, :U))
    V = ComplexF64[1 im; 2 3; -im 4]
    C0 = ComplexF64[1 9im; 3 4]
    α = BatchDuplicated(2.0, (0.5, -1.0))
    β = BatchDuplicated(3.0, (0.0, 1.0))
    for t in ('N', 'T')
        U = t == 'N' ? copy(transpose(V)) : copy(V)
        dU = (fill(1.0 + 2im, size(U)), -U)
        dA = (ones(ComplexF64, 3, 3), copy(A))
        dC = (copy(C0), -C0)
        C = BatchDuplicated(copy(C0), map(copy, dC))
        ws = zeros(UInt8, IB.sycong_workspace_size(ComplexF64, t, 3, 2, alg))
        args = (Const('L'), Const(t), Const('U'), α, BatchDuplicated(A, dA),
                BatchDuplicated(U, dU), β, C, Const(ws), Const(alg))
        r = EnzymeRules.forward(cfg, Const(IB.sycong!), typeof(C), args...)
        @test r.val === C.val
        P = transpose(V) * S * V
        @test C.val == tril(α.val * P + β.val * C0) + triu(C0, 1)
        for j in 1:2
            dV = t == 'N' ? transpose(dU[j]) : dU[j]
            dS = Matrix(Symmetric(dA[j], :U))
            dP = transpose(dV) * S * V + transpose(V) * dS * V + transpose(V) * S * dV
            expected = α.dval[j] * P + α.val * dP + β.dval[j] * C0 + β.val * dC[j]
            @test r.dval[j] === C.dval[j]
            @test C.dval[j] == tril(expected) + triu(dC[j], 1)
        end
    end
end

@testitem "Enzyme rules: ForwardDiff through the symmetric congruence tangent" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    using ForwardDiff
    const IB = InnerBLAS
    function tangent(u)
        T = typeof(u)
        alg = IB.Reference()
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', 1, 1, alg))
        cfg = EnzymeRules.FwdConfig{true,true,1,false,false}()
        A = fill(3 * one(u), 1, 1)
        U = Duplicated(fill(u, 1, 1), fill(one(u), 1, 1))
        C = Duplicated(fill(T(NaN), 1, 1), fill(T(NaN), 1, 1))
        args = (Const('U'), Const('T'), Const('L'), Const(1.0), Const(A), U, Const(0.0),
                C, Const(ws), Const(alg))
        r = @inferred EnzymeRules.forward(cfg, Const(IB.sycong!), Duplicated, args...)
        @test r.val === C.val && r.dval === C.dval
        return only(r.dval)
    end
    # The primal is 3u². Its first and second derivatives are 6u and 6.
    @test tangent(2.0) == 12.0
    @test ForwardDiff.derivative(tangent, 2.0) == 6.0
end
