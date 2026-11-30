@testitem "Fast coverage: widened derivative precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs, LinearAlgebra
    const IB=InnerBLAS
    rng=StableRNG(20261112)
    alg=IB.Widened{Float64}(IB.Fast())
    # Exact cancellation distinguishes Float64 compute from storage arithmetic.
    for f in (IB.axpy!, IB.scal!)
        x=Float32[1e8,1,-1e8]; dx=ones(Float32,3)
        if f===IB.axpy!
            g=only(autodiff(Reverse,f,Const,Active(0.0),Const(x),Duplicated(zeros(Float32,3),dx),Const(alg)))
        else
            g=only(autodiff(Reverse,f,Const,Active(0.0),Duplicated(x,dx),Const(alg)))
        end
        @test g[1]==1.0
    end
    for f in (IB.symv!,IB.hemv!)
        A=Float32[1e8 1 -1e8; 0 1 0; 0 0 1]
        y,dy=zeros(Float32,3),zeros(Float32,3)
        autodiff(Forward,f,Const('U'),Const(1),Const(A),Duplicated(ones(Float32,3),ones(Float32,3)),Const(0),Duplicated(y,dy),Const(alg))
        @test y[1]==dy[1]==1
    end
    for f in (IB.syrk!,IB.herk!,IB.syr2k!,IB.her2k!,IB.gemmt!)
        C=Float32[1e8 0;1 -1e8]; dC=ones(Float32,2,2); A=ones(Float32,2,3)
        args=f===IB.gemmt! ? (Const('L'),Const('N'),Const('T'),Const(0),Const(A),Const(A)) :
             f in (IB.syrk!,IB.herk!) ? (Const('L'),Const('N'),Const(0),Const(A)) :
             (Const('L'),Const('N'),Const(0),Const(A),Const(A))
        g=only(autodiff(Reverse,f,Const,args...,Active(1.0),Duplicated(C,dC),Const(alg)))
        @test g[end-2]==1.0
    end
    @noinline function check_case(f::F, args::A, alg::P, rng) where {F,A,P}
        forward_args=map(a->(a,a isa AbstractChar ? Const : Duplicated),args)
        reverse_args=map(a->(a,a isa AbstractChar ? Const : a isa Number ? Active : Duplicated),args)
        ret=f in (IB.nrm2,IB.asum) ? Active : Duplicated
        test_forward(f,Duplicated,forward_args...,(alg,Const);rng)
        # rot returns a pair; the existing tests cover reverse via custom rules.
        f===IB.rot! || test_reverse(f,ret,reverse_args...,(alg,Const);rng)
        return nothing
    end
    for T in (Float64,ComplexF64)
        x,y=randn(rng,T,3),randn(rng,T,3); A=randn(rng,T,3,3); B=randn(rng,T,3,3); C=randn(rng,T,3,3)
        cases=Any[(IB.axpy!,(0.7,x,y)),(IB.axpby!,(0.7,x,0.2,y)),(IB.scal!,(0.7,x)),
               (IB.asum,(x,)),(IB.nrm2,(x,)),(IB.rot!,(x,y,0.6,0.8)),
               (IB.ger!,(0.7,x,y,A)),(IB.gerc!,(0.7,x,y,A)),
               (IB.symv!,('U',0.7,A,x,0.2,y)),(IB.hemv!,('L',0.7,A,x,0.2,y)),
               (IB.syr!,('U',0.7,x,A)),(IB.her!,('L',0.7,x,A)),
               (IB.syr2!,('U',0.7,x,y,A)),(IB.her2!,('L',0.7,x,y,A)),
               (IB.syrk!,('U','N',0.7,A,0.2,C)),(IB.herk!,('L','N',0.7,A,0.2,C)),
               (IB.syr2k!,('U','N',0.7,A,B,0.2,C)),(IB.her2k!,('L','N',0.7,A,B,0.2,C)),
               (IB.gemmt!,('U','C','T',0.7,A,B,0.2,C))]
        for (f,args) in cases
            check_case(f, args, alg, rng)
        end
    end
end

@testitem "Enzyme rules: complex symmetric reduction agrees with finite differences" tags = [:enzyme, :ad] begin
    using EnzymeCore: Const, Duplicated, EnzymeRules
    using LinearAlgebra
    const IB = InnerBLAS
    X = ComplexF64[3 0; 0.1+0.2im 4]
    L = ComplexF64[2 0; 0.5-0.2im 3]
    dX = ComplexF64[1+im 0; -0.5im -2]
    dL = ComplexF64[-0.5 0; 2im 1+im]
    seed = ComplexF64[1-im 0; 2 -0.5im]
    alg = IB.Widened{Float64}(IB.Fast())
    fw = EnzymeRules.FwdConfig{false,false,1,false,false}()
    rv = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 7),false,false}()
    f = Const(IB.sygst!)
    # The independent dense formula uses the transpose even for complex factors.
    function model(itype, A, F)
        S = Matrix(Symmetric(A, :L))
        return tril(itype == 1 ? (F \ S) / transpose(F) : transpose(F) * S * F)
    end
    h = cbrt(eps(Float64))
    for itype in 1:3
        ws = Const(zeros(UInt8, IB.hegst_workspace_size(ComplexF64, itype, 2, alg)))
        a, b = Duplicated(copy(X), copy(seed)), Duplicated(copy(L), zero(L))
        args = (Const(itype), Const('L'), a, b, ws, Const(alg))
        aug = EnzymeRules.augmented_primal(rv, f, Const, args...)
        EnzymeRules.reverse(rv, f, Const, aug.tape, args...)
        # Perturb one operand at a time so an error in one cotangent cannot
        # cancel an error in the other.
        for (dx, dl) in ((dX, zero(L)), (zero(X), dL))
            x, l = Duplicated(copy(X), copy(dx)), Duplicated(copy(L), copy(dl))
            EnzymeRules.forward(fw, f, Const, Const(itype), Const('L'), x, l, ws, Const(alg))
            plus = model(itype, X + h*dx, L + h*dl)
            minus = model(itype, X - h*dx, L - h*dl)
            tangent = (plus - minus) / (2h)
            @test x.dval ≈ tangent rtol=1e-8
            projected = real(dot(a.dval, dx) + dot(b.dval, dl))
            @test projected ≈ real(dot(seed, tangent)) rtol=1e-8 atol=1e-9
        end
    end
end

@testitem "Enzyme rules: widened congruence cotangents retain the unit term" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra
    const IB = InnerBLAS
    alg = IB.Widened{Float64}(IB.Fast())

    # The seed selects 8192² − 8193 × 8191 from U A Uᵀ. Rounding
    # each product to Float32 loses the unit difference in any sum order.
    split = IB.Split(alg)
    A = ones(Float32, 1, 1)
    U = reshape(Float32[8193, 8192, 8191], 3, 1)
    C, dC = zeros(Float32, 3, 3), zeros(Float32, 3, 3)
    dC[2, 2], dC[1, 3] = 1, -1
    ws = zeros(UInt8, IB.sycong_workspace_size(Float32, 'N', 1, 3, split))
    grads = only(autodiff(Reverse, IB.sycong!, Const, Const('U'), Const('N'), Const('U'),
                          Active(1f0), Const(A), Const(U), Const(0f0),
                          Duplicated(C, dC), Const(ws), Const(split)))
    @test grads[4] == 1f0

    # For Y = Lᵀ X L the last diagonal of the cotangent L G Lᵀ sums G's
    # diagonal because the last row of L is all ones.
    L = tril(ones(Float32, 3, 3))
    X = Matrix{Float32}(I, 3, 3)
    dX = Matrix(Diagonal(Float32[2^26, 1, -2^26]))
    ws = zeros(UInt8, IB.hegst_workspace_size(Float32, 2, 3, alg))
    autodiff(Reverse, IB.sygst!, Const, Const(2), Const('L'), Duplicated(X, dX),
             Const(L), Const(ws), Const(alg))
    @test dX[3, 3] == 1f0
end

@testitem "Fast coverage: wrapper QR derivatives" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261113)
    for T in (Float64,ComplexF64)
        # A nonzero final reflector tail avoids the complex zero-tau branch boundary.
        U = randn(rng, T, 4, 3)
        qr=IB.Blocked(2,IB.Fast(),IB.Fast(),IB.Unblocked(IB.Fast(),IB.Fast(),IB.Fast());crossover=1)
        runqr=(A,tau)->IB.geqrf!(A,tau,zeros(UInt8,IB.geqrf_workspace_size(T,size(A)...,qr)),qr)
        test_forward(runqr,Duplicated,(copy(U),Duplicated),(zeros(T,3),Duplicated);rng)
        test_reverse(runqr,Duplicated,(copy(U),Duplicated),(zeros(T,3),Duplicated);rng)
    end
end

@testitem "Fast coverage: widened chain derivative precision" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB = InnerBLAS
    alg = IB.Widened{Float64}(IB.Fast())
    # Chain matrices must widen before multiplying, not only when storing C.
    A=reshape(Float32[1e8,1,-1e8],1,3); B=ones(Float32,3,1); U=ones(Float32,1,1)
    C,dC=zeros(Float32,1,1),zeros(Float32,1,1)
    ws=zeros(UInt8,IB.gemm3_workspace_size(Float32,'L',1,3,1,1,alg))
    autodiff(Forward,IB.gemm3!,Const('L'),Const('N'),Const('N'),Const(1),Const(A),Const(B),
             Duplicated(U,ones(Float32,1,1)),Const(0),Duplicated(C,dC),Const(ws),Const(alg))
    @test C[1]==dC[1]==1
end

@testitem "Fast coverage: widened batch derivatives and stored norms" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB=InnerBLAS
    rng=StableRNG(20261114)
    alg=IB.Widened{Float64}(IB.Fast())
    for T in (Float64,ComplexF64)
        X,Y=randn(rng,T,3,2),randn(rng,T,4,2); A=randn(rng,T,3,4,2)
        for f in (IB.ger_batch!,IB.gerc_batch!)
            test_forward(f,Duplicated,(0.7,Duplicated),(X,Duplicated),(Y,Duplicated),(A,Duplicated),(alg,Const);rng)
            test_reverse(f,Duplicated,(0.7,Active),(X,Duplicated),(Y,Duplicated),(A,Duplicated),(alg,Const);rng)
        end
        test_forward(IB.nrm2_batch!,Duplicated,(zeros(real(T),2),Duplicated),(X,Duplicated),(alg,Const);rng)
        test_reverse(IB.nrm2_batch!,Duplicated,(zeros(real(T),2),Duplicated),(X,Duplicated),(alg,Const);rng)
    end
    # Norm storage can overflow although the compute-type norm is finite.
    X=fill(Float32(3e38),2,1); r=zeros(Float32,1); dr=zeros(Float32,1)
    autodiff(Forward,IB.nrm2_batch!,Duplicated(r,dr),Duplicated(X,ones(Float32,2,1)),Const(alg))
    @test isinf(r[1])
    @test dr[1]≈Float32(sqrt(2))
    r=zeros(Float32,1); dX=zeros(Float32,2,1)
    autodiff(Reverse,IB.nrm2_batch!,Const,Duplicated(r,ones(Float32,1)),Duplicated(X,dX),Const(alg))
    @test all(isapprox.(dX,Float32(inv(sqrt(2)))))
end

@testitem "Fast coverage: narrow active matrix derivatives" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB=InnerBLAS
    alg=IB.Widened{Float64}(IB.Fast())
    for T in (Float32,ComplexF32)
        S=promote_type(Float64,T)
        A=T[1 2;3 4]; B=T[2 1;1 3]; C=zeros(T,2,2)
        for (f,args) in Any[(IB.syrk!,('U','N',1,A,0,C)),(IB.herk!,('L','N',1,A,0,C)),
                         (IB.syr2k!,('U','N',1,A,B,0,C)),(IB.her2k!,('L','N',1,A,B,0,C)),
                         (IB.gemmt!,('L','N','T',1,A,B,0,C))]
            narrow=map(a->a isa AbstractArray ? Duplicated(copy(a),zeros(T,size(a))) : Const(a),args)
            wide=map(a->a isa AbstractArray ? Duplicated(S.(a),zeros(S,size(a))) : Const(a),args)
            fill!(last(narrow).dval,1); fill!(last(wide).dval,1)
            autodiff(Reverse,f,Const,narrow...,Const(alg))
            autodiff(Reverse,f,Const,wide...,Const(IB.Reference()))
            for (a,b) in zip(narrow,wide)
                a isa Duplicated && @test a.dval≈T.(b.dval)
            end
        end
    end
end
