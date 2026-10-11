include(joinpath(@__DIR__,"complex_sweep.jl"))
open(joinpath(@__DIR__,"complex_short.csv"),"w") do io
 println(io,"type,m,n,flag,beta,round,variant,min_ns,median_ns,allocated")
 for T in (ComplexF64,ComplexF32), m in (1,4,8,16,32,65), flag in ('N','T','C'), beta in (0.0,0.5)
  rng=Xoshiro(99+m);A=rand(rng,T,m,m);x=rand(rng,T,m);y0=rand(rng,T,m);y=copy(y0)
  W=IB.default_width(T)
  fs=(("U1",gemvfun(flag,T(0.7,0.2),A,x,T(beta),IB.Vectorized{W,1}())),("U2",gemvfun(flag,T(0.7,0.2),A,x,T(beta),IB.Vectorized{W,2}())))
  setup=()->(copyto!(y,y0);y)
  for round in 1:6,(name,f) in (isodd(round) ? fs : reverse(fs))
   mn,md,alloc=timing(f;setup,reps=32,seconds=0.015)
   println(io,join((T,m,m,flag,beta,round,name,mn,md,alloc),','));flush(io)
  end
 end
end
println("small gemv sweep complete")
