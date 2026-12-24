# Prints Markdown tables from one or more records: the headline value of each
# case's class per comparison, kernel, element type, caller count, size and
# backend, and geometric-mean time ratios of InnerBLAS to each other backend
# per holding level, with latency cases separate (bench/README.md, section 2.5).
#
# Usage: julia --project=bench bench/report.jl <record.toml or directory>...
#
# Records are grouped by comparison: the records of one bench/compare.jl
# invocation share its `compare_id`, and a record of a single bench/run.jl
# invocation forms its own group. Tables and ratios never combine records of
# different groups. A group whose records differ in source tree, machine,
# suite or input seed, or that holds two records of the same backend, pass and
# caller count, is rejected.
#
# A headline value is the time per call for a latency-bound case, the GFLOP/s
# and the fraction of the FMA peak for a compute-bound case, and the useful
# GB/s and the fraction of the bandwidth for a bandwidth-bound case, followed
# by the modeled traffic in GB/s where the suite has a traffic model. A case
# with several callers adds the throughput per caller relative to one caller
# (`rel`), and the composed workload its speedup over one caller (`×`). The
# table of runs states the time of a call with empty operands beside the
# latency threshold, so that call overhead is not mistaken for speed. Marks:
# `✗` a failed check or an allocating call, `loose`, `inconclusive` and
# `diagnostic` the flag of the check, `≠` a case whose two passes differ by
# more than the calibration drift threshold, and `≈` a bandwidth-bound case
# whose working set lies near the capacity of a physically indexed cache, where page placement
# decides the time (`placement_sensitive`, bench/model.jl); such cases are
# left out of the time ratios. A case whose measurement raised an error shows
# the error text instead of a value.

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
    # A TOML file without a suite, such as a manifest, is not a record.
    # Calibration and budget records hold no measured cases.
    return filter(r -> haskey(r, "suite") && !(r["suite"] in ("calibration", "calibration-stability", "budget", "defaults")),
                  records)
end

"""
    comparison_key(record) -> String

The group of a record: its `compare_id`, or its `run_id` if it was not part of
a comparison.
"""
comparison_key(r) = isempty(r["compare_id"]) ? r["run_id"] : r["compare_id"]

# The fields that every record of one comparison must share.
const SHARED_FIELDS = ("suite", "cpu", "arch", "os", "innerblas_commit",
                       "innerblas_diff_hash", "input_seed", "julia", "julia_commit",
                       "manifest_hash", "image_threads", "bigfloat_precision", "quick",
                       "eltypes", "check_lambda", "input_scheme", "image_target",
                       "case_shard", "suite_case_count")

"""
    group_records(records) -> Vector{Pair{String,Vector}}

The records grouped by comparison, in the order of their keys. Raise an error
for a group whose records differ in a field of `SHARED_FIELDS`, or that holds
two records with the same backend, pass and caller count.
"""
function group_records(records)
    groups = Dict{String,Vector{Any}}()
    for r in records
        push!(get!(groups, comparison_key(r), Any[]), r)
    end
    for (key, rs) in groups
        for field in SHARED_FIELDS
            values = unique(get(r, field, nothing) for r in rs)
            length(values) == 1 ||
                error(
                    "comparison $key: the records differ in $field: $(join(values, ", "))")
        end
        settings = unique(Dict(k => v for (k, v) in get(r, "settings", Dict())
                               if k ∉ ("threads", "interactive_threads")) for r in rs)
        length(settings) == 1 || error("comparison $key: compiler settings differ")
        seen = Set{Tuple{String,Int,Int}}()
        for r in rs
            id = (r["backend"], r["pass"], r["callers"])
            id in seen && error("comparison $key: two records of backend $(id[1]), pass " *
                                "$(id[2]) and $(id[3]) caller(s)")
            push!(seen, id)
        end
    end
    return sort!(collect(groups); by=first)
end

# The vector layout of a row: strided or generic vectors and an offset.
function layout_text(row)
    text = get(row, "layout", "") == "generic" ? " generic" : ""
    get(row, "stride", 1) == 1 || (text *= " stride $(row["stride"])")
    get(row, "offset", 0) == 0 || (text *= " offset $(row["offset"])")
    return text
end

# The call form of a row: without workspace, or the default GEQRF.
function call_text(row)
    text = get(row, "workspace", "") == "none" ? " no workspace" : ""
    get(row, "form", "") == "default" && (text *= " default")
    return text
end

case_label(row) = base_label(row) * call_text(row)

function base_label(row)
    k = row["kernel"]
    k in ("gemv!", "gemm!", "syrk!", "herk!", "ger!", "gerc!", "symv!", "hemv!", "symm!",
          "hemm!", "trmm!", "trsm!", "composed") &&
        return kernel_label(row) * layout_text(row)
    # The remaining kernels: their flags, such as the triangle of potrf! or
    # the operations of gemmt!, the dimensions, with the inner one where a
    # kernel has it, the layout, and the scalars of a matrix kernel, whose m
    # is nonzero.
    alpha = get(row, "alpha", "")
    flags = join(get(row, f, "") for f in ("uplo", "trans", "transA", "transB", "diag"))
    haskey(row, "itype") && (flags = "itype $(row["itype"]) " * flags)
    haskey(row, "order") && (flags = "order $(row["order"]) " * flags)
    scalars = k in ("axpy!", "axpby!", "scal!", "fill!") ? " α=$alpha" : ""
    k == "axpby!" && (scalars *= " β=$(row["beta"])")
    k == "rot!" && (scalars = " c=$alpha s=$(row["beta"])")
    dims = row["m"] == 0 ? "n=$(row["n"])" : "$(row["m"])×$(row["n"])"
    haskey(row, "k") && (dims *= "×$(row["k"])")
    haskey(row, "q") && (dims *= "×$(row["q"])")
    row["m"] == 0 || (scalars = " α=$alpha β=$(row["beta"])")
    return (isempty(flags) ? "" : flags * " ") * dims * layout_text(row) * scalars
end

# The labels of the kernels with their own field order.
function kernel_label(row)
    k = row["kernel"]
    alpha = get(row, "alpha", "")
    if k == "gemv!"
        return "$(row["trans"]) $(row["m"])×$(row["n"]) α=$alpha β=$(row["beta"])"
    elseif k == "gemm!"
        return "$(row["transA"])$(row["transB"]) $(row["m"])×$(row["n"])×$(row["k"]) " *
               "α=$alpha β=$(row["beta"])"
    elseif k in ("syrk!", "herk!")
        return "$(row["uplo"])$(row["trans"]) $(row["n"])×$(row["k"]) " *
               "α=$alpha β=$(row["beta"])"
    elseif k in ("ger!", "gerc!")
        return "$(row["m"])×$(row["n"]) α=$alpha"
    elseif k in ("symv!", "hemv!")
        return "$(row["uplo"]) $(row["m"])×$(row["n"]) α=$alpha β=$(row["beta"])"
    elseif k in ("symm!", "hemm!")
        return "$(row["side"])$(row["uplo"]) $(row["m"])×$(row["n"]) " *
               "α=$alpha β=$(row["beta"])"
    elseif k in ("trmm!", "trsm!")
        return "$(row["side"])$(row["uplo"])$(row["trans"])$(row["diag"]) " *
               "$(row["m"])×$(row["n"]) α=$alpha"
    end
    return "$(row["m"])×$(row["n"]) L=$(row["chunk"])"
end

# The fields of a row that identify its case within the table of its kernel
# and element type: every field that `case_fields` (bench/kernels.jl) writes,
# with the sizes first, which order the rows of a table.
const CASE_FIELDS = ("m", "n", "stride", "offset", "trans", "alpha", "beta", "chunk", "transA",
                     "transB", "k", "uplo", "side", "diag", "layout", "workspace", "form",
                     "itype", "order", "q")
case_key(row) = Tuple(get(row, f, "") for f in CASE_FIELDS)

function headline(row)
    haskey(row, "error") && return "error: $(row["error"]) ✗"
    t = row_seconds(row)
    isfinite(t) || return "unresolved timing"
    f = row["roofline_fraction"]
    fraction = isfinite(f) ? "$(round(Int, 100 * f))%" : "–"
    text = if t == 0
        "below timer resolution"
    elseif row["class"] == "latency"
        "$(round(1e9 * t; sigdigits=3)) ns"
    elseif row["class"] == "compute"
        "$(round(row["gflops"]; sigdigits=3)) GF/s $fraction"
    else
        "$(round(row["useful_gbytes_per_second"]; sigdigits=3)) GB/s $fraction"
    end
    if haskey(row, "modeled_gbytes") && t > 0 && row["class"] != "latency"
        text *= " modeled $(round(row["modeled_gbytes"] / t; sigdigits=3)) GB/s"
    end
    haskey(row, "per_caller_relative") &&
        (text *= " rel $(round(row["per_caller_relative"]; digits=2))")
    haskey(row, "speedup") && (text *= " ×$(round(row["speedup"]; digits=2))")
    !valid_result(row) && (text *= " ✗")
    get(row, "placement_sensitive", false) && (text *= " ≈")
    get(row, "clock_resolution_limited", false) && (text *= " ticks")
    flag = get(row, "check_flag", "unchecked")
    flag == "ok" || (text *= " " * flag)
    return text
end

category(row) = row["class"] == "latency" ? "latency" : row["level"]

function unit_roundoff(eltype::AbstractString)
    eltype in ("Float16", "ComplexF16") && return Float64(eps(Float16)) / 2
    eltype in ("Float32", "ComplexF32") && return Float64(eps(Float32)) / 2
    eltype in ("Float64", "ComplexF64") && return eps(Float64) / 2
    throw(ArgumentError("unsupported element type $eltype"))
end

"""
    tables(records) -> Dict

The tables of one comparison: for each (kernel, element type, caller count),
the rows by case and column (`"<backend> p<pass>"`), and the columns.
"""
function tables(records)
    result = Dict{Tuple{String,String,Int},Any}()
    for r in records, row in r["rows"]
        key = (row["kernel"], row["eltype"], r["callers"])
        t = get!(() -> (; cases=Dict{Any,Dict{String,Any}}(), columns=String[],
                        drift=r["drift_threshold"]), result, key)
        column = "$(r["backend"]) p$(r["pass"])"
        entries = get!(t.cases, case_key(row), Dict{String,Any}())
        haskey(entries, column) &&
            error("duplicate case $(case_label(row)) for $column")
        # The input index is part of the RNG seed. Matching shapes and
        # scalars alone do not establish that two backends received the same data.
        all(other -> get(other, "input_index", nothing) == get(row, "input_index", nothing),
            values(entries)) || error("case $(case_label(row)): input indices differ")
        entries[column] = merge(row, Dict("disturbed" => get(r, "disturbed", false)))
        column in t.columns || push!(t.columns, column)
    end
    return result
end

"""
    time_ratios(cases, other; ours = "innerblas") -> (; ratios, excluded)

The ratios of the time of the InnerBLAS backend `ours` (`innerblas`,
`innerblas-fast`, ...) to the time of backend `other` in the first
pass, by the holding level of the other backend's case, with latency cases
separate, over the cases of one table. A pair enters only if neither record is
disturbed, both results passed a certified accuracy check without allocating,
both use the same timing protocol and both times are finite and positive;
`excluded` counts the other pairs by reason: `"disturbed"` for a result from a
record marked disturbed, `"failed"` for a failed check or an allocating call on
either side, `"uncertified"` for a check without a justified, defined bound
(`inconclusive` or `diagnostic`), which passes but cannot fail, `"protocol"`
for different timing policies or working sets, `"placement"` for a
bandwidth-bound working set near the capacity of a physically indexed cache
on either side
(`placement_sensitive`), `"clock"` for a timed sample of fewer than
`CLOCK_TICK_FLOOR` clock ticks on either side (`clock_resolution_limited`),
and `"unresolved"` for a time below the timer resolution or undefined.
"""
function time_ratios(cases, other::AbstractString; ours::AbstractString="innerblas")
    ratios = Dict{String,Vector{Float64}}()
    excluded = Dict{String,Int}()
    for entries in values(cases)
        haskey(entries, "$ours p1") && haskey(entries, "$other p1") || continue
        a = entries["$ours p1"]
        b = entries["$other p1"]
        if get(a, "disturbed", false) || get(b, "disturbed", false)
            excluded["disturbed"] = get(excluded, "disturbed", 0) + 1
            continue
        end
        if !valid_result(a) || !valid_result(b)
            excluded["failed"] = get(excluded, "failed", 0) + 1
            continue
        end
        if !certified(a) || !certified(b)
            excluded["uncertified"] = get(excluded, "uncertified", 0) + 1
            continue
        end
        if protocol_key(a) != protocol_key(b)
            excluded["protocol"] = get(excluded, "protocol", 0) + 1
            continue
        end
        if get(a, "placement_sensitive", false) || get(b, "placement_sensitive", false)
            excluded["placement"] = get(excluded, "placement", 0) + 1
            continue
        end
        if get(a, "clock_resolution_limited", false) ||
           get(b, "clock_resolution_limited", false)
            excluded["clock"] = get(excluded, "clock", 0) + 1
            continue
        end
        ta, tb = row_seconds(a), row_seconds(b)
        if !(isfinite(ta) && isfinite(tb) && ta > 0 && tb > 0)
            excluded["unresolved"] = get(excluded, "unresolved", 0) + 1
            continue
        end
        push!(get!(ratios, category(b), Float64[]), ta / tb)
    end
    return (; ratios, excluded)
end

# Chairmarks may choose different eval counts for read-only calls. Mutable
# calls require matching policies and copies as well as a shared protocol.
# Rounds without a stored busy period ran without one.
protocol_key(row) = (get(row, "protocol_version", 0), get(row, "policy", ""),
                     get(row, "batch", 1), get(row, "cache", "warm"),
                     get(row, "ring_copies", 0), Float64(get(row, "busy_seconds", 0.0)))

geomean(v) = exp(sum(log, v) / length(v))

const EXCLUSION_REASONS = Dict("disturbed" => "a disturbed record",
                               "failed" => "a failed check or an allocating call",
                               "uncertified" => "an accuracy check without a defined, " *
                                                "justified bound",
                               "protocol" => "different timing protocols",
                               "placement" => "a working set near a cache capacity",
                               "clock" => "a timed sample of few clock ticks",
                               "unresolved" => "a time below the timer resolution")

# A result whose check has a justified, defined bound (flag `ok` or `loose`):
# only such a result may enter a performance summary. An `inconclusive` or
# `diagnostic` check passes whatever the result.
certified(row) = get(row, "check_flag", "") in ("ok", "loose")

function excluded_note(excluded)
    isempty(excluded) && return ""
    parts = ["$n with $(EXCLUSION_REASONS[reason])"
             for (reason, n) in sort!(collect(excluded))]
    return " Excluded pairs: " * join(parts, ", ") * "."
end

function print_group(key, records)
    first_record = first(records)
    commit = first(first_record["innerblas_commit"], 8)
    src = first_record["innerblas_dirty"] ? "$commit dirty" : commit
    println("\n# Comparison $key\n")
    shard = haskey(first_record, "case_shard") ? " (shard $(first_record["case_shard"]))" : ""
    println("Suite $(first_record["suite"])$shard, cpu $(first_record["cpu"]), source $src, ",
            "input seed $(first_record["input_seed"]).\n")
    println("| backend | callers | pass | position | power mode | drift | disturbed | ",
            "Float64 peak GF/s | memory GB/s | t_min ns | empty call ns | model P(fail) |")
    println("|---|---|---|---|---|---|---|---|---|---|---|---|")
    for r in sort(records; by=r -> (r["callers"], r["pass"], r["position"]))
        cal = r["calibration_before"]
        mem = cal["level_bandwidth"]["1"]["memory"]["sum"]
        pfail = min(1.0, sum((prob_failure(row["prob_terms"], unit_roundoff(row["eltype"]),
                                           r["check_lambda"]) for row in r["rows"]);
                             init=0.0))
        println("| $(r["backend"]) | $(r["callers"]) | $(r["pass"]) | $(r["position"]) | ",
                "$(get(cal, "power_mode", "unknown")) | ",
                "$(round(100 * r["calibration_drift"]; digits=1))% | $(r["disturbed"]) | ",
                "$(round(cal["fma"]["Float64"]["peak_gflops"]; digits=1)) | ",
                "$(round(mem; digits=1)) | $(round(1e9 * r["t_min"]; digits=1)) | ",
                "$(round(1e9 * get(cal, "empty_call_seconds", NaN); digits=1)) | ",
                "$(round(pfail; sigdigits=2)) |")
    end
    ts = tables(records)
    for tkey in sort!(collect(keys(ts)))
        kernel, T, callers = tkey
        t = ts[tkey]
        cols = sort(t.columns)
        println("\n## $kernel, $T, $callers caller(s)\n")
        println("| case | ", join(cols, " | "), " |")
        println("|---", "|---"^length(cols), "|")
        for ckey in sort!(collect(keys(t.cases)))
            entries = t.cases[ckey]
            cells = map(cols) do col
                haskey(entries, col) || return ""
                row = entries[col]
                backend, pass = split(col, " p")
                other = "$backend p$(pass == "1" ? 2 : 1)"
                text = headline(row)
                if haskey(entries, other)
                    a, b = row_seconds(row), row_seconds(entries[other])
                    abs(a - b) / min(a, b) > t.drift && (text *= " ≠")
                end
                text
            end
            println("| $(case_label(first(values(entries)))) | ", join(cells, " | "), " |")
        end
        backends = unique(first.(split.(cols, " p")))
        ours_list = filter(startswith("innerblas"), backends)
        others = filter(!startswith("innerblas"), backends)
        for ours in ours_list, other in others
            ratios, excluded = time_ratios(t.cases, other; ours)
            isempty(ratios) && isempty(excluded) && continue
            summary = ["$cat $(round(geomean(v); sigdigits=3)) ($(length(v)))"
                       for (cat, v) in sort!(collect(ratios))]
            println("\nTime of $ours / $other, geometric mean by holding level (latency separate; cases): ",
                    isempty(summary) ? "none" : join(summary, ", "),
                    ". Below 1, $ours is faster.",
                    excluded_note(excluded))
        end
    end
    return nothing
end

function main(args)
    isempty(args) &&
        error("usage: julia --project=bench bench/report.jl <record or directory>...")
    records = load_records(args)
    isempty(records) && error("no measurement records found")
    for (key, group) in group_records(records)
        print_group(key, group)
    end
    return nothing
end

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
