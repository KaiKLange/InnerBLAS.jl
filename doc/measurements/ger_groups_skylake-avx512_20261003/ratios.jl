# Prints a Markdown table of the times of two runs of small.jl or shapes.jl
# and their ratio, after over before: below 1, the second run is faster.
#
# Usage: julia ratios.jl <before.tsv> <after.tsv>

function load(path)
    rows = Tuple{String,Float64}[]
    for line in eachline(path)
        parts = split(line, '\t')
        length(parts) >= 4 || continue
        push!(rows, (join(parts[1:(end - 1)], " "), parse(Float64, parts[end])))
    end
    return rows
end

before, after = load(ARGS[1]), load(ARGS[2])
length(before) == length(after) || error("the runs have different cases")
println("| case | before ns | after ns | after / before |")
println("|---|---|---|---|")
for ((case, b), (case2, a)) in zip(before, after)
    case == case2 || error("cases differ: $case, $case2")
    println("| $case | $(round(b; sigdigits=4)) | $(round(a; sigdigits=4)) | ",
            "$(round(a / b; digits=2)) |")
end
