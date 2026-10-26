# Compare Fast with the public default, with and without a workspace, and
# with the inner algorithms it can select: the packed real TRMM and, for the
# complex types, the earlier unpacked preference `trmm_unpacked_max = 512`.
# Uses the full calibration, restoration, validation and record protocol of
# m1_variants.jl. Run sequentially with other benchmarks, as bench/README.md
# describes, with --project=bench and --check-bounds=auto.
include("m1_variants.jl")

function fast_cases()
    list = Tuple{Case,Vector{FocusVariant}}[]
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in
        ((128, 128), (256, 256), (512, 512), (96, 192), (192, 96), (192, 256), (1024, 240))
        push!(list, (Case(GeqrfKernel(), T, m, n), FocusVariant[
            FocusVariant("default", IB.vectorized_geqrf(T), true),
            FocusVariant("fast", IB.Fast(), true),
            FocusVariant("manual", IB.blocked_geqrf(T), true)]))
        for trans in ('N', 'T')
            base = IB.default_algorithm(IB.trmm!, T)
            variants = FocusVariant[FocusVariant("default", base, false),
                FocusVariant("default-workspace", base, true),
                FocusVariant("fast", IB.Fast(), true)]
            T <: Real && push!(variants,
                FocusVariant("packed", IB.gemm_profile(T, :default).packed, true))
            T <: Complex && push!(variants,
                FocusVariant("fast-unpacked-512", IB.Fast(trmm_unpacked_max=512), true))
            push!(list, (Case(TrmmKernel('L', 'L', trans, 'N'), T, m, n), variants))
        end
    end
    return list
end

abspath(PROGRAM_FILE) == @__FILE__() &&
    variants_main(fast_cases(); suite="fast-policy", prewarm=true)
