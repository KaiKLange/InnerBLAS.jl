# Compare the portable solve algorithms with those of the profile of a register
# file in bounded batches.
# Usage: julia --project=bench bench/trsm_profiles.jl Float64 L N [--profile=neon]
# The profile defaults to the host's register file (`default_register_file`).
include("m1_variants.jl")

function trsm_profile_cases(T, side, trans; orders=(191, 384, 767), widths=(8, 32, 96),
                            file::Symbol=:neon)
    portable = IB.gemm_profile(T, :default).trsm
    profile = IB.gemm_profile(T, file).trsm
    inner = side == 'L' ? portable.left : portable.right
    variants = FocusVariant[
        FocusVariant("default", portable, true),
        FocusVariant(string(file), profile, true),
        FocusVariant("default-packed", inner.packed, true),
        FocusVariant("default-unpacked", inner.unpacked, true),
    ]
    return [(Case(TrsmKernel(side, 'L', trans, 'N'), T,
                   side == 'L' ? order : width, side == 'L' ? width : order;
                   alpha=0.75), variants) for order in orders for width in widths]
end

function trsm_profiles_main(args)
    file, args = profile_option(args)
    length(args) == 3 || error("expected Float64 or ComplexF64, side L or R, transpose N or T")
    args[1] in ("Float64", "ComplexF64") || error("expected Float64 or ComplexF64")
    args[2] in ("L", "R") || error("expected side L or R")
    args[3] in ("N", "T") || error("expected transpose N or T")
    T = args[1] == "Float64" ? Float64 : ComplexF64
    side, trans = only(args[2]), only(args[3])
    return variants_main(trsm_profile_cases(T, side, trans; file);
                         suite="trsm-profiles-$(T)-$(side)-$(trans)", prewarm=true)
end

abspath(PROGRAM_FILE) == @__FILE__() && trsm_profiles_main(ARGS)
