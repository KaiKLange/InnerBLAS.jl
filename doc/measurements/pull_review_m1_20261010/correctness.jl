using InnerBLAS, Random
const IB = InnerBLAS
rng = Xoshiro(4909)
function run(T, alg)
    W, R, NR, KU = typeof(alg).parameters
    shapes = ((W-1,NR-1,W-1),(R*W-1,NR+1,W+1),(R*W+1,2NR-1,2W+1))
    flags = T <: Real ? (('N','N'),('N','T'),('T','N'),('T','T')) : (('N','N'),('N','T'),('N','C'),('T','N'),('C','N'),('T','C'),('C','T'),('T','T'),('C','C'))
    count = 0
    for (m,n,k) in shapes, (ta,tb) in flags, beta_zero in (true,false)
        sa = ta == 'N' ? (m,k) : (k,m)
        sb = tb == 'N' ? (k,n) : (n,k)
        Ap = randn(rng,T,sa[1]+2,sa[2]+2)
        Bp = randn(rng,T,sb[1]+2,sb[2]+2)
        A = view(Ap,2:sa[1]+1,sa[2]+1:-1:2)
        B = view(Bp,2:sb[1]+1,sb[2]+1:-1:2)
        Cp = fill(T(19),m+4,n+2)
        C = view(Cp,3:m+2,n+1:-1:2)
        C .= beta_zero ? T(NaN) : one(T)
        alpha = real(T)(0.7)
        beta = beta_zero ? zero(real(T)) : real(T)(-0.3)
        expected = IB.gemm!(ta,tb,alpha,A,B,beta,copy(C),IB.Reference())
        IB.gemm!(ta,tb,alpha,A,B,beta,C,alg)
        @assert isequal(C,expected) (T,alg,m,n,k,ta,tb,beta)
        @assert all(==(T(19)),Cp[1:2,:]) && all(==(T(19)),Cp[m+3:end,:])
        @assert all(==(T(19)),Cp[:,1]) && all(==(T(19)),Cp[:,end])
        count += 1
    end
    println((T,alg)," passed ",count," cases")
    flush(stdout)
end
run(Float64,IB.Unpacked{8,3,5,3}())
run(Float64,IB.Unpacked{8,1,12,2}())
run(ComplexF64,IB.Unpacked{4,1,7,3}())
run(ComplexF64,IB.Unpacked{8,2,5,2}())

run(Float32,IB.Unpacked{16,3,5,2}())
run(ComplexF32,IB.gemm_profile(ComplexF32,:neon).unpacked)
