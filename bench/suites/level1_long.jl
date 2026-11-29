# The same kernels and scalars as level1_focus, on longer dense and strided
# operands. Split the comparisons by type and caller count on memory-limited hosts.
Base.include(@__MODULE__, joinpath(@__DIR__, "..", "level1_cases.jl"))

function cases(; quick::Bool=false, eltypes=[Float64])
    sizes = quick ? (65537,) : (65537, 131071, 262144, 524289)
    return level1_cases(eltypes, sizes, ((1, 0), (2, 0)))
end
