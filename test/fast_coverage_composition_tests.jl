@testitem "Fast coverage: widened compositions and pullbacks, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261110)
    alg, ref = IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference())
    function compare(f, args...; expected=ref)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., alg), f(b..., expected))
        @test isequal(a[1:end-1], b[1:end-1])
    end
    for T in (Float16, Float32, ComplexF32), n in (0, 1, 3, 9, 25), u in ('U', 'L')
        S = promote_type(Float64, T)
        A, B, U, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n), fill(T(NaN), n, n)
        F = Matrix{T}(I, n, n)
        d = randn(rng, real(T), n)
        for (f, query, dims, args) in Any[
            (IB.gemmw!, IB.gemmw_workspace_size, (n,n,n), ('N','N',0.7,A,d,B,0,C)),
            (IB.syrkw!, IB.syrkw_workspace_size, (n,n), (u,'N',0.7,A,d,0,C)),
            (IB.herkw!, IB.syrkw_workspace_size, (n,n), (u,'N',0.7,A,d,0,C)),
            (IB.gemm3!, IB.gemm3_workspace_size, ('L',n,n,n,n), ('L','N','N',0.7,A,B,U,0,C)),
            (IB.gemm3!, IB.gemm3_workspace_size, ('R',n,n,n,n), ('R','N','N',0.7,A,B,U,0,C)),
            (IB.sycong!, IB.sycong_workspace_size, ('T',n,n), (u,'T',u,0.7,A,U,0,C)),
            (IB.hecong!, IB.sycong_workspace_size, ('C',n,n), (u,'C',u,0.7,A,U,0,C)),
            (IB.sy2cong!, IB.sy2cong_workspace_size, ('T',n,n), (u,'T',u,0.7,A,U,B,0,C)),
            (IB.he2cong!, IB.sy2cong_workspace_size, ('C',n,n), (u,'C',u,0.7,A,U,B,0,C)),
            (IB.pocong!, IB.pocong_workspace_size, (n,n), (u,u,0.7,F,U,0,C))]
            bytes = query(T, dims..., alg)
            @test bytes == query(S, dims..., ref)
            compare(f, args..., zeros(UInt8, bytes))
            if bytes > 0
                untouched = deepcopy(args)
                @test_throws ArgumentError f(args..., zeros(UInt8, bytes-1), alg)
                @test isequal(args, untouched)
            end
            n == 3 && @test isempty(allocations(f, map(typeof,args)..., Vector{UInt8}, typeof(alg)))
        end
        for f in (IB.sygst!, IB.hegst!), itype in 1:3
            bytes = IB.hegst_workspace_size(T, itype, n, alg)
            compare(f, itype, u, A, F, zeros(UInt8, bytes))
            n == 3 && @test isempty(allocations(f, Int, Char, Matrix{T}, Matrix{T}, Vector{UInt8}, typeof(alg)))
        end
        for inner in (alg, ref)
            split = IB.Split(inner)
            ws = zeros(UInt8, IB.sycong_workspace_size(T, 'T', n, n, split))
            got = IB.sycong!(u,'T',u,0.7,A,U,0,copy(C),ws,split)
            expected = IB.sycong!(u,'T',u,0.7,A,U,0,copy(C),ws,IB.Split(ref))
            @test isequal(got, expected)
        end
        for (f,q,dims,args) in Any[
            (IB.gemm_pullback_a!,IB.gemm_pullback_workspace_size,(n,n,n),('N','N',0.7,B,A,0,copy(C))),
            (IB.gemm_pullback_b!,IB.gemm_pullback_workspace_size,(n,n,n),('N','N',0.7,A,B,0,copy(C))),
            (IB.symm_pullback_a!,IB.symm_pullback_workspace_size,('L',n,n),('L',u,0.7,B,A,0,copy(C))),
            (IB.hemm_pullback_b!,IB.symm_pullback_workspace_size,('R',n,n),('R',u,0.7,A,B,0,copy(C))),
            (IB.syrk_pullback!,IB.syrk_pullback_workspace_size,(n,n),(u,'N',0.7,A,B,0,copy(C))),
            (IB.herk_pullback!,IB.syrk_pullback_workspace_size,(n,n),(u,'N',0.7,A,B,0,copy(C))),
            (IB.potrf_pullback!,IB.potrf_pullback_workspace_size,(n,),(u,F,copy(A))),
            (IB.getrf_pullback!,IB.getrf_pullback_workspace_size,(n,n),(F,collect(1:n),copy(A))),
            (IB.trtri_pullback!,IB.trtri_pullback_workspace_size,(n,),(u,'N',F,copy(A))),
            (IB.potri_pullback!,IB.potri_pullback_workspace_size,(n,),(u,F,copy(A)))]
            # The product pullbacks take the widened tiled algorithm for arrays
            # of one storage type, the factorizations the widened reference.
            product = q in (IB.gemm_pullback_workspace_size, IB.symm_pullback_workspace_size,
                            IB.syrk_pullback_workspace_size)
            inner = product ? IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, S)) : ref
            bytes=q(T,dims...,alg)
            @test bytes==q(S,dims...,inner)>=q(S,dims...,ref)
            compare(f,args...,zeros(UInt8,bytes); expected=inner)
            n==3 && @test isempty(allocations(f,map(typeof,args)...,Vector{UInt8},typeof(alg)))
        end
    end
end

@testitem "Fast coverage: factorization wrappers, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng=StableRNG(20261111)
    for T in (Float16, Float64, ComplexF64), n in (0,1,3,9,25)
        G=randn(rng,T,n,n); A=G*G'+T(n+1)*I
        alg=IB.Blocked(4,IB.Fast(),IB.Sided(IB.Fast(),IB.Fast()),IB.Fast())
        for (f,q,args) in Any[(IB.potrf!,IB.potrf_workspace_size,('L',A)),
                            (IB.getrf!,IB.getrf_workspace_size,(G,zeros(Int,n))),
                            (IB.trtri!,IB.trtri_workspace_size,('L','N',A)),
                            (IB.potri!,IB.potri_workspace_size,('U',A))]
            resolved=IB.resolve_factorization(f,alg,T)
            dims=f===IB.getrf! ? (n,n) : (n,)
            bytes=q(T,dims...,alg)
            @test bytes==q(T,dims...,resolved)
            for ws in ((),(zeros(UInt8,bytes),))
                @test isequal(f(deepcopy(args)...,ws...,alg),f(deepcopy(args)...,ws...,resolved))
            end
            @test IB.rounding_depth(f,alg,T,dims...)==IB.rounding_depth(f,resolved,T,dims...)
            n==9 && @test isempty(allocations(f,map(typeof,args)...,Vector{UInt8},typeof(alg)))
        end
        unblocked=IB.Unblocked(IB.Fast(),IB.Fast(),IB.Fast())
        for qr in (unblocked,IB.Blocked(4,IB.Fast(),IB.Fast(),unblocked;crossover=2),
                   IB.Blocked(4,IB.Fast(),IB.Fast(),IB.Fast()))
            concrete=IB.resolve_factorization(IB.geqrf!,qr,T)
            ws=zeros(UInt8,IB.geqrf_workspace_size(T,n,n,qr))
            @test isequal(IB.geqrf!(copy(G),zeros(T,n),ws,qr),IB.geqrf!(copy(G),zeros(T,n),ws,concrete))
            @test IB.geqrf_pullback_workspace_size(T,n,n,qr)==IB.geqrf_pullback_workspace_size(T,n,n,concrete)
            n==9 && @test isempty(allocations(IB.geqrf!,Matrix{T},Vector{T},Vector{UInt8},typeof(qr)))
        end
        bg=IB.Blocked(4,IB.Fast(),IB.Fast())
        for f in (IB.sygst!,IB.hegst!), itype in 1:3
            concrete=IB.resolve_factorization(f,bg,T)
            ws=zeros(UInt8,IB.hegst_workspace_size(T,itype,n,bg))
            @test isequal(f(itype,'L',copy(A),A,ws,bg),f(itype,'L',copy(A),A,ws,concrete))
        end
    end
    # Widening stays unsupported inside a native factorization.
    bad=IB.Blocked(4,IB.Widened{Float64}(IB.Fast()),IB.Fast())
    @test_throws ArgumentError IB.potrf!('L',ones(Float32,2,2),bad)
    @test_throws ArgumentError IB.rotg(1f0,2f0,IB.Widened{Float64}(IB.Fast()))
end

@testitem "Fast coverage: nested sides, queries and generic fallbacks, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB=InnerBLAS
    alg=IB.Widened{Float64}(IB.Fast()); ref=IB.Widened{Float64}(IB.Reference())
    for T in (Float16,Float64,ComplexF64)
        native=IB.Sided(IB.Fast(),IB.Sided(IB.Reference(),IB.Fast()))
        F=Matrix{T}(I,3,3); B=ones(T,3,2)
        for (f,q,args) in Any[(IB.potrs!,IB.potrs_workspace_size,('L',F,copy(B))),
                           (IB.getrs!,IB.getrs_workspace_size,('N',F,collect(1:3),copy(B)))]
            ws=zeros(UInt8,q(T,3,2,native))
            @test f(args...,ws,native)==B
            @test q(T,native)>=q(T,3,2,native)
            @test q(T,IB.Fast())>=q(T,3,2,IB.Fast())
        end
        for (q,dims) in ((IB.potrf_workspace_size,(3,)),(IB.getrf_workspace_size,(3,4)),
                         (IB.trtri_workspace_size,(3,)),(IB.potri_workspace_size,(3,)))
            @test q(T,IB.Fast())>=q(T,dims...,IB.Fast())
        end
        sides=IB.Sided(alg,ref)
        ws=zeros(UInt8,IB.trsm_workspace_size(T,'L',3,2,sides))
        @test IB.trsm!('L','U','N','N',1,F,copy(B),ws,sides)==B
    end
    for T in (Float32,ComplexF32), f in (IB.asum,IB.nrm2,IB.axpy!,IB.scal!,IB.axpby!,IB.rot!,IB.ger!,IB.geru!,IB.gerc!)
        dims=f in (IB.ger!,IB.geru!,IB.gerc!) ? (3,4) : (4,)
        scalars=f in (IB.asum,IB.nrm2) ? () : f in (IB.axpby!,IB.rot!) ? (0.7,0.2) : (0.7,)
        S=promote_type(Float64,T)
        @test IB.rounding_depth(f,alg,T,dims...)==IB.rounding_depth(f,ref,S,dims...)
        @test IB.underflow_weight(f,alg,T,scalars...,dims...)==IB.underflow_weight(f,ref,S,scalars...,dims...)
    end
    strided(A)=view(repeat(A;inner=(2,2)),1:2:2size(A,1),1:2:2size(A,2))
    for T in (BigFloat,Int,Float16)
        A=ones(T,3,4); B=ones(Float32,3,4); C=ones(Float32,3,3)
        ws=zeros(UInt8,IB.gemmt_workspace_size(promote_type(T,Float32),3,4,alg))
        @test IB.gemmt!('U','N','T',1,strided(A),strided(B),0,copy(C),ws,alg)==
              IB.gemmt!('U','N','T',1,A,B,0,copy(C),ref)
    end
    V,M,P,W=Vector{Float32},Matrix{Float32},typeof(alg),Vector{UInt8}
    for f in (IB.copy!,IB.swap!)
        @test isempty(allocations(f,V,V,P))
    end
    @test isempty(allocations(IB.scal!,Float64,V,P))
    @test isempty(allocations(IB.fill!,V,Float64,P))
    @test isempty(allocations(IB.axpy_dot!,Float64,V,V,V,P))
    for f in (IB.ger!,IB.geru!,IB.gerc!)
        @test isempty(allocations(f,Float64,V,V,M,P))
    end
    for f in (IB.syr!,IB.her!)
        @test isempty(allocations(f,Char,Float64,V,M,P))
    end
    for f in (IB.syr2!,IB.her2!)
        @test isempty(allocations(f,Char,Float64,V,V,M,P))
    end
    for f in (IB.ger_batch!,IB.gerc_batch!)
        @test isempty(allocations(f,Float64,M,M,Array{Float32,3},P))
    end
    @test isempty(allocations(IB.nrm2_batch!,V,M,P))
end

@testitem "Fast coverage: widened triangular pullbacks, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    alg = IB.Widened{Float64}(IB.Fast())
    ref = IB.Widened{Float64}(IB.Reference())
    for T in (Float32, ComplexF32), side in ('L', 'R')
        S = promote_type(Float64, T)
        # Arrays of one storage type take the widened tiled algorithm, whose
        # query bounds that of the reference.
        tiled = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, S))
        F = Matrix{T}(I, 3, 3)
        B = ones(T, 3, 3)
        for (f, query) in ((IB.trmm_pullback!, IB.trmm_pullback_workspace_size),
                           (IB.trsm_pullback!, IB.trsm_pullback_workspace_size))
            bytes = query(T, side, 3, 3, alg)
            @test bytes == query(S, side, 3, 3, tiled) >= query(S, side, 3, 3, ref)
            G, H = zeros(T, 3, 3), zeros(T, 3, 3)
            f(side, 'U', 'N', 'N', 0.7, F, B, copy(B), 0, G, zeros(UInt8, bytes), alg)
            f(side, 'U', 'N', 'N', 0.7, F, B, copy(B), 0, H, zeros(UInt8, bytes), tiled)
            @test bits_equal(G, H)
            @test isempty(allocations(f, Char, Char, Char, Char, Float64,
                                      Matrix{T}, Matrix{T}, Matrix{T}, Int,
                                      Matrix{T}, Vector{UInt8}, typeof(alg)))
        end
    end
end
