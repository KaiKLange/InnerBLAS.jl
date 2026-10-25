# Compare Fast with the public default and its manually selected inner
# algorithm. Includes rectangular shapes outside the initial M1 sample.
# Uses the full calibration, restoration, validation and record protocol of
# m1_variants.jl. Run sequentially with other benchmarks, as bench/README.md
# describes, with --project=bench and --check-bounds=auto.
include("m1_variants.jl")

function fast_cases()
    list = Tuple{Case,Vector{FocusVariant}}[]
    for T in (Float64, ComplexF64), (m, n) in
        ((128, 128), (512, 512), (96, 192), (192, 96), (192, 256))
        push!(list, (Case(GeqrfKernel(), T, m, n), FocusVariant[
            FocusVariant("default", IB.vectorized_geqrf(T), true),
            FocusVariant("fast", IB.Fast(), true),
            FocusVariant("manual", IB.blocked_geqrf(T), true)]))
        for trans in ('N', 'T')
            base = IB.default_algorithm(IB.trmm!, T)
            packed = T <: Real && trans == 'T' && m >= 128 && n >= 128
            inner = packed ? IB.gemm_profile(T, :default).packed : base
            workspace = !(T <: Complex && trans == 'T')
            push!(list, (Case(TrmmKernel('L', 'L', trans, 'N'), T, m, n), FocusVariant[
                FocusVariant("default", base, false),
                FocusVariant("fast", IB.Fast(), true),
                FocusVariant("manual", inner, workspace)]))
        end
    end
    return list
end

abspath(PROGRAM_FILE) == @__FILE__() &&
    variants_main(fast_cases(); suite="fast-policy", prewarm=true)
