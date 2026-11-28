using LinearAlgebra: BLAS
using Random: Xoshiro
which=only(ARGS)
which=="blis" && Base.require(Base.PkgId(Base.UUID("6f275bd8-fec0-4d39-945b-7e95a765fa1e"), "BLISBLAS"))
BLAS.set_num_threads(1)
println("backend=",which," libraries=",BLAS.get_config()," threads=",BLAS.get_num_threads())
println("transA,transB,m,n,k,beta,bad,first,correct,observed,inputs_unchanged")
function check()
    rng=Xoshiro(8023)
    for (m,n,k) in ((7,7,7),(64,64,64),(96,96,96),(256,4,4),(32,32,256)), ta in ('T','N'), tb in ('N','T'), beta in (0,1)
        A=rand(rng,-8:8,ta=='N' ? (m,k) : (k,m))
        B=rand(rng,-8:8,tb=='N' ? (k,n) : (n,k))
        C=rand(rng,-8:8,m,n)
        # The exact integer inner products and all intermediate sums fit in binary64.
        ref=[beta*C[i,j]+sum((ta=='N' ? A[i,s] : A[s,i])*(tb=='N' ? B[s,j] : B[j,s]) for s in 1:k) for i in 1:m,j in 1:n]
        a,b,c=Float64.(A),Float64.(B),Float64.(C)
        BLAS.gemm!(ta,tb,1.,a,b,Float64(beta),c)
        idx=findfirst(!iszero,c.-ref)
        intact=a==A && b==B
        println(join((ta,tb,m,n,k,beta,count(c.!=ref),isnothing(idx) ? 0 : LinearIndices(c)[idx],isnothing(idx) ? 0 : ref[idx],isnothing(idx) ? 0.0 : c[idx],intact),','))
    end
end
check()
