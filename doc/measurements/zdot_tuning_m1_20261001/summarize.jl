# The tables of REPORT.md from the CSV files of this directory: time relative
# to the default Vectorized{8,1}, the best configuration of each row marked
# with `*`. Standard library only.
#
# Usage: julia <dir>/summarize.jl
using Printf

function read_times(file)
    t = Dict{Tuple{Int,String,Int,Int},Float64}()
    for line in Iterators.drop(eachline(joinpath(@__DIR__, file)), 1)
        f = split(line, ',')
        key = (parse(Int, f[2]), f[3], parse(Int, f[4]), parse(Int, f[5]))
        t[key] = parse(Float64, f[6])
    end
    return t
end

function table(t, cfgs, sizes, libs)
    for al in ("aligned", "offset")
        println("\n$al: time relative to Vectorized{8,1}; its time in ns and GB/s")
        @printf("| %8s | %9s | %6s |", "n", "8,1 ns", "GB/s")
        foreach(c -> @printf(" %5s |", "$(c[1]),$(c[2])"), cfgs)
        foreach(l -> @printf(" %8s |", l[1]), libs)
        println()
        println("|", repeat("---|", 3 + length(cfgs) + length(libs)))
        for n in sizes
            d = t[(n, al, 8, 1)]
            best = minimum(t[(n, al, c...)] for c in cfgs)
            @printf("| %8d | %9.1f | %6.1f |", n, d, 32n / d)
            for c in cfgs
                v = t[(n, al, c...)]
                @printf(" %4.2f%s |", v / d, v == best ? "*" : " ")
            end
            foreach(l -> @printf(" %8.2f |", l[2][(n, al, 0, 0)] / d), libs)
            println()
        end
    end
end

ib = read_times("innerblas.csv")
cfgs = [(W, U) for W in (8, 4, 2) for U in (W == 8 ? (1, 2, 4, 6) : (1, 2, 4, 6, 8))]
println("# Apple M1 (native code)")
table(ib, cfgs, (8, 32, 100, 512, 1000, 8192, 20000, 131072, 2^21), [])

using Statistics
rounds = Dict{Tuple{Int,String,Int,Int},Float64}()
for line in Iterators.drop(eachline(joinpath(@__DIR__, "repeat.csv")), 1)
    f = split(line, ',')
    rounds[(parse(Int, f[2]), f[3], parse(Int, f[5]), parse(Int, f[7]))] = parse(Float64, f[6])
end
println("\n# Alternating-order repeat: U=2/U=1 ratios for W=8")
println("| n | alignment | median paired ratio | minimum | maximum |")
println("| --- | --- | --- | --- | --- |")
for n in (8, 32, 100, 512, 1000, 8192, 20000, 131072, 2^21), al in ("aligned", "offset")
    ratios = [rounds[(n, al, 2, r)] / rounds[(n, al, 1, r)] for r in 1:6]
    @printf("| %d | %s | %.3f | %.3f | %.3f |\n", n, al, median(ratios), minimum(ratios), maximum(ratios))
end
