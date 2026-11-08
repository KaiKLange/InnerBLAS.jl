# Validate explicit right-solve choices with independent callers and matrix views.
# Usage: julia --threads=2 --project=bench bench/trsm_callers.jl 2 padded Float64 N
#        [--profile=neon]
# The candidate is the solve of the profile of the register file, by default
# the host's (`default_register_file`); for ComplexF64 the unpacked right
# solve of the portable default.
include("matrix_callers.jl")

function trsm_caller_cases(T, trans)
    return [Case(TrsmKernel('R', 'L', trans, 'N'), T, width, order; alpha=0.75)
            for order in (255, 513) for width in (7, 16, 48)]
end
function trsm_caller_variants(T; file::Symbol=:neon)
    portable = IB.gemm_profile(T, :default).trsm
    candidate = T === ComplexF64 ? portable.right.unpacked : IB.gemm_profile(T, file).trsm
    return (FocusVariant("default", portable, true), FocusVariant("candidate", candidate, true))
end
function trsm_callers_main(args)
    file, args = profile_option(args)
    length(args) == 4 || error("expected callers, layout, a BLAS element type, and N or T")
    args[3] in ("Float32", "Float64", "ComplexF32", "ComplexF64") ||
        error("expected Float32, Float64, ComplexF32 or ComplexF64")
    args[4] in ("N", "T") || error("expected transpose N or T")
    trans = only(args[4])
    return matrix_callers_main(args[1:3]; make_cases=T -> trsm_caller_cases(T, trans),
        make_variants=T -> trsm_caller_variants(T; file), suite="trsm-callers-$(trans)")
end

abspath(PROGRAM_FILE) == @__FILE__() && trsm_callers_main(ARGS)
