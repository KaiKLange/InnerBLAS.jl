# A bounded baseline; the full level2 suite includes larger and tall matrices.
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level2_cases.jl"))
function cases(; quick::Bool=false, eltypes=[Float64])
    square = quick ? [0, 7] : [0, 7, 32, 127, 512]
    tall = quick ? [(31, 4)] : [(257, 7), (1024, 16)]
    return level2_cases(eltypes, square, tall)
end
