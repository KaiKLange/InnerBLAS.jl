include(joinpath(@__DIR__,"complex_sweep.jl"))
push!(LOAD_PATH,normpath(joinpath(@__DIR__,"..","..","..")))
module Historical
    include(joinpath(ARGS[1],"src","InnerBLAS.jl"))
end
include(joinpath(@__DIR__,"nrm2_prototypes.jl"))
open(joinpath(@__DIR__,"nrm2_groups.csv"),"w") do io
 println(io,"type,n,profile,round,variant,min_ns,median_ns,allocated,bits_match")
 for T in (Float64,ComplexF64,Float32,ComplexF32), n in (4096,16384), profile in ("normal","small","zeros","mixed")
  x=rand(Xoshiro(19+n),T,n)
  profile=="small" && (x .*=sqrt(floatmin(real(T))))
  profile=="zeros" && (x[1:7:end].=zero(T))
  profile=="mixed" && (x[1:7:end].*=sqrt(floatmin(real(T))))
  expected=IB.nrm2(x)
  variants=(("historical",Historical.InnerBLAS.nrm2),("current",IB.nrm2),("group32",Nrm2Prototypes.group32),("group64",Nrm2Prototypes.group64),("inline32",Nrm2Prototypes.inline32),("inline64",Nrm2Prototypes.inline64))
  for round in 1:4, (label,f) in (isodd(round) ? variants : reverse(variants))
   got=f(x);mn,md,alloc=timing(()->f(x);seconds=0.015)
   println(io,join((T,n,profile,round,label,mn,md,alloc,isequal(got,expected)),','));flush(io)
  end
 end
end
println("nrm2 prototype sweep complete")
