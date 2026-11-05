# The performance and accuracy model of the harness (bench/README.md,
# sections 1.3 and 1.4): the cache level that holds a case's operands, its
# roofline time and performance class, and the flags of its accuracy check.
# Standard library only, so that the test suite can include it.

"""
    Machine

The quantities of a calibration record that the model uses: the FMA peak in
flops per second per caller, by real element type and caller count; the data
caches; the bandwidth in bytes per second per caller, by caller count, level
and kind (`STREAM_KINDS`: `"sum"`, `"copy"`, `"update"`, `"scale"`,
`"fill"`); the points of the bandwidth sweep, pairs of a working-set size in
bytes and a bandwidth in bytes per second, by caller count and kind, sorted by
size; and `t_min`, the threshold of the
latency-bound class in seconds.
"""
struct Machine
    peak::Dict{String,Dict{Int,Float64}}
    levels::Vector{Dict{String,Any}}
    bandwidth::Dict{Int,Dict{String,Dict{String,Float64}}}
    sweep::Dict{Int,Dict{String,Vector{Tuple{Float64,Float64}}}}
    t_min::Float64
end

"""
    Machine(calibration::AbstractDict) -> Machine

Read the model quantities from a calibration dictionary as written by
`calibrate` (bench/calibration.jl).
"""
function Machine(cal::AbstractDict)
    peak = Dict{String,Dict{Int,Float64}}()
    for (T, d) in cal["fma"]
        peak[T] = Dict(parse(Int, c) => 1e9 * g for (c, g) in d["peak_gflops_per_caller"])
    end
    bandwidth = Dict{Int,Dict{String,Dict{String,Float64}}}()
    for (c, levels) in cal["level_bandwidth"]
        bandwidth[parse(Int, c)] = Dict(level => Dict(k => 1e9 * v for (k, v) in kinds)
                                        for (level, kinds) in levels)
    end
    sweep = Dict{Int,Dict{String,Vector{Tuple{Float64,Float64}}}}()
    for (c, kinds) in get(cal, "bandwidth", Dict())
        sweep[parse(Int, c)] = Dict(k => sort!([(Float64(p[1]), 1e9 * p[2]) for p in pts])
                                    for (k, pts) in kinds)
    end
    return Machine(peak, cal["levels"], bandwidth, sweep, cal["t_min"])
end

"""
    bandwidth_at(machine, callers, kind, footprint) -> Float64 or nothing

The bandwidth of `kind` for a working set of `footprint` bytes from the sweep
of `callers` callers, interpolated linearly in the logarithm of the size
between the two nearest sizes, and the value of the nearest size outside the
sweep; `nothing` without a sweep of that kind.
"""
function bandwidth_at(m::Machine, callers::Integer, kind::AbstractString, footprint::Real)
    pts = get(get(m.sweep, callers, Dict{String,Vector{Tuple{Float64,Float64}}}()), kind,
              nothing)
    (pts === nothing || isempty(pts)) && return nothing
    footprint <= pts[1][1] && return pts[1][2]
    footprint >= pts[end][1] && return pts[end][2]
    j = findfirst(p -> p[1] >= footprint, pts)
    (s0, b0), (s1, b1) = pts[j - 1], pts[j]
    w = log(footprint / s0) / log(s1 / s0)
    return b0 + w * (b1 - b0)
end

"""
    holding_level(machine, footprint, callers) -> String

The level that holds a warm working set of `footprint` bytes for one of
`callers` concurrent callers: the first cache level whose capacity, divided
among the callers that share it, is at least the footprint, or `"memory"`.
"""
function holding_level(m::Machine, footprint::Real, callers::Integer)
    for level in m.levels
        share = min(callers, level["shared_by"])
        footprint <= level["bytes"] / share && return level["name"]
    end
    return "memory"
end

"""
    placement_sensitive(machine, class, footprint, callers) -> Bool

Whether a row of performance class `class` is bandwidth-bound and has a warm
working set of `footprint` bytes between 3/4 and 3/2 of the capacity of a
cache level after the first, divided among the callers that share it. Such a
level is physically indexed: whether the working set fits depends on the
physical pages that the operands receive, which change with each allocation.
On the Xeon W-2145, level 1 rows with a footprint of 1 MiB, the capacity of
its L2, took up to 1.9 times longer in one pass than in the other, for every
library, while rows of 2 MiB agreed within 5%. Compute-bound and
latency-bound rows are not marked: their time does not follow the level that
holds the working set, and the evidence covers bandwidth-bound rows only.
"""
function placement_sensitive(m::Machine, class::AbstractString, footprint::Real,
                             callers::Integer)
    class == "bandwidth" || return false
    for level in Iterators.drop(m.levels, 1)
        capacity = level["bytes"] / min(callers, level["shared_by"])
        3capacity / 4 <= footprint <= 3capacity / 2 && return true
    end
    return false
end

"""
    roofline(machine; flops, bytes, footprint, realtype, kind, callers)
        -> (; t_roof, level, bandwidth, peak, intensity, ridge)

The roofline time `max(F/π, Q/B)` of a case with `flops` nominal flops and
`bytes` useful bytes, for one of `callers` callers: `π` is the FMA peak of
`realtype` per caller, and `B` the bandwidth of kind `kind` that the
calibration measured for a working set of `footprint` bytes
(`bandwidth_at`), or, without a sweep, the bandwidth of the level that holds
it. A working set slightly larger than a cache is still served partly from
that cache, which the sweep measures and the value of the next level does
not: on a Xeon W-2145, cases just above the L2 capacity ran up to five times
faster than the L3 value. `level` is the level that holds the working set.
Caller counts without a calibration use the nearest calibrated count below.
"""
function roofline(m::Machine; flops::Real, bytes::Real, footprint::Real,
                  realtype::AbstractString, kind::AbstractString, callers::Integer)
    level = holding_level(m, footprint, callers)
    c_peak = nearest_count(keys(m.peak[realtype]), callers)
    c_bw = nearest_count(keys(m.bandwidth), callers)
    π_ = m.peak[realtype][c_peak]
    B = something(bandwidth_at(m, c_bw, kind, footprint), m.bandwidth[c_bw][level][kind])
    t_roof = max(flops / π_, bytes / B)
    intensity = bytes == 0 ? Inf : flops / bytes
    return (; t_roof, level, bandwidth=B, peak=π_, intensity, ridge=π_ / B)
end

nearest_count(counts, c) = maximum(filter(<=(c), collect(counts)); init=minimum(counts))

"""
    performance_class(t_roof, intensity, ridge, t_min) -> String

`"latency"` if `t_roof < t_min`, otherwise `"compute"` if the intensity is
above the ridge point and `"bandwidth"` if not (bench/README.md, section 1.4).
"""
function performance_class(t_roof::Real, intensity::Real, ridge::Real, t_min::Real)
    t_roof < t_min && return "latency"
    return intensity > ridge ? "compute" : "bandwidth"
end

"""
    headline_seconds(seconds_min, seconds_median, cache) -> Float64

The time that a case's headline value uses: the minimum for a warm case and
the median for a cold one.
"""
headline_seconds(tmin, tmed, cache) = cache == "cold" ? tmed : tmin

"""
    check_flag(D, u; justified = true) -> String

The flag of an accuracy check with depth `D` and unit roundoff `u`:
`"inconclusive"` if `D u >= 1`, where `γ(D)` is undefined; `"diagnostic"` if
the backend has no justified bound; `"loose"` if `D u > 1/10`, where the bound
detects only gross errors; and `"ok"` otherwise (bench/README.md, section 1.3).
"""
function check_flag(D::Integer, u::Real; justified::Bool=true)
    D * u >= 1 && return "inconclusive"
    justified || return "diagnostic"
    return D * u > 1 / 10 ? "loose" : "ok"
end

"""
    gamma_prob(D, u, λ) -> Float64

The probabilistic counterpart `γ̃(D) = exp(λ √D u + D u²/(1 - u)) - 1` of
Higham and Mary (2019), a diagnostic reported beside the deterministic bound.
"""
gamma_prob(D::Integer, u::Real, λ::Real) = expm1(λ * sqrt(D) * u + D * u^2 / (1 - u))

"""
    prob_failure(terms, u, λ) -> Float64

The model probability `2 terms exp(-λ²(1 - u)²/2)` that at least one of
`terms` rounding-error products exceeds `γ̃`, the union bound of Higham and
Mary; at most 1.
"""
prob_failure(terms::Integer, u::Real, λ::Real) =
    min(1.0, 2 * terms * exp(-λ^2 * (1 - u)^2 / 2))

"""
    median(v) -> Float64

The median of a nonempty collection of numbers, such as a vector or a matrix.
"""
function median(v)
    s = sort!(vec(Float64.(collect(v))))
    n = length(s)
    n > 0 || throw(ArgumentError("median of an empty collection"))
    return isodd(n) ? s[(n + 1) ÷ 2] : (s[n ÷ 2] + s[n ÷ 2 + 1]) / 2
end

"""
    rounds_summary(times)
        -> (; seconds_median, seconds_min, slowest_median, slowest_min, calls_per_second)

Summarize synchronized rounds, where `times[r, w]` is the time per call of
caller `w` in round `r`. A round ends when its slowest caller ends, so the
aggregate throughput of a round is the number of callers divided by its
slowest time per call; `calls_per_second` is the median of the rounds'
throughputs, and `slowest_median` the median of the slowest times
(bench/README.md, section 1.9). The median and minimum of all times per call describe the
latency of one call. The headline for warm synchronized rounds is
`slowest_min`, the fastest complete round.
"""
function rounds_summary(times::AbstractMatrix)
    callers = size(times, 2)
    slowest = [maximum(view(times, r, :)) for r in axes(times, 1)]
    return (; seconds_median=median(times), seconds_min=minimum(times),
            slowest_median=median(slowest), slowest_min=minimum(slowest),
            calls_per_second=median(callers ./ slowest))
end

# Records without the minimum round maximum cannot use a caller's
# minimum latency for a synchronized round's time.
function row_seconds(row)
    get(row, "policy", "") == "rounds" && return get(row, "seconds_slowest_min", NaN)
    return headline_seconds(row["seconds_min"], get(row, "seconds_median", row["seconds_min"]),
                            get(row, "cache", "warm"))
end
