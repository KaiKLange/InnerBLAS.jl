include(joinpath(@__DIR__,"complex_sweep.jl"))
push!(LOAD_PATH,normpath(joinpath(@__DIR__,"..","..","..")))
module Historical
 include(joinpath(ARGS[1],"src","InnerBLAS.jl"))
end
dotcall(f,alg,x,y)=()->f(x,y,alg)
open(joinpath(@__DIR__,"dot_history.csv"),"w") do io
 println(io,"type,n,round,source,U,min_ns,median_ns,allocated")
 for T in (ComplexF64,ComplexF32),n in (8,32,128,512,4096)
  x=placed(Xoshiro(71+n),T,n,0);y=placed(Xoshiro(72+n),T,n,0)
  W=IB.default_width(T)
  variants=[(source,u,dotcall(m.dotc,m.Vectorized{W,u}(),x,y)) for (source,m) in (("historical",Historical.InnerBLAS),("current",IB)) for u in (1,2)]
  for round in 1:6,(name,u,f) in (isodd(round) ? variants : reverse(variants))
   mn,md,alloc=timing(f;seconds=0.025)
   println(io,join((T,n,round,name,u,mn,md,alloc),','));flush(io)
  end
 end
end
println("historical dot comparison complete")
include(joinpath(dirname(dirname(pathof(IB))),"dev","asm.jl"))
open(joinpath(@__DIR__,"dot_history_loops.csv"),"w") do io
 println(io,"type,source,U,instructions,fma,stack")
 for T in (ComplexF64,ComplexF32), (source,m) in (("historical",Historical.InnerBLAS),("current",IB)), U in (1,2)
  W=IB.default_width(T);V=typeof(view(zeros(T,2),1:2))
  ls=inspect_code(m.vdot,(Val{W},Val{U},m.UnitStride,m.ConjTrans,V,V,Int);name="dotview_$(source)_$(T)_$(U)",outdir=joinpath(@__DIR__,"assembly"))
  l=argmax(x->x.vector_fma,ls)
  println(io,join((T,source,U,l.instructions,l.vector_fma,l.stack),','))
 end
end
