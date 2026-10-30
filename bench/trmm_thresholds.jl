# Validate the explicit 32-column Fast packing candidate on shapes excluded
# from trmm_pack.jl, including odd orders and the threshold boundary. The
# candidate comes from the M1 packing sweep of bench/results/2026-10-29_m1_policy.md
# (2026-10-29_m1_trmm_pack.csv); no default is changed.
# Run with --project=bench and --check-bounds=auto. Uses three shuffled passes,
# prewarming, numerical/allocation checks and full before/after calibration.
include("m1_variants.jl")

function trmm_threshold_cases()
    list = Tuple{Case,Vector{FocusVariant}}[]
    for T in (Float32, Float64), uplo in ('U', 'L'), m in (191, 192, 383, 384, 767, 768),
        n in (24, 31, 32, 33, 48, 96)
        push!(list, (Case(TrmmKernel('L', uplo, 'T', 'N'), T, m, n; alpha=0.75),
                     FocusVariant[
                         FocusVariant("default-workspace", IB.default_algorithm(IB.trmm!, T), true),
                         FocusVariant("fast", IB.Fast(), true),
                         FocusVariant("fast-columns-32", IB.Fast(trmm_pack_columns=32), true)]))
    end
    return list
end

abspath(PROGRAM_FILE) == @__FILE__() &&
    variants_main(trmm_threshold_cases(); suite="trmm-thresholds", prewarm=true)
