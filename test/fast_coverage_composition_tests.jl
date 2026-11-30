@testitem "Widened Fast triple product retains the unit term in Float16 storage" tags = [:other] begin
    const IB = InnerBLAS
    alg = IB.Widened{Float64}(IB.Fast())
    # The first product sums 2^26 + 1 - 2^26 before the final Float16 store.
    V = reshape(Float16[4096, 1, -4096], 1, 3)
    A = reshape(Float16[16384, 1, 16384], 3, 1)
    U, C = ones(Float16, 1, 1), fill(Float16(NaN), 1, 1)
    ws = zeros(UInt8, IB.gemm3_workspace_size(Float16, 'L', 1, 3, 1, 1, alg))
    IB.gemm3!('L', 'N', 'N', 1, V, A, U, 0, C, ws, alg)
    @test only(C) == 1
end

@testitem "Fast coverage: widened compositions and pullbacks, and allocation, Float16" tags = [:other, :allocation, :sweep] setup = [TestUtils] begin
    include("support/check_widened_compositions.jl")
    check_widened_compositions(Float16)
end

@testitem "Fast coverage: widened compositions and pullbacks, and allocation, Float32" tags = [:other, :allocation] setup = [TestUtils] begin
    include("support/check_widened_compositions.jl")
    check_widened_compositions(Float32)
end

@testitem "Fast coverage: widened compositions and pullbacks, and allocation, ComplexF32" tags = [:other, :allocation] setup = [TestUtils] begin
    include("support/check_widened_compositions.jl")
    check_widened_compositions(ComplexF32)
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
            # The side is a value of one compiled method.
            side == 'L' &&
                @test isempty(allocations(f, Char, Char, Char, Char, Float64,
                                          Matrix{T}, Matrix{T}, Matrix{T}, Int,
                                          Matrix{T}, Vector{UInt8}, typeof(alg)))
        end
    end
end
