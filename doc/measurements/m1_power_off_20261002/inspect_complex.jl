using InnerBLAS,InteractiveUtils
const IB=InnerBLAS
include(joinpath(dirname(dirname(pathof(IB))),"dev","asm.jl"))
open(joinpath(@__DIR__,"complex_loops.csv"),"w") do io
 println(io,"kernel,type,flag,scalar,W,U,loop,instructions,fma,loads,stores,stack,scalar_fp")
 for T in (ComplexF64,ComplexF32), U in (1,2,4)
  W=IB.default_width(T)
  for (name,flag,S) in (("dotc",IB.ConjTrans,real(T)),("gemv",IB.NoTrans,real(T)),("gemv",IB.Trans,real(T)),("gemv",IB.ConjTrans,T), ("gemv",IB.NoTrans,T))
   sig=name=="dotc" ? (Val{W},Val{U},IB.UnitStride,flag,Vector{T},Vector{T},Int) : (IB.Vectorized{W,U},IB.UnitStride,flag,S,Matrix{T},Vector{T},S,Vector{T},Int,Int,Nothing)
   f=name=="dotc" ? IB.vdot : IB.gemv_kernel!
   file="$(name)_$(T)_$(nameof(flag))_$(S)_$(W)_$(U)"
   ls=inspect_code(f,sig;name=file,outdir=joinpath(@__DIR__,"assembly"))
   for (i,l) in enumerate(ls)
    println(io,join((name,T,nameof(flag),S,W,U,i,l.instructions,l.vector_fma,l.vector_load,l.vector_store,l.stack,l.scalar_fp),','))
   end
  end
 end
end
println("complex assembly captured")
