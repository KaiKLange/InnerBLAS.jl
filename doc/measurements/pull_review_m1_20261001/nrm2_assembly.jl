# Arguments: source snapshot before c08565b, source snapshot at c08565b.
include(joinpath(@__DIR__, "compare.jl"))
using InteractiveUtils
module AfterClassification
    include(joinpath(ARGS[2], "src", "InnerBLAS.jl"))
end
const CLASSIFY = AfterClassification.InnerBLAS
for (label,m) in (("before_classify",OLD),("classify",CLASSIFY),("current",NEW)), T in (Float64,ComplexF64)
    A=typeof(m.default_algorithm(m.nrm2,zeros(T,1)))
    W,U=A.parameters
    open(joinpath(@__DIR__, "nrm2_$(label)_$(T).s"),"w") do io
        code_native(io,m.vnrm2,(Val{W},Val{U},m.UnitStride,Vector{T},Int);debuginfo=:none)
    end
end
println("nrm2 isolation complete")
