# The minutes of each shard of the test items of ReTestItems logs:
#
#     julia dev/shard_loads.jl 8 sweep_contracts.log sweep_products.log ...
#
# reads the lines `DONE (i/n) test item "name" t secs` of the logs and adds
# the durations by `TestSelection.shard(name, n)`, the shard that
# `--shard=k/n` of `test/runtests.jl` gives the item. With a second number,
# `julia dev/shard_loads.jl 8 600 logs...`, it also searches the offsets 0 to
# 599 of the hash for the one with the smallest largest shard, the value for
# `SHARD_OFFSET` in `test/support/test_selection.jl`.
include(joinpath(@__DIR__, "..", "test", "support", "test_selection.jl"))

function item_minutes(paths)
    minutes = Dict{String,Float64}()
    for path in paths, line in eachline(path)
        # Logs from a terminal or a hosted job carry colour sequences around DONE.
        line = replace(line, r"\e\[[0-9;]*m" => "")
        m = match(r"DONE\s+\(\s*\d+/\d+\) test item \"(.*)\" <?([\d.]+) secs", line)
        m === nothing || (minutes[m[1]] = parse(Float64, m[2]) / 60)
    end
    return minutes
end

function shard_loads(minutes, n, offset=TestSelection.SHARD_OFFSET)
    loads = zeros(n)
    for (name, t) in minutes
        loads[TestSelection.shard(name, n, offset)] += t
    end
    return loads
end

function main(args)
    isempty(args) && error("usage: julia dev/shard_loads.jl n [offsets] logs...")
    n = parse(Int, args[1])
    offsets = length(args) > 1 && tryparse(Int, args[2]) !== nothing ? parse(Int, args[2]) : 0
    minutes = item_minutes(args[(offsets > 0 ? 3 : 2):end])
    isempty(minutes) && error("no test items in the logs")
    loads = shard_loads(minutes, n)
    println(length(minutes), " items, ", round(Int, sum(loads)), " minutes; shards with the offset ",
            TestSelection.SHARD_OFFSET, ": ", round.(Int, loads))
    if offsets > 0
        best = argmin(o -> maximum(shard_loads(minutes, n, o)), 0:(offsets - 1))
        println("best offset below ", offsets, ": ", best, ", shards ",
                round.(Int, shard_loads(minutes, n, best)))
    end
    return 0
end

abspath(PROGRAM_FILE) == @__FILE__() && exit(main(ARGS))
