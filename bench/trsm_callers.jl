# Validate explicit right-solve choices with independent callers and matrix views.
# Usage: julia --threads=2 --project=bench bench/trsm_callers.jl 2 padded Float64 N
include("matrix_callers.jl")

function trsm_caller_cases(T, trans)
    return [Case(TrsmKernel('R', 'L', trans, 'N'), T, width, order; alpha=0.75)
            for order in (255, 513) for width in (7, 16, 48)]
end
function trsm_caller_variants(T)
    portable = IB.gemm_profile(T, :default).trsm
    candidate = T === ComplexF64 ? portable.right.unpacked : IB.gemm_profile(T, :neon).trsm
    return (FocusVariant("default", portable, true), FocusVariant("candidate", candidate, true))
end
function trsm_callers_main(args)
    length(args) == 4 || error("expected callers, layout, a BLAS element type, and N or T")
    args[3] in ("Float32", "Float64", "ComplexF32", "ComplexF64") ||
        error("expected Float32, Float64, ComplexF32 or ComplexF64")
    args[4] in ("N", "T") || error("expected transpose N or T")
    trans = only(args[4])
    return matrix_callers_main(args[1:3]; make_cases=T -> trsm_caller_cases(T, trans),
        make_variants=trsm_caller_variants, suite="trsm-callers-$(trans)")
end

abspath(PROGRAM_FILE) == @__FILE__() && trsm_callers_main(ARGS)
