@testitem "Enzyme rules: structured triple chains: dense oracle and adjoint identity" tags = [:enzyme, :ad] begin
    using EnzymeCore, LinearAlgebra, Random
    using EnzymeCore: Const, Duplicated
    const E = Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt)
    rng = MersenneTwister(531)
    op(t, A) = t == 'N' ? A : t == 'T' ? transpose(A) : adjoint(A)
    function dense_factor(f, h)
        M = E.value(f.src)
        f.src isa Duplicated && (M = M + h * f.src.dval)
        V = f.kind === :plain ? M :
            f.kind === :diag ? Matrix(Diagonal(M)) :
            f.kind === :sym ? Matrix(Symmetric(M, f.lower ? :L : :U)) :
            f.kind === :herm ? Matrix(Hermitian(M, f.lower ? :L : :U)) :
            Matrix(f.lower ? LowerTriangular(M) : UpperTriangular(M))
        f.kind === :invtri && (V = inv(V))
        return op(f.op, V)
    end
    dense_product(fs, h) = reduce(*, (dense_factor(f, h) for f in fs))
    function check_chain(chains, ::Type{T}) where {T}
        fs = chains[1][2]
        vals = E.chain_values(T, chains)
        P = E.chain_product(vals[1], fs)
        tol = 100 * eps(real(T))
        @test P ≈ dense_product(fs, zero(real(T))) rtol=tol atol=tol
        tangent = E.chain_tangent(T, vals[1], fs)
        h = cbrt(eps(real(T)))
        difference = (dense_product(fs, h) - dense_product(fs, -h)) / (2h)
        @test tangent ≈ difference rtol=20h^2 atol=20h^2
        G = randn(rng, T, size(P))
        lhs = real(dot(G, tangent))
        directions = IdDict()
        for f in fs
            f.src isa Duplicated || continue
            shadow = f.src.dval
            haskey(directions, shadow) || (directions[shadow] = copy(shadow))
        end
        for shadow in keys(directions)
            fill!(shadow, 0)
        end
        E.chain_pullback!(vals[1], fs, G)
        rhs = sum(real(dot(direction, shadow)) for (shadow, direction) in directions)
        @test lhs ≈ rhs rtol=tol atol=tol
    end
    # The chain code is generic in the element type and branches only on
    # real against complex: one type of each.
    for T in (Float64, ComplexF64), t in ('N', 'T', 'C')
        for active_diagonal in (false, true), k in (0, 1, 5)
            A, B, d = randn(rng, T, 3, k), randn(rng, T, k, 2), randn(rng, T, k)
            a = Duplicated(A, randn(rng, T, size(A)))
            b = Duplicated(B, randn(rng, T, size(B)))
            weight = active_diagonal ? Duplicated(d, randn(rng, T, k)) : Const(d)
            fs = (E.ChainFactor('N', :plain, a), E.ChainFactor(t, :diag, weight),
                  E.ChainFactor('N', :plain, b))
            check_chain(((:alpha, fs),), T)
        end
        for lower in (false, true), herm in (false, true), tail in ('N', 'T', 'C')
            A = randn(rng, T, 5, 5)
            B = randn(rng, T, 5, 5)
            B[diagind(B)] .+= 10
            a, b = Duplicated(A, randn(rng, T, 5, 5)), Duplicated(B, randn(rng, T, 5, 5))
            fs = (E.ChainFactor(t, :invtri, b, lower),
                  E.ChainFactor('N', herm ? :herm : :sym, a, lower),
                  E.ChainFactor(tail, :invtri, b, lower))
            chains = ((:alpha, fs),)
            vals = E.chain_values(T, chains)
            @test vals[1][1] === vals[1][3]
            @test vals[1][1] isa E.InverseTriangle
            check_chain(chains, T)
            saved_product = E.chain_product(vals[1], fs)
            fill!(B, T(NaN))
            @test E.chain_product(vals[1], fs) == saved_product
        end
    end
end

@testitem "Enzyme rules: widened weighted chains retain compute precision" tags = [:enzyme, :ad] begin
    using EnzymeCore
    using EnzymeCore: Const, Duplicated
    const IB = InnerBLAS
    const ER = EnzymeCore.EnzymeRules
    cfg = ER.FwdConfig{true,true,1,false,false}()
    alg = IB.Widened{Float64}(IB.Fast())
    A = reshape(Float32[1e8, 1, -1e8], 1, 3)
    d, B = ones(Float32, 3), ones(Float32, 3, 1)
    ws = zeros(UInt8, IB.gemmw_workspace_size(Float32, 1, 1, 3, alg))
    for S in (Float16, Float32)
        C, dC = fill(S(NaN), 1, 1), fill(S(NaN), 1, 1)
        out = Duplicated(C, dC)
        ER.forward(cfg, Const(IB.gemmw!), typeof(out), Const('N'), Const('N'),
                   Const(1f0), Const(A), Const(d), Duplicated(B, ones(Float32, 3, 1)),
                   Const(0f0), out, Const(ws), Const(alg))
        @test C[1] == 1
        @test dC[1] == 1
    end
end

@testitem "Enzyme rules: widened inverse chains and stored triangles" tags = [:enzyme, :ad] begin
    using EnzymeCore, LinearAlgebra
    using EnzymeCore: Const, Duplicated
    const IB = InnerBLAS
    const ER = EnzymeCore.EnzymeRules
    cfg = ER.FwdConfig{true,true,1,false,false}()
    alg = IB.Widened{Float64}(IB.Fast())
    for S in (Float32, ComplexF32), (f, herm) in ((IB.sygst!, false), (IB.hegst!, true))
        R = promote_type(Float64, S)
        A = S[3 0.2 0.3; 0.2 4 0.5; 0.3 0.5 5]
        B = S[2 0 0; 0.1 3 0; 0.2 0.3 4]
        S <: Complex && (A[3, 1] += 0.2im; B[3, 1] += 0.1im)
        dA, dB = fill(S(0.1), 3, 3), Matrix(LowerTriangular(fill(S(0.2), 3, 3)))
        dense(M) = Matrix{R}(herm ? Hermitian(M, :L) : Symmetric(M, :L))
        op(M) = herm ? adjoint(M) : transpose(M)
        F, dF = LowerTriangular(Matrix{R}(B)), LowerTriangular(Matrix{R}(dB))
        Y = (F \ dense(A)) / op(F)
        dY = (F \ dense(dA)) / op(F) - F \ (dF * Y) - (Y * op(dF)) / op(F)
        oldA, olddA = copy(A), copy(dA)
        ws = zeros(UInt8, IB.hegst_workspace_size(S, 1, 3, alg))
        out = Duplicated(A, dA)
        ER.forward(cfg, Const(f), typeof(out), Const(1), Const('L'), out,
                   Duplicated(B, dB), Const(ws), Const(alg))
        @test Matrix(LowerTriangular(A)) ≈ Matrix(LowerTriangular(S.(Y))) rtol=20eps(real(S))
        @test Matrix(LowerTriangular(dA)) ≈ Matrix(LowerTriangular(S.(dY))) rtol=20eps(real(S))
        @test [A[i, j] for j in 1:3 for i in 1:j-1] == [oldA[i, j] for j in 1:3 for i in 1:j-1]
        @test [dA[i, j] for j in 1:3 for i in 1:j-1] == [olddA[i, j] for j in 1:3 for i in 1:j-1]
    end
end
