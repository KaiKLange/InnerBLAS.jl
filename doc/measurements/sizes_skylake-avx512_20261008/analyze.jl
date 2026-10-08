# Two summaries of the records of `sweep.jl`. A series is one kernel, type,
# algorithm, case, dimension, range and variant.
#
# Inversions: for each size s of a series, the time of s divided by the least
# time of the sizes from s + 1 to s + 32 in the series: above 1, a problem
# with more work ran faster. Prints each series whose largest ratio exceeds
# the limit (default 1.1), with the sizes above it and their ratios, and then
# the number of such series of each kernel and variant.
#
# Choices (with `choices` as first argument): for each size of a series of
# `BySize`, its time divided by the lesser time of its unpacked and packed
# algorithms. Prints each series whose largest ratio exceeds the limit, with
# the geometric mean of its ratios and the sizes above the limit. With
# `groups` instead, the same ratios over all sizes, dimensions and ranges of
# each kernel, type, algorithm and case: their geometric mean, the largest,
# and the share above the limit.
#
# Usage: julia analyze.jl [choices | groups] [limit] sweep_*.tsv

args = copy(ARGS)
mode = args[1] in ("choices", "groups") ? Symbol(popfirst!(args)) : :inversions
limit = tryparse(Float64, args[1]) === nothing ? 1.1 : parse(Float64, popfirst!(args))
times = Dict{NTuple{8,String},Vector{Tuple{Int,Float64}}}()
for file in args, line in Iterators.drop(eachline(file), 1)
    kernel, T, alg, case, dim, size, other, variant, seconds = split(line, '\t')
    s = parse(Int, size)
    key = (kernel, T, alg, case, dim, other, s <= 160 ? "small" : "large", variant)
    push!(get!(times, key, Tuple{Int,Float64}[]), (s, parse(Float64, seconds)))
end
foreach(sort!, values(times))
fmt(x) = round(x; digits = 2)

if mode == :inversions
    flagged = Dict{Tuple{String,String},Int}()
    total = Dict{Tuple{String,String},Int}()
    for key in sort!(collect(keys(times)))
        sizes, t = first.(times[key]), last.(times[key])
        ratios = [(sizes[i], t[i] / minimum(t[j] for j in eachindex(sizes)
                                            if sizes[i] < sizes[j] <= sizes[i] + 32))
                  for i in eachindex(sizes) if sizes[i] < sizes[end]]
        group = (key[1], key[8])
        total[group] = get(total, group, 0) + 1
        worst = maximum(last, ratios)
        worst > limit || continue
        flagged[group] = get(flagged, group, 0) + 1
        above = join(("$s:$(fmt(r))" for (s, r) in ratios if r > limit), ' ')
        println(join(key, ' '), "\tworst ", fmt(worst), "\t", above)
    end
    println()
    for group in sort!(collect(keys(total)))
        println(join(group, ' '), ": ", get(flagged, group, 0), " of ", total[group],
                " series above ", limit)
    end
else
    groups = Dict{NTuple{4,String},Vector{Float64}}()
    for key in sort!(collect(keys(times)))
        key[8] == "bysize" || continue
        u = Dict(times[(key[1:7]..., "unpacked")])
        p = Dict(times[(key[1:7]..., "packed")])
        ratios = [(s, t / min(u[s], p[s])) for (s, t) in times[key]]
        append!(get!(groups, key[1:4], Float64[]), last.(ratios))
        mode == :groups && continue
        worst = maximum(last, ratios)
        mean = exp(sum(r -> log(last(r)), ratios) / length(ratios))
        worst > limit || continue
        above = join(("$s:$(fmt(r))" for (s, r) in ratios if r > limit), ' ')
        println(join(key[1:7], ' '), "\tmean ", round(mean; digits = 3), " worst ", fmt(worst),
                "\t", above)
    end
    if mode == :groups
        println("kernel\ttype\talgorithm\tcase\tmean\tworst\tabove")
        for (key, r) in sort!(collect(groups))
            mean = exp(sum(log, r) / length(r))
            println(join(key, '\t'), '\t', round(mean; digits = 3), '\t', fmt(maximum(r)), '\t',
                    round(count(>(limit), r) / length(r); digits = 3))
        end
    end
end
