include(joinpath(pwd(), "bench", "simplification_study.jl"))
part, name, size_name = ARGS[1:3]
shapes = Dict("small"=>(64,7), "medium"=>(256,16), "large"=>(512,48))
builder = part == "triangle" ? T -> triangle_reuse_trials(T; shapes=(shapes[size_name],)) : row_shape_trials
level2_study_main([part, name, "0.05"]; builders=Dict(part=>builder),
    seeds=Dict(part=>part=="triangle" ? 711 : 712), prefix="simplification-repeat-" * size_name)
