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

@testitem "Enzyme rules: symmetric congruence reuses scratch for each direction" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, BatchDuplicated, Const
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3105)
    cfg = EnzymeRules.FwdConfig{true,true,2,false,false}()
    alg = IB.Split(IB.Fast())
    m, n = 7, 3
    stepped(p, q) = view(randn(rng, ComplexF64, 2p, q), 2:2:2p, :)
    for (t, ua, uc) in (('N', 'L', 'U'), ('T', 'U', 'L'))
        p, q = t == 'T' ? (m, n) : (n, m)
        A = BatchDuplicated(stepped(m, m), (stepped(m, m), stepped(m, m)))
        U = BatchDuplicated(stepped(p, q), (stepped(p, q), stepped(p, q)))
        C = BatchDuplicated(stepped(n, n), (stepped(n, n), stepped(n, n)))
        for M in (A.val, A.dval...), j in 1:m, i in 1:m
            (ua == 'L' ? i < j : i > j) && (M[i, j] = NaN)
        end
        foreach(M -> fill!(M, NaN), C.dval)
        C0, dC0 = copy(C.val), copy(C.dval[1])
        α = BatchDuplicated(0.5 + 0.25im, (0.0im, 0.75 - 0.5im))
        β = BatchDuplicated(0.0, (0.0, -0.25))
        bytes = IB.sycong_workspace_size(ComplexF64, t, m, n, alg)
        storage = fill(0xff, bytes + 2)
        ws = view(storage, 2:(bytes + 1))
        args = (Const(uc), Const(t), Const(ua), α, A, U, β, C, Const(ws), Const(alg))
        short = view(ws, 1:(bytes - 1))
        @test_throws ArgumentError EnzymeRules.forward(cfg, Const(IB.sycong!), typeof(C),
                                                       args[1:8]..., Const(short), Const(alg))
        @test all(==(0xff), storage) && C.val == C0 && all(d -> isequal(d, dC0), C.dval)
        r = EnzymeRules.forward(cfg, Const(IB.sycong!), typeof(C), args...)
        @test r.val === C.val && first(storage) == last(storage) == 0xff
        # The BLAS reference requires unit row stride. Only its inputs are copied.
        S = Matrix(Symmetric(A.val, Symbol(ua)))
        V = t == 'T' ? copy(U.val) : copy(transpose(U.val))
        P = transpose(V) * S * V
        stored = uc == 'L' ? tril : triu
        opposite = uc == 'L' ? triu : tril
        offset = uc == 'L' ? 1 : -1
        @test stored(C.val) ≈ stored(α.val * P) rtol=32(m+n)*eps()
        @test opposite(C.val, offset) == opposite(C0, offset)
        for k in 1:2
            dS = Matrix(Symmetric(A.dval[k], Symbol(ua)))
            dV = t == 'T' ? copy(U.dval[k]) : copy(transpose(U.dval[k]))
            dP = transpose(dV) * S * V + transpose(V) * dS * V + transpose(V) * S * dV
            expected = α.val * dP + α.dval[k] * P + β.dval[k] * C0
            @test r.dval[k] === C.dval[k]
            @test stored(C.dval[k]) ≈ stored(expected) rtol=32(m+n)*eps()
            @test isequal(opposite(C.dval[k], offset), opposite(dC0, offset))
        end

        # With both scalars zero, only the second direction needs the product.
        for M in (A.dval..., U.dval..., C.val, C.dval...)
            fill!(M, NaN)
        end
        α0 = BatchDuplicated(0.0im, (0.0im, 0.25im))
        β0 = BatchDuplicated(0.0, (0.0, 0.0))
        args0 = (Const(uc), Const(t), Const(ua), α0, A, U, β0, C, Const(ws), Const(alg))
        EnzymeRules.forward(cfg, Const(IB.sycong!), typeof(C), args0...)
        @test iszero(stored(C.val)) && iszero(stored(C.dval[1]))
        @test stored(C.dval[2]) ≈ stored(0.25im * P) rtol=32(m+n)*eps()
    end
end

@testitem "Enzyme rules: symmetric congruence forward storage with a split workspace" tags = [:enzyme, :ad, :allocation] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    function storage(m, n)
        cfg = EnzymeRules.FwdConfig{true,true,1,false,false}()
        alg = IB.Split(IB.Fast())
        ws = zeros(UInt8, IB.sycong_workspace_size(Float64, 'T', m, n, alg))
        A = Duplicated(ones(m, m), fill(2.0, m, m))
        U = Duplicated(ones(m, n), fill(-0.5, m, n))
        C = Duplicated(zeros(n, n), ones(n, n))
        args = (Const('L'), Const('T'), Const('U'), Const(0.5), A, U, Const(0.25),
                C, Const(ws), Const(alg))
        run() = EnzymeRules.forward(cfg, Const(IB.sycong!), Duplicated, args...)
        r = run()
        @test r.val[n, 1] == 0.5m^2 && r.dval[n, 1] == 0.5m^2 + 0.25
        return @allocated run()
    end
    # The dynamic rule call may box the annotations, independently of the orders.
    small = storage(7, 3)
    @test storage(65, 17) <= small + 1024
end
