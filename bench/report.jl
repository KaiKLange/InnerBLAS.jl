# Prints Markdown tables from one or more records: the headline value of each
# case's class per kernel, element type, caller count, size and backend, and
# geometric-mean time ratios of InnerBLAS to each other backend per class
# (implementation plan, section 2.5).
#
# Usage: julia --project=bench bench/report.jl <record.toml or directory>...
#
# A headline value is the time per call for a latency-bound case, the GFLOP/s
# and the fraction of the FMA peak for a compute-bound case, and the useful
# GB/s and the fraction of the bandwidth for a bandwidth-bound case. Marks:
# `✗` a failed check or an allocating call, `loose`, `inconclusive` and
# `diagnostic` the flag of the check, and `≠` a case whose two passes differ by
# more than the calibration drift threshold.

include("common.jl")
include("model.jl")

function load_records(paths)
    files = String[]
    for p in paths
        if isdir(p)
            append!(files, filter(f -> endswith(f, ".toml"), readdir(p; join=true)))
        else
            push!(files, p)
        end
    end
    records = [TOML.parsefile(f) for f in sort!(files)]
    return filter(r -> r["suite"] != "calibration", records)
end

function case_label(row)
    k = row["kernel"]
    if k == "gemv!"
        return "$(row["trans"]) $(row["m"])×$(row["n"]) β=$(row["beta"])"
    elseif k == "composed"
        return "$(row["m"])×$(row["n"]) L=$(row["chunk"])"
    end
    layout = row["stride"] == 1 && row["offset"] == 0 ? "" :
             row["offset"] != 0 ? " offset $(row["offset"])" : " stride $(row["stride"])"
    return "n=$(row["n"])$layout"
end

case_key(row) = (row["m"], row["n"], row["stride"], row["offset"], get(row, "trans", ""),
                 row["beta"], get(row, "chunk", 0))

function headline(row)
    t = row["seconds_min"]
    text = if row["class"] == "latency"
        "$(round(1e9 * t; sigdigits=3)) ns"
    elseif row["class"] == "compute"
        "$(round(row["gflops"]; sigdigits=3)) GF/s $(round(Int, 100 * row["roofline_fraction"]))%"
    else
        "$(round(row["useful_gbytes_per_second"]; sigdigits=3)) GB/s " *
        "$(round(Int, 100 * row["roofline_fraction"]))%"
    end
    haskey(row, "per_caller_relative") &&
        (text *= " rel $(round(row["per_caller_relative"]; digits=2))")
    haskey(row, "speedup") && (text *= " ×$(round(row["speedup"]; digits=2))")
    (!row["check_passed"] || row["allocated"]) && (text *= " ✗")
    row["check_flag"] == "ok" || (text *= " " * row["check_flag"])
    return text
end

category(row) = row["class"] == "latency" ? "latency" : row["level"]

unit_roundoff(eltype::AbstractString) = occursin("32", eltype) ? eps(Float32) / 2 : eps(Float64) / 2

function main(args)
    isempty(args) && error("usage: julia --project=bench bench/report.jl <record or directory>...")
    records = load_records(args)
    isempty(records) && error("no measurement records found")

    println("## Records\n")
    println("| suite | backend | callers | pass | position | power mode | drift | disturbed | ",
            "Float64 peak GF/s | memory GB/s | t_min ns | model P(fail) | source |")
    println("|---|---|---|---|---|---|---|---|---|---|---|---|---|")
    for r in records
        cal = r["calibration_before"]
        mem = cal["level_bandwidth"]["1"]["memory"]["sum"]
        λ = r["check_lambda"]
        pfail = min(1.0, sum((prob_failure(row["prob_terms"], unit_roundoff(row["eltype"]), λ)
                              for row in r["rows"]); init=0.0))
        src = r["innerblas_dirty"] ? "dirty" : r["innerblas_commit"][1:8]
        println("| $(r["suite"]) | $(r["backend"]) | $(r["callers"]) | $(r["pass"]) | ",
                "$(r["position"]) | $(get(cal, "power_mode", "unknown")) | ",
                "$(round(100 * r["calibration_drift"]; digits=1))% | $(r["disturbed"]) | ",
                "$(round(cal["fma"]["Float64"]["peak_gflops"]; digits=1)) | ",
                "$(round(mem; digits=1)) | $(round(1e9 * r["t_min"]; digits=1)) | ",
                "$(round(pfail; sigdigits=2)) | $src |")
    end

    # Rows keyed by table (kernel, eltype, callers), then case, then column.
    tables = Dict{Tuple{String,String,Int},Dict{Any,Dict{String,Any}}}()
    columns = Dict{Tuple{String,String,Int},Vector{String}}()
    drift = Dict{Tuple,Float64}()
    for r in records, row in r["rows"]
        tkey = (row["kernel"], row["eltype"], r["callers"])
        column = "$(r["backend"]) p$(r["pass"])"
        cases = get!(tables, tkey, Dict{Any,Dict{String,Any}}())
        get!(cases, case_key(row), Dict{String,Any}())[column] = row
        cols = get!(columns, tkey, String[])
        column in cols || push!(cols, column)
        drift[(tkey, r["backend"])] = r["drift_threshold"]
    end
    for tkey in sort!(collect(keys(tables)))
        kernel, T, callers = tkey
        cols = sort(columns[tkey])
        println("\n## $kernel, $T, $callers caller(s)\n")
        println("| case | ", join(cols, " | "), " |")
        println("|---", "|---"^length(cols), "|")
        cases = tables[tkey]
        for key in sort!(collect(keys(cases)))
            entries = cases[key]
            label = case_label(first(values(entries)))
            cells = map(cols) do col
                haskey(entries, col) || return ""
                row = entries[col]
                backend, pass = split(col, " p")
                other = "$backend p$(pass == "1" ? 2 : 1)"
                text = headline(row)
                if haskey(entries, other)
                    a, b = row["seconds_min"], entries[other]["seconds_min"]
                    abs(a - b) / min(a, b) > drift[(tkey, backend)] && (text *= " ≠")
                end
                text
            end
            println("| $label | ", join(cells, " | "), " |")
        end
        # Geometric mean of time ratios of InnerBLAS to each other backend.
        others = unique(first.(split.(filter(c -> !startswith(c, "innerblas"), cols), " p")))
        for other in others
            ratios = Dict{String,Vector{Float64}}()
            for entries in values(cases)
                haskey(entries, "innerblas p1") && haskey(entries, "$other p1") || continue
                a = entries["innerblas p1"]
                b = entries["$other p1"]
                push!(get!(ratios, category(b), Float64[]), a["seconds_min"] / b["seconds_min"])
            end
            isempty(ratios) && continue
            summary = ["$cat $(round(exp(sum(log, v) / length(v)); sigdigits=3)) ($(length(v)))"
                       for (cat, v) in sort!(collect(ratios))]
            println("\nTime of InnerBLAS / $other, geometric mean by class (cases): ",
                    join(summary, ", "), ". Below 1, InnerBLAS is faster.")
        end
    end
    return nothing
end

main(ARGS)
