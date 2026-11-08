# The performance and accuracy model of the harness (bench/README.md,
# sections 1.3 and 1.4): the cache level that holds a case's operands, its
# roofline time and performance class, and the flags of its accuracy check.
# Standard library only, so that the test suite can include it.

"""
    Machine

Calibration inputs for the performance model: measured FMA throughput, cache
capacities, bandwidth summaries and working-set sweeps, and the latency floor
`t_min`. Rates are per caller in FLOP/s or bytes/s; sizes are bytes and times
are seconds. FMA rates are keyed by real element type and caller count.
Bandwidth rates additionally distinguish read, copy, update, scale and fill
patterns. These are achieved rates, not verified hardware limits.
`clock_tick` is the smallest step of the timer that the timing reads
(`clock_tick_seconds`), `NaN` when the calibration did not measure it.
"""
struct Machine
    peak::Dict{String,Dict{Int,Float64}}
    levels::Vector{Dict{String,Any}}
    bandwidth::Dict{Int,Dict{String,Dict{String,Float64}}}
    sweep::Dict{Int,Dict{String,Vector{Tuple{Float64,Float64}}}}
    t_min::Float64
    clock_tick::Float64
end
Machine(peak, levels, bandwidth, sweep, t_min) =
    Machine(peak, levels, bandwidth, sweep, t_min, NaN)

"""
    CLOCK_TICK_FLOOR = 50

The fewest clock ticks in one timed sample of a row whose time enters a
comparison: a sample of fewer ticks has a quantization error above 2 %, and
on a coarse timer, such as the 24 MHz counter of Apple M1 (41.67 ns) or the
25 MHz generic timer of Neoverse N1 machines, a sample of one to four calls
of a small in-place kernel spans one or two ticks. `bench/run.jl` marks such
rows `clock_resolution_limited`, and `bench/report.jl` leaves them out of the
time ratios.
"""
const CLOCK_TICK_FLOOR = 50

"""
    clock_fields(sample_seconds, tick) -> Dict

The fields of a record row on the clock resolution of its timed sample, the
time of the calls of one sample: `sample_seconds`, `clock_ticks`, the number
of ticks of `tick` seconds in it, and `clock_resolution_limited`, whether it
has fewer than `CLOCK_TICK_FLOOR` ticks. A tick that was not measured gives
no limit.
"""
function clock_fields(sample_seconds::Real, tick::Real)
    ticks = isfinite(tick) && tick > 0 ? sample_seconds / tick : NaN
    return Dict{String,Any}("sample_seconds" => Float64(sample_seconds),
                            "clock_ticks" => ticks,
                            "clock_resolution_limited" => isfinite(ticks) &&
                                                          ticks < CLOCK_TICK_FLOOR)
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
    return Machine(peak, cal["levels"], bandwidth, sweep, cal["t_min"],
                   Float64(get(cal, "clock_tick_seconds", NaN)))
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

Flag a bandwidth-bound case whose warm footprint lies within 3/4 to 3/2 of
a cache capacity after L1, divided among callers sharing that cache. Physical
page placement can change cache conflicts near these boundaries. The report
excludes flagged cases from aggregate ratios. This conservative heuristic
neither tests the cache indexing scheme nor proves stability outside the band;
its motivating observations are in bench/results/prose_harness_notes.md.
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
it. Interpolation captures partial cache reuse near capacity boundaries that
a single per-level value would miss. `level` labels the estimated holding
level; it does not describe every access. An unmeasured caller count uses the
nearest calibrated count below it, or the smallest count if none is below.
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
