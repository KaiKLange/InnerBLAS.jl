# Arguments: source snapshot before c08565b, source snapshot at c08565b.
include(joinpath(@__DIR__, "compare.jl"))
using InteractiveUtils
module AfterClassification
    include(joinpath(ARGS[2], "src", "InnerBLAS.jl"))
end
const CLASSIFY = AfterClassification.InnerBLAS
open(joinpath(@__DIR__, "nrm2_isolate.csv"),"w") do io
    println(io,"type,n,profile,round,version,min_ns,median_ns,allocated")
    for T in (Float64,ComplexF64,Float32,ComplexF32), n in (4096,65536), profile in ("random","small")
        x=operand(Xoshiro(17+n),T,n,1,0)
        profile=="small" && (x .*= sqrt(floatmin(real(T))))
        variants=(("before_classify",OLD.nrm2),("classify",CLASSIFY.nrm2),("current",NEW.nrm2))
        for round in 1:6, (name,f) in (isodd(round) ? variants : reverse(variants))
            mn,md,alloc=timecase(f,Val(:nrm2),x,x;seconds=0.025)
            println(io,join((T,n,profile,round,name,mn*1e9,md*1e9,alloc),','));flush(io)
        end
    end
end
for (label,m) in (("before_classify",OLD),("classify",CLASSIFY),("current",NEW)), T in (Float64,ComplexF64)
    A=typeof(m.default_algorithm(m.nrm2,zeros(T,1)))
    W,U=A.parameters
    open(joinpath(@__DIR__, "nrm2_$(label)_$(T).s"),"w") do io
        code_native(io,m.vnrm2,(Val{W},Val{U},m.UnitStride,Vector{T},Int);debuginfo=:none)
    end
end
println("nrm2 isolation complete")
