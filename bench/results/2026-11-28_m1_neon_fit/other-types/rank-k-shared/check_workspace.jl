using InnerBLAS
using Test
const IB = InnerBLAS
function check_query()
    a = IB.gemm_profile(ComplexF32, :neon).bysize
    candidate = IB.BySize(a.unpacked,a.packed; a.a_columns,a.a_rows,a.both,
        a.trsm,a.trsm_transposed,a.rank_k,a.rank_k_transposed,a.strides,
        rank_k_small=IB.PackThreshold(0,96,0,0))
    for n in (95,96,127,128,129), k in (1,63), u in ('L','U')
        size_query = IB.syrk_workspace_size(ComplexF32,n,k,candidate)
        @test IB.gemmt_workspace_size(ComplexF32,n,k,candidate) == size_query
        @test (size_query > 0) == (96 <= n < 128)
        A = [ComplexF32(mod(i+3j,5)-2,mod(i+5j,7)-3) for i in 1:k, j in 1:n]
        B = [ComplexF32(mod(2i+j,5)-2,mod(i+3j,7)-3) for i in 1:k, j in 1:n]
        C = fill(ComplexF32(-7,-5),n,n)
        ws = zeros(UInt8,size_query)
        for op in (:herk,:syrk,:gemmt,:her2k,:syr2k)
            fill!(C,ComplexF32(-7,-5))
            if op == :herk
                IB.herk!(u,'C',1,A,0,C,ws,candidate)
                oracle = (i,j)->sum(conj(A[l,i])*A[l,j] for l in 1:k)
            elseif op == :syrk
                IB.syrk!(u,'T',1,A,0,C,ws,candidate)
                oracle = (i,j)->sum(A[l,i]*A[l,j] for l in 1:k)
            elseif op == :gemmt
                IB.gemmt!(u,'C','N',1,A,B,0,C,ws,candidate)
                oracle = (i,j)->sum(conj(A[l,i])*B[l,j] for l in 1:k)
            elseif op == :her2k
                IB.her2k!(u,'C',1,A,B,0,C,ws,candidate)
                oracle = (i,j)->sum(conj(A[l,i])*B[l,j]+conj(B[l,i])*A[l,j] for l in 1:k)
            else
                IB.syr2k!(u,'T',1,A,B,0,C,ws,candidate)
                oracle = (i,j)->sum(A[l,i]*B[l,j]+B[l,i]*A[l,j] for l in 1:k)
            end
            @test all(C[i,j] == ((u=='L' ? i>=j : i<=j) ? oracle(i,j) : ComplexF32(-7,-5))
                      for i in 1:n, j in 1:n)
        end
    end
end
@testset "NEON ComplexF32 triangle workspace and exact public outputs" begin
    check_query()
end
