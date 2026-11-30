# The widened compositions and pullbacks with Fast for one storage type:
# the bits and the workspace of the widened reference, or of the widened
# tiled algorithm for the product pullbacks, a short workspace, and
# allocation. One item per storage type bounds the compilation of an item.
using StableRNGs, LinearAlgebra
const IB = InnerBLAS
function check_widened_compositions(::Type{T}) where {T}
    rng = StableRNG(20261110)
    alg, ref = IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference())
    function compare(f, args...; expected=ref)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., alg), f(b..., expected))
        @test isequal(a[1:end-1], b[1:end-1])
    end
    for n in (0, 1, 3, 9, 25), u in ('U', 'L')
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
            n == 3 && u == 'U' &&
                @test isempty(allocations(f, map(typeof,args)..., Vector{UInt8}, typeof(alg)))
        end
        for f in (IB.sygst!, IB.hegst!), itype in 1:3
            bytes = IB.hegst_workspace_size(T, itype, n, alg)
            compare(f, itype, u, A, F, zeros(UInt8, bytes))
            n == 3 && u == 'U' && itype == 1 &&
                @test isempty(allocations(f, Int, Char, Matrix{T}, Matrix{T}, Vector{UInt8}, typeof(alg)))
        end
        split = IB.Split(alg)
        expected_split = IB.Split(ref)
        bytes = IB.sycong_workspace_size(T, 'T', n, n, split)
        @test bytes == IB.sycong_workspace_size(S, 'T', n, n, expected_split)
        ws = zeros(UInt8, bytes)
        got = IB.sycong!(u, 'T', u, 0.7, A, U, 0, copy(C), ws, split)
        expected = IB.sycong!(u, 'T', u, 0.7, A, U, 0, copy(C), ws, expected_split)
        @test isequal(got, expected)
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
            n == 3 && u == 'U' &&
                @test isempty(allocations(f,map(typeof,args)...,Vector{UInt8},typeof(alg)))
        end
    end
    return nothing
end
