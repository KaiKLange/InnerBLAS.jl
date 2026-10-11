# Prints the tables of REPORT.md from the CSV files of this directory.
#
# Usage: julia summarize.jl > tables.md
using Printf, Statistics
const DIR = @__DIR__

function readcsv(name)
    path = joinpath(DIR, name)
    isfile(path) || return nothing
    lines = readlines(path)
    length(lines) >= 2 || return nothing
    header = split(lines[1], ',')
    return [Dict(zip(header, split(l, ','))) for l in lines[2:end] if !isempty(l)]
end
gmean(xs) = isempty(xs) ? NaN : exp(mean(log.(xs)))
fmt(x) = isnan(x) ? "–" : @sprintf("%.2f", x)

# Bits.
println("## Bitwise checks\n")
println("| kernel | type | algorithm | checks | failures |")
println("|---|---|---|---:|---:|")
for kernel in ("gemm", "syrk", "trsm")
    rows = readcsv("bits_$(kernel).csv")
    rows === nothing && continue
    for r in rows
        println("| ", r["kernel"], " | ", r["T"], " | ", r["alg"], " | ", r["checks"], " | ",
                r["failures"], " |")
    end
end
println()

# Paired timings: the median over the rounds of after / before, per case.
function cases(suite)
    rows = readcsv("$(suite).csv")
    rows === nothing && return nothing
    byround = Dict{Tuple,Dict{String,Float64}}()
    for r in rows
        key = (r["T"], r["alg"], r["case"], parse(Int, r["m"]), parse(Int, r["n"]),
               parse(Int, r["k"]), parse(Int, r["W"]), parse(Int, r["NR"]), r["round"])
        get!(byround, key, Dict{String,Float64}())[r["version"]] = parse(Float64, r["seconds"])
    end
    ratios = Dict{Tuple,Vector{Float64}}()
    times = Dict{Tuple,Vector{NTuple{2,Float64}}}()
    for (key, v) in byround
        push!(get!(ratios, key[1:8], Float64[]), v["after"] / v["before"])
        push!(get!(times, key[1:8], NTuple{2,Float64}[]), (v["before"], v["after"]))
    end
    return [(key..., median(rs), median(first.(times[key])), median(last.(times[key])))
            for (key, rs) in ratios]
end
row_stats(xs) = (gmean(xs), minimum(xs; init=Inf), maximum(xs; init=-Inf), length(xs))

c = cases("narrow")
if c !== nothing
    println("## gemm! with fewer columns than NR (after / before)\n")
    println("Median over 4 rounds of the paired ratio per case; geometric mean, least and",
            " largest over types, algorithms, sizes and flags.\n")
    println("| flags | columns | mean | least | largest | cases |")
    println("|---|---:|---:|---:|---:|---:|")
    for both in (false, true), n in 1:7
        sel = [x[9] for x in c if x[5] == n &&
                                  (both == (x[3][1] != 'N' && x[3][2] != 'N'))]
        g, lo, hi, cnt = row_stats(sel)
        println("| ", both ? "both transposed" : "others", " | ", n, " | ", fmt(g), " | ",
                fmt(lo), " | ", fmt(hi), " | ", cnt, " |")
    end
    println()
    println("By type and algorithm, flags other than both transposed: the column counts",
            " that take the new tiles (2 to NR - 1) and those that run the same code as",
            " before (NR and more), as a measure of the noise.\n")
    println("| type | algorithm | NR | new tiles: mean | least | largest | same code: mean |",
            " least | largest |")
    println("|---|---|---:|---:|---:|---:|---:|---:|---:|")
    for T in ("Float64", "Float32", "ComplexF64", "ComplexF32"), alg in ("default", "neon")
        sel = [x for x in c if x[1] == T && x[2] == alg && !(x[3][1] != 'N' && x[3][2] != 'N')]
        isempty(sel) && continue
        NR = sel[1][8]
        g, lo, hi, _ = row_stats([x[9] for x in sel if 2 <= x[5] < NR])
        g2, lo2, hi2, _ = row_stats([x[9] for x in sel if x[5] >= NR])
        println("| ", T, " | ", alg, " | ", NR, " | ", fmt(g), " | ", fmt(lo), " | ", fmt(hi),
                " | ", fmt(g2), " | ", fmt(lo2), " | ", fmt(hi2), " |")
    end
    println()
    println("Median time per call before and after, Float64, default, `A*B`, m = k = 96:\n")
    println("| columns | before | after |")
    println("|---:|---:|---:|")
    for n in 1:7
        sel = [x for x in c if x[1] == "Float64" && x[2] == "default" && x[3] == "NN" &&
                               x[4] == 96 && x[5] == n]
        isempty(sel) && continue
        x = sel[1]
        println("| ", n, " | ", @sprintf("%.0f ns", 1e9 * x[10]), " | ",
                @sprintf("%.0f ns", 1e9 * x[11]), " |")
    end
    println()
end

c = cases("syrk")
if c !== nothing
    println("## syrk! and herk! triangles below max(W, NR) (after / before)\n")
    println("| type | algorithm | op(A) | mean | least | largest | cases | larger orders: mean |")
    println("|---|---|---|---:|---:|---:|---:|---:|")
    for T in ("Float64", "Float32", "ComplexF64", "ComplexF32"), alg in ("default", "neon"),
        transposed in (false, true)

        pick(small) = [x[9] for x in c if x[1] == T && x[2] == alg &&
                                          (x[3][2] != 'N') == transposed &&
                                          (x[5] < max(x[7], x[8])) == small]
        g, lo, hi, cnt = row_stats(pick(true))
        g2, _, _, _ = row_stats(pick(false))
        println("| ", T, " | ", alg, " | ", transposed ? "transposed" : "A", " | ", fmt(g), " | ",
                fmt(lo), " | ", fmt(hi), " | ", cnt, " | ", fmt(g2), " |")
    end
    println()
end

# The groups of columns of the left trsm! before fbe67a8: NR, then NR ÷ 2,
# NR ÷ 4, ..., 1, each while it fits.
function old_groups(n, NR)
    groups, w = 0, NR
    while n > 0 && w >= 1
        while n >= w
            n -= w
            groups += 1
        end
        w ÷= 2
    end
    return groups
end
c = cases("trsm")
if c !== nothing
    println("## Left trsm! by column count (after / before)\n")
    println("Changed: the columns after the groups of NR took more than one group before.\n")
    println("| type | algorithm | changed: mean | least | largest | cases | unchanged: mean |",
            " least | largest |")
    println("|---|---|---:|---:|---:|---:|---:|---:|---:|")
    for T in ("Float64", "Float32", "ComplexF64", "ComplexF32"), alg in ("default", "neon")
        changed(x) = old_groups(x[5] % x[8], x[8]) > 1
        sel = [x for x in c if x[1] == T && x[2] == alg]
        g, lo, hi, cnt = row_stats([x[9] for x in sel if changed(x)])
        g2, lo2, hi2, _ = row_stats([x[9] for x in sel if !changed(x)])
        println("| ", T, " | ", alg, " | ", fmt(g), " | ", fmt(lo), " | ", fmt(hi), " | ", cnt,
                " | ", fmt(g2), " | ", fmt(lo2), " | ", fmt(hi2), " |")
    end
    println()
end

# Focus: three versions of the same small triangles in one process. The
# paired ratios of `num` to `den` per round, by (type, flag, n, k), over both
# triangles; and the median time of `den`.
function focus_ratios(name, num, den)
    rows = readcsv(name)
    rows === nothing && return nothing
    byround = Dict{Tuple,Dict{String,Float64}}()
    for r in rows
        key = (r["T"], r["case"], parse(Int, r["n"]), parse(Int, r["k"]), r["round"])
        get!(byround, key, Dict{String,Float64}())[r["version"]] = parse(Float64, r["seconds"])
    end
    ratios = Dict{Tuple,Vector{Float64}}()
    times = Dict{Tuple,Vector{Float64}}()
    for (key, v) in byround
        c = (key[1], string(key[2][2]), key[3], key[4])
        push!(get!(ratios, c, Float64[]), v[num] / v[den])
        push!(get!(times, c, Float64[]), v[den])
    end
    return Dict(c => (median(ratios[c]), median(times[c])) for c in keys(ratios))
end
a = focus_ratios("focus.csv", "after_jit", "before_jit")
if a !== nothing
    b = focus_ratios("focus.csv", "after_image", "before_jit")
    c = focus_ratios("focus.csv", "after_image", "after_jit")
    println("## Small triangles, three versions (focus.jl)\n")
    println("Median of the paired ratios over 6 rounds and both triangles, in one process.\n")
    println("| type | flag | k | n | after JIT / before JIT | after image / before JIT |",
            " after image / after JIT | before JIT |")
    println("|---|---|---:|---:|---:|---:|---:|---:|")
    for key in sort!(collect(keys(a)))
        println("| ", key[1], " | ", key[2], " | ", key[4], " | ", key[3], " | ", fmt(a[key][1]),
                " | ", fmt(b[key][1]), " | ", fmt(c[key][1]), " | ",
                @sprintf("%.0f ns", 1e9 * a[key][2]), " |")
    end
    println()
    d = focus_ratios("focus_before_image.csv", "before_image", "before_jit")
    if d !== nothing
        e = focus_ratios("focus_before_image.csv", "after_jit", "before_jit")
        println("With the image of eff4a3d in place of that of fbe67a8 (focus_before_image.csv),",
                " in another process; the last column divides the after image / before JIT of",
                " focus.csv by the before image / before JIT of this one.\n")
        println("| type | flag | k | n | after JIT / before JIT | before image / before JIT |",
                " after image / before image | before JIT |")
        println("|---|---|---:|---:|---:|---:|---:|---:|")
        for key in sort!(collect(keys(d)))
            println("| ", key[1], " | ", key[2], " | ", key[4], " | ", key[3], " | ",
                    fmt(e[key][1]), " | ", fmt(d[key][1]), " | ",
                    haskey(b, key) ? fmt(b[key][1] / d[key][1]) : "–", " | ",
                    @sprintf("%.0f ns", 1e9 * d[key][2]), " |")
        end
        println()
    end
end

# Thresholds: the shapes where the thresholds of eff4a3d and fbe67a8 disagree.
rows = readcsv("thresholds.csv")
if rows !== nothing
    println("## Changed default thresholds on the shapes where the choice differs\n")
    println("Time of the choice of fbe67a8 divided by that of eff4a3d (geometric mean), and",
            " the share of the shapes where the new choice is the faster algorithm.\n")
    println("| kernel | type | form | shapes | M1: new / old | M1: new faster | Xeon: new / old |",
            " Xeon: new faster |")
    println("|---|---|---|---:|---:|---:|---:|---:|")
    groups = Dict{Tuple{String,String,String},Vector{Dict}}()
    for r in rows
        push!(get!(groups, (r["kernel"], r["T"], r["form"]), Dict[]), r)
    end
    for (key, rs) in sort!(collect(groups); by=first)
        m1 = Float64[]
        xe = Float64[]
        m1f = 0
        xef = 0
        for r in rs
            np = r["new_packs"] == "true"
            mu, mp = parse(Float64, r["m1_unpacked"]), parse(Float64, r["m1_packed"])
            xu, xp = parse(Float64, r["xeon_unpacked"]), parse(Float64, r["xeon_packed"])
            push!(m1, np ? mp / mu : mu / mp)
            push!(xe, np ? xp / xu : xu / xp)
            m1f += (np ? mp < mu : mu < mp)
            xef += (np ? xp < xu : xu < xp)
        end
        n = length(rs)
        println("| ", join(key, " | "), " | ", n, " | ", fmt(gmean(m1)), " | ",
                @sprintf("%d%%", round(Int, 100m1f / n)), " | ", fmt(gmean(xe)), " | ",
                @sprintf("%d%%", round(Int, 100xef / n)), " |")
    end
    println()
end

# First calls of the profile algorithms (compile.jl). compile.csv has no
# header: label, kernel, type, profile, flags, seconds, in two rounds per
# label, the rows of a round in order. The first call of a kernel compiles
# every pair of flags, so a round's seconds are summed over the flags.
path = joinpath(DIR, "compile.csv")
if isfile(path)
    seen = Dict{NTuple{5,String},Int}()
    total = Dict{Tuple{String,String,String,String,Int},Float64}()
    for l in readlines(path)
        isempty(l) && continue
        label, kernel, T, profile, flags, secs = split(l, ',')
        key = (label, kernel, T, profile, flags)
        round_ = seen[key] = get(seen, key, 0) + 1
        total[(label, kernel, T, profile, round_)] =
            get(total, (label, kernel, T, profile, round_), 0.0) + parse(Float64, secs)
    end
    first_call(label, kernel, T, profile) =
        [v for ((l, k, t, p, _), v) in total if l == label && k == kernel && t == T && p == profile]
    println("## First call of the profile algorithms (compile.jl)\n")
    println("Seconds of the first call of each kernel with the unpacked algorithm of a",
            " profile (for trsm!, its `trsm`), summed over the flags; both sources",
            " compiled at run time in a fresh process. Least and largest of the rounds.\n")
    println("| kernel | type | profile | eff4a3d | fbe67a8 | ratio of the least |")
    println("|---|---|---|---:|---:|---:|")
    sums = Dict("eff4a3d" => 0.0, "fbe67a8" => 0.0)
    span(xs) = length(xs) == 1 ? @sprintf("%.2f", xs[1]) :
               @sprintf("%.2f to %.2f", minimum(xs), maximum(xs))
    for T in ("Float64", "ComplexF64"), profile in ("neon", "avx512"),
        kernel in ("gemm", "syrk", "trsm")

        t_before = first_call("eff4a3d", kernel, T, profile)
        t_after = first_call("fbe67a8", kernel, T, profile)
        (isempty(t_after) || isempty(t_before)) && continue
        sums["eff4a3d"] += minimum(t_before)
        sums["fbe67a8"] += minimum(t_after)
        println("| ", kernel, " | ", T, " | ", profile, " | ", span(t_before), " | ",
                span(t_after), " | ", fmt(minimum(t_after) / minimum(t_before)), " |")
    end
    println("| all | | | ", @sprintf("%.1f", sums["eff4a3d"]), " | ",
            @sprintf("%.1f", sums["fbe67a8"]), " | ", fmt(sums["fbe67a8"] / sums["eff4a3d"]),
            " |")
    println()
end

# Package images (run3.sh): images.csv, each commit built in a temporary
# depot (precompile seconds as Julia reports them, wall seconds of the
# process, bytes of the image), and load3.csv, `using InnerBLAS` in fresh
# processes, the commits alternating. load.csv is the load time of run.sh,
# fbe67a8 from the user depot.
rows = readcsv("images.csv")
loads = readcsv("load3.csv")
if rows !== nothing
    println("## Package images\n")
    println("| commit | image | precompile | process | load: median | load: samples |")
    println("|---|---:|---:|---:|---:|---|")
    for r in rows
        ls = loads === nothing ? Float64[] :
             [parse(Float64, l["seconds"]) for l in loads if l["label"] == r["label"]]
        println("| ", r["label"], " | ", @sprintf("%.1f MB", parse(Int, r["bytes"]) / 1e6), " | ",
                r["precompile_seconds"], " s | ", r["process_seconds"], " s | ",
                isempty(ls) ? "–" : @sprintf("%.3f s", median(ls)), " | ",
                join((@sprintf("%.3f", x) for x in ls), ", "), " |")
    end
    println()
end
rows = readcsv("load.csv")
if rows !== nothing
    s = [parse(Float64, r["seconds"]) for r in rows]
    println("`using InnerBLAS` at fbe67a8 from the user depot (run.sh), ", length(s),
            " fresh processes: ", join((@sprintf("%.3f", x) for x in s), ", "), " s; median ",
            @sprintf("%.3f", median(s)), " s.\n")
end

# Guard pages (guard.jl): guard.csv for a complete run. In this review the
# first run was stopped during the ComplexF32 trsm! calls: guard_run1.csv
# counts its calls (the last line of its progress file, the call in progress,
# is not counted), and the rerun of those replaces its ComplexF32 trsm! count.
complete = readcsv("guard.csv")
rows = complete === nothing ? readcsv("guard_run1.csv") : complete
if rows !== nothing
    counts = Dict((r["kernel"], r["T"]) => parse(Int, r["calls"]) for r in rows)
    rerun = complete === nothing ? readcsv("guard_ComplexF32_trsm.csv") : nothing
    if rerun !== nothing
        for r in rerun
            counts[(r["kernel"], r["T"])] = parse(Int, r["calls"])
        end
    end
    println("## Guard pages\n")
    println("| kernel | type | calls without a fault |")
    println("|---|---|---:|")
    for ((kernel, T), c) in sort!(collect(counts); by=first)
        println("| ", kernel, " | ", T, " | ", c, " |")
    end
    println("| all | | ", sum(values(counts)), " |")
    println()
end
