# Bounded Level 1 comparison, including short remainders and cache-sized inputs.
# Use the full level1 suite for exhaustive sizes through 2^24 elements.
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level1_cases.jl"))

function cases(; quick::Bool=false, eltypes=[Float64])
    sizes = quick ? [0, 1, 7, 64] :
        [0, 1, 3, 7, 8, 15, 16, 31, 32, 63, 64, 127, 128, 257, 1024, 8192, 65536]
    return level1_cases(eltypes, sizes, [(1, 0), (2, 0), (1, 1)])
end
