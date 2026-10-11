include(joinpath(@__DIR__,"complex_sweep.jl"))
push!(LOAD_PATH,normpath(joinpath(@__DIR__,"..","..","..")))
module Historical
 include(joinpath(ARGS[1],"src","InnerBLAS.jl"))
end
function partial_call(x::AbstractVector{T},narrow::Val{N}) where {T,N}
 alg=IB.default_algorithm(IB.nrm2,x);W,U=typeof(alg).parameters
 IB.check_arrays(:nrm2,x);IB.check_algorithm(:nrm2,alg,x)
 n=length(x);n==0 && return zero(real(T))
 T <: Real && n == 1 && return abs(x[1])
 n>=W && return IB.nrm2(x,alg)
 IB.check_vectorized(:nrm2,x);IB.check_vectorized_length(:nrm2,n)
 lay=IB.layout(x)
 GC.@preserve x begin
  a=lay isa IB.NonUnitStride ? IB.Strided(x) : x
  return N ? IB.nrm2_short(Val(W),Val(U),lay,a,n) : IB.nrm2_partial(Val(W),Val(W),Val(U),lay,a,n)
 end
end
full(x)=partial_call(x,Val(false))
narrow(x)=partial_call(x,Val(true))
open(joinpath(@__DIR__,"nrm2_short.csv"),"w") do io
 println(io,"type,n,stride,round,variant,min_ns,median_ns,allocated,bits_match")
 for T in (Float64,ComplexF64,Float32,ComplexF32),n in (1,2,3,7),step in (2,-2)
  p=rand(Xoshiro(33+n),T,2n+1);x=step>0 ? view(p,1:2:2n) : view(p,2n:-2:1)
  expected=IB.nrm2(x)
  fs=(("historical",Historical.InnerBLAS.nrm2),("current",IB.nrm2),("full_partial",full),("narrow",narrow))
  for round in 1:4,(label,f) in (isodd(round) ? fs : reverse(fs))
   got=f(x);mn,md,alloc=timing(()->f(x);seconds=0.015)
   println(io,join((T,n,step,round,label,mn,md,alloc,isequal(got,expected)),','));flush(io)
  end
 end
end
println("short strided nrm2 complete")
