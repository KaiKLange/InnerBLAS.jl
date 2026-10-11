using InnerBLAS, LinearAlgebra, Chairmarks, Random, Statistics, TOML, Dates
const IB=InnerBLAS
BLAS.set_num_threads(1)
function placed(rng,T,n,offset)
    a=rand(rng,T,n+16)
    k=findfirst(i->UInt(pointer(a,i))%64==offset,1:16)
    view(a,k:k+n-1)
end
function timing(f;setup=nothing,seconds=0.025,reps=1)
    g=setup===nothing ? (() -> f()) : (y -> (for _ in 1:reps; Base.donotdelete(f(y)); end))
    b=setup===nothing ? Chairmarks.benchmark(nothing,nothing,g,nothing;seconds) : Chairmarks.benchmark(nothing,setup,g,nothing;seconds,evals=1)
    (minimum(s.time for s in b.samples)*1e9/reps,median(s.time for s in b.samples)*1e9/reps,any(s.allocs>0 for s in b.samples))
end
dotfun(x,y,alg) = () -> IB.dotc(x,y,alg)
gemvfun(flag,a,A,x,b,alg) = z -> IB.gemv!(flag,a,A,x,b,z,alg)
function main()
 open(joinpath(@__DIR__,"complex.csv"),"w") do io
  println(io,"kernel,type,m,n,flag,offset,scalar,round,variant,min_ns,median_ns,allocated")
  open(joinpath(@__DIR__,"complex_checks.csv"),"w") do check
   println(check,"kernel,type,m,n,flag,offset,scalar,variant,approx_match,max_error")
   for T in (ComplexF64,ComplexF32)
    W=IB.default_width(T)
    for n in (8,32,64,128,256,512,1024,4096,16384), offset in (0,sizeof(T))
     rng=Xoshiro(31+n);x=placed(rng,T,n,offset);y=placed(rng,T,n,offset)
     variants=[("U1",dotfun(x,y,IB.Vectorized{W,1}())),("U2",dotfun(x,y,IB.Vectorized{W,2}())),("U4",dotfun(x,y,IB.Vectorized{W,4}())),("OpenBLAS",()->BLAS.dotc(x,y))]
     ref=IB.dotc(x,y,IB.Reference())
     for (label,f) in variants
      err=abs(f()-ref);tol=64eps(real(T))*n*max(abs(ref),one(real(T)))
      println(check,join(("dotc",T,1,n,'C',offset,"complex",label,err<=tol,err),','))
     end
     for round in 1:6, (label,f) in (isodd(round) ? variants : reverse(variants))
      mn,md,alloc=timing(f)
      println(io,join(("dotc",T,1,n,'C',offset,"complex",round,label,mn,md,alloc),','));flush(io)
     end
    end
    println("dot complete ",T);flush(stdout)
    for (m,n) in ((64,64),(128,128),(256,256),(1024,1024),(16384,8)), flag in ('N','T','C'), scalar in ("real","complex")
     rng=Xoshiro(31+m+n);A=rand(rng,T,m,n);x=rand(rng,T,flag=='N' ? n : m);y0=rand(rng,T,flag=='N' ? m : n);y=copy(y0)
     a=scalar=="real" ? real(T)(0.7) : T(0.7,0.2);b=scalar=="real" ? real(T)(0.5) : T(0.5,0.1)
     variants=[("U1",gemvfun(flag,a,A,x,b,IB.Vectorized{W,1}())),("U2",gemvfun(flag,a,A,x,b,IB.Vectorized{W,2}())),("U4",gemvfun(flag,a,A,x,b,IB.Vectorized{W,4}())),("OpenBLAS",z->BLAS.gemv!(flag,T(a),A,x,T(b),z))]
     ref=copy(y0);IB.gemv!(flag,a,A,x,b,ref,IB.Reference())
     for (label,f) in variants
      copyto!(y,y0);f(y);err=maximum(abs,y-ref);tol=64eps(real(T))*length(x)*max(maximum(abs,ref),one(real(T)))
      println(check,join(("gemv",T,m,n,flag,0,scalar,label,err<=tol,err),','));flush(check)
     end
     setup=()->(copyto!(y,y0);y)
     for round in 1:6, (label,f) in (isodd(round) ? variants : reverse(variants))
      mn,md,alloc=timing(f;setup,reps=4)
      println(io,join(("gemv",T,m,n,flag,0,scalar,round,label,mn,md,alloc),','));flush(io)
     end
    end
    println("gemv complete ",T);flush(stdout)
   end
  end
 end
 open(joinpath(@__DIR__,"metadata.toml"),"w") do io
  TOML.print(io,Dict("commit"=>strip(read(`git rev-parse HEAD`,String)),"julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"time_utc"=>string(now(UTC)),"threads"=>Threads.nthreads(),"blas"=>sprint(show,BLAS.get_config()),"blas_threads"=>BLAS.get_num_threads(),"pinning"=>"none","power"=>read(`pmset -g custom`,String)))
 end
end
abspath(PROGRAM_FILE)==@__FILE__() && main()
