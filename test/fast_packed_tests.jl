@testitem "Fast prepacking: stable algorithms, reuse and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    policy = IB.Fast(qr_crossover=0, trmm_pack_order=0)
    for T in (Float32, Float64, ComplexF32, ComplexF64), k in (0,1,7,17,49,65), tb in ('n','t','c')
        m, n = 5, 3
        B = tb == 'n' ? randn(rng,T,k,n) : randn(rng,T,n,k)
        bytes = IB.packed_b_size(T,k,n,policy)
        @test bytes == IB.packed_b_size(T,k,n)
        buffer = zeros(UInt8,bytes)
        P = IB.pack_b(tb,B,buffer,policy)
        @test P.alg === IB.default_packed(:pack_b,T)
        saved = copy(buffer)
        ws = zeros(UInt8,IB.gemm_workspace_size(P,m))
        full = zeros(UInt8,IB.gemm_workspace_size(T,m,n,k,P.alg))
        for ta in ('N','T','C'), beta in (0.0,0.5)
            A = ta == 'N' ? randn(rng,T,m,k) : randn(rng,T,k,m)
            C = iszero(beta) ? fill(T(NaN),m,n) : randn(rng,T,m,n)
            @test isequal(IB.gemm!(ta,0.75,A,P,beta,copy(C),ws),
                          IB.gemm!(ta,tb,0.75,A,B,beta,copy(C),full,P.alg))
        end
        @test buffer == saved
        short = fill(0xff,bytes-1)
        @test_throws ArgumentError IB.pack_b(tb,B,short,policy)
        @test all(==(0xff),short)
    end
    for T in (Float32,Float64,ComplexF32,ComplexF64), side in ('l','r'),
        k in (0,1,7,17,49,65), uplo in ('U','L'), trans in ('N','T','C'), diag in ('N','U')
        A = randn(rng,T,k,k) / max(k,1) + T(2)*I
        for j in 1:k, i in 1:k
            ((uplo == 'U' ? i > j : i < j) || (diag == 'U' && i == j)) && (A[i,j] = T(NaN))
        end
        bytes = IB.packed_triangle_size(T,side,k,policy)
        @test bytes == IB.packed_triangle_size(T,side,k)
        buffer = zeros(UInt8,bytes)
        P = IB.pack_triangle(Val(side),uplo,trans,diag,A,buffer,policy)
        @test P.alg === IB.default_trsm_packed(:pack_triangle,T,side)
        saved = copy(buffer)
        ws = zeros(UInt8,IB.trsm_workspace_size(P,3))
        B = side == 'l' ? randn(rng,T,k,3) : randn(rng,T,3,k)
        @test isequal(IB.trsm!(0.75,P,copy(B),ws),
                      IB.trsm!(side,uplo,trans,diag,0.75,A,copy(B),IB.Reference()))
        @test buffer == saved
        short = fill(0xff,bytes-1)
        @test_throws ArgumentError IB.pack_triangle(Val(side),uplo,trans,diag,A,short,policy)
        @test all(==(0xff),short)
    end
    for T in (Float64,ComplexF64)
        @test isempty(allocations(IB.pack_b,Char,Matrix{T},Vector{UInt8},typeof(IB.Fast())))
        for side in (Val('L'),Val('R'))
            @test isempty(allocations(IB.pack_triangle,typeof(side),Char,Char,Char,Matrix{T},Vector{UInt8},typeof(IB.Fast())))
        end
    end
    @test IB.packed_triangle_size(Float64,Val('L'),2,policy) == IB.packed_triangle_size(Float64,'L',2,policy)
    @test_throws ArgumentError IB.pack_triangle('L','U','N','N',ones(2,2),zeros(UInt8,4096),policy)
    @test_throws ArgumentError IB.pack_triangle(Val('X'),'U','N','N',ones(2,2),zeros(UInt8,4096),policy)
    @test_throws ArgumentError IB.packed_b_size(Float16,2,2,policy)
    @test_throws ArgumentError IB.packed_triangle_size(Float16,'L',2,policy)
    @test_throws ArgumentError IB.packed_b_size(Float64,-1,2,policy)
    @test_throws ArgumentError IB.packed_triangle_size(Float64,'X',2,policy)
end
