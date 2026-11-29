# Keep the full grid's operand generation, offsets and shuffled order. Only
# the timing loop and its CSV output are restricted to one element type.
using InnerBLAS, StableRNGs, Random
include(joinpath(ARGS[1], "bench", "harness.jl"))
module PlacementSlice
using InnerBLAS, StableRNGs, Random
const selected_type = ARGS[4]
path = joinpath(pwd(), "bench", "placement.jl")
source = read(path,String)
for (old,new) in (
    ("    results = [(Inf, Inf) for _ in cases]",
     "    filter!(i -> cases[i][1].eltype == selected_type, order)\n    results = [(Inf, Inf) for _ in cases]"),
    ("            println(io, join((t.kernel, t.eltype", "            t.eltype == selected_type || continue\n            println(io, join((t.kernel, t.eltype"))
    count(old,source) == 1 || error("placement case driver changed")
    global source = replace(source,old=>new)
end
include_string(@__MODULE__,source,path)
end
check_measurement_settings()
BLAS.set_num_threads(1)
@assert image_threads()==1 && BLAS.get_num_threads()==1
buffers=calibration_buffers(;callers=1)
calibrate(;callers=[1],buffers)
before=calibrate(;callers=[1],buffers)
PlacementSlice.time_cases(InnerBLAS,StableRNG(1),Random.shuffle,ARGS[2],0.003,1)
after=calibrate(;callers=[1],buffers)
open(ARGS[3],"w") do io
    TOML.print(io,Dict("eltype"=>ARGS[4],"before"=>before,"after"=>after,"drift"=>calibration_drift(before,after),
        "image_target"=>image_target(),"image_threads"=>image_threads()))
end
