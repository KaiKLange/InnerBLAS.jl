# Explicit TRMM threshold comparison with independent callers and matrix views.
# Usage: julia --threads=4 --project=bench bench/trmm_callers.jl 4 padded Float32
include("matrix_callers.jl")

function caller_cases(T)
    return [Case(TrmmKernel('L', uplo, 'T', 'N'), T, m, n; alpha=0.75)
            for uplo in ('U', 'L') for m in (191, 384, 767) for n in (31, 32, 48, 96)]
end

function trmm_callers_main(args)
    return matrix_callers_main(args; make_cases=caller_cases, suite="trmm-callers",
        make_variants=T -> (FocusVariant("fast", IB.Fast(), true),
                            FocusVariant("fast-columns-32", IB.Fast(trmm_pack_columns=32), true)))
end

abspath(PROGRAM_FILE) == @__FILE__() && trmm_callers_main(ARGS)
