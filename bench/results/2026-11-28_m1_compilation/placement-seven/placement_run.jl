using InnerBLAS, StableRNGs, Random
include(joinpath(ARGS[1],"bench","harness.jl"))
module PlacementProbe
using InnerBLAS, StableRNGs, Random
include(joinpath(pwd(),"bench","placement.jl"))
end
check_measurement_settings()
BLAS.set_num_threads(1)
@assert image_threads()==1 && BLAS.get_num_threads()==1
buffers=calibration_buffers(;callers=1)
before=calibrate(;callers=[1],buffers)
PlacementProbe.time_cases(InnerBLAS, StableRNG(1), Random.shuffle, ARGS[2], 0.003, 1)
after=calibrate(;callers=[1],buffers)
open(ARGS[3],"w") do io
    TOML.print(io,Dict("before"=>before,"after"=>after,"drift"=>calibration_drift(before,after),"image_target"=>image_target(),"image_threads"=>image_threads()))
end
