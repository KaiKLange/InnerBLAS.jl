# Optional first-call diagnostics, separate from the package image workload.
module CompilationProbes
using ..CompilationWorkloads: core_calls, core_setup

# Optional diagnostic probes. These never run during package loading.
# The first calls: a name and the call on the operands of `SETUP`.
const SMALL_CALLS = (("dotc", "InnerBLAS.dotc(x, y)"), ("dotu", "InnerBLAS.dotu(x, y)"),
               ("dot", "InnerBLAS.dot(x, y)"), ("axpy!", "InnerBLAS.axpy!(α, x, y)"),
               ("axpby!", "InnerBLAS.axpby!(α, x, β, y)"),
               ("scal!", "InnerBLAS.scal!(α, x)"),
               ("copy!", "InnerBLAS.copy!(y, x)"), ("swap!", "InnerBLAS.swap!(x, y)"),
               ("fill!", "InnerBLAS.fill!(x, α)"), ("asum", "InnerBLAS.asum(x)"),
               ("iamax", "InnerBLAS.iamax(x)"), ("nrm2", "InnerBLAS.nrm2(x)"),
               ("rot!", "InnerBLAS.rot!(x, y, α, β)"),
               ("gemv! character", "InnerBLAS.gemv!('N', α, A, x, β, y)"),
               ("gemv! wrapper", "InnerBLAS.gemv!(α, transpose(A), x, β, y)"),
               ("ger!", "InnerBLAS.ger!(α, x, y, A)"),
               ("gerc!", "InnerBLAS.gerc!(α, x, y, A)"),
               ("gemm! character", "InnerBLAS.gemm!('N', 'T', α, A, A, β, C)"),
               ("gemm! wrapper", "InnerBLAS.gemm!(α, transpose(A), A, β, C)"),
               ("trsm!", "InnerBLAS.trsm!('L', 'L', 'N', 'N', α, A, C)"))

const SETUP = "x = randn(T, 8); y = randn(T, 8); A = randn(T, 8, 8); " *
              "C = randn(T, 8, 8); α = real(T)(0.5); β = real(T)(0.25)"

# Matrix probes use order 64; the default scalar/vector workload stays small.
const MATRIX_SETUP = "x = fill(T(0.01), 64); y = copy(x); " *
    "A = fill(T(0.01), 64, 64); A[diagind(A)] .= T(2); C = copy(A); " *
    "α = real(T)(0.5); β = real(T)(0.25)"
const PROFILE_SETUP = "profile = InnerBLAS.gemm_profile(T, :neon); "

function matrix_budget_calls()
    cases = Tuple{String,String,String}[
        ("geru!", "InnerBLAS.geru!(α, x, y, A)", MATRIX_SETUP),
        ("trsv!", "InnerBLAS.trsv!('L', 'N', 'N', A, x)", MATRIX_SETUP),
        ("trmv!", "InnerBLAS.trmv!('L', 'N', 'N', A, x)", MATRIX_SETUP),
        ("gemv! workspace streaming", "InnerBLAS.gemv!('N', α, A, x, β, y, ws, alg)",
         MATRIX_SETUP * "; alg = InnerBLAS.Streaming{div(64, sizeof(T)),1}(0); " *
         "ws = Vector{UInt8}(undef, InnerBLAS.gemv_workspace_size(T, 64, 64, alg))"),
    ]
    for (kernel, args, sizecall) in (
        ("gemm!", "'N', 'N', α, A, A, β, C", "gemm_workspace_size(T, 64, 64, 64, alg)"),
        ("syrk!", "'L', 'N', α, A, β, C", "syrk_workspace_size(T, 64, 64, alg)"),
        ("herk!", "'L', 'N', α, A, β, C", "syrk_workspace_size(T, 64, 64, alg)"),
        ("trsm!", "'L', 'L', 'N', 'N', α, A, C", "trsm_workspace_size(T, 'L', 64, 64, alg)"),
    )
        push!(cases, ("$kernel default 64", "InnerBLAS.$kernel($args)", MATRIX_SETUP))
        field = kernel == "trsm!" ? "trsm" : "unpacked"
        push!(cases, ("$kernel profile neon", "InnerBLAS.$kernel($args, alg)",
                      MATRIX_SETUP * "; " * PROFILE_SETUP * "alg = profile.$field"))
        # Force packing at this size rather than relying on BySize thresholds.
        push!(cases, ("$kernel workspace neon packed", "InnerBLAS.$kernel($args, ws, alg)",
                      MATRIX_SETUP * "; " * PROFILE_SETUP * "alg = profile.packed; " *
                      "ws = Vector{UInt8}(undef, InnerBLAS.$sizecall)"))
        # Do not resolve a profile or query Tuned workspace sizes before timing.
        push!(cases, ("$kernel Tuned cold", "InnerBLAS.$kernel($args, alg)",
                      MATRIX_SETUP * "; alg = InnerBLAS.Tuned()"))
    end
    return Tuple(cases)
end

const LEGACY_PROBES = (map(case -> (case..., SETUP), SMALL_CALLS)..., matrix_budget_calls()...)


function core_probes()
    calls = core_calls(Float64)
    chosen = filter(c -> occursin("InnerBLAS.Fast()",c) && !occursin("wsm",c),calls)
    return Tuple(("core " * call,call,core_setup(;reuse=true)) for call in chosen)
end

function optional_probes()
    setup = "A=ones(T,8,8); B=copy(A); C=copy(A); x=ones(T,8); y=copy(x); " *
            "a=one(real(T)); b=zero(real(T))"
    return (
        ("precision widened gemv", "InnerBLAS.gemv!('N',a,A,x,b,y,alg)",
         setup * "; alg=InnerBLAS.Widened{Float64}(InnerBLAS.Fast())"),
        ("composition gemm3", "InnerBLAS.gemm3!('L','N','N',a,A,B,A,b,C,ws,alg)",
         setup * "; alg=InnerBLAS.Fast(); ws=zeros(UInt8,InnerBLAS.gemm3_workspace_size(T,'L',8,8,8,8,alg))"),
        ("profile resolution", "InnerBLAS.tuned_profile(T)", ""),
        ("prepared profile gemm", "InnerBLAS.gemm!('N','N',a,A,B,b,C,alg)",
         setup * "; alg=InnerBLAS.tuned_profile(T).bysize"),
    )
end

function triangular_choice_probes()
    return (
        ("explicit right trsm neon", "InnerBLAS.trsm!('R','L','N','N',a,A,B,ws,alg)",
         "A=fill(T(1/513),513,513); for i in 1:513; A[i,i]=2; end; B=ones(T,48,513); " *
         "a=real(T)(0.75); alg=InnerBLAS.gemm_profile(T,:neon).trsm; " *
         "ws=Vector{UInt8}(undef,InnerBLAS.trsm_workspace_size(T,'R',48,513,alg))"),
        ("explicit transposed trmm cap32", "InnerBLAS.trmm!('L','L','T','N',a,A,B,ws,alg)",
         "A=fill(T(1/384),384,384); B=ones(T,384,48); a=real(T)(0.75); " *
         "alg=InnerBLAS.Fast(trmm_pack_columns=32); " *
         "ws=Vector{UInt8}(undef,InnerBLAS.trmm_workspace_size(T,'L',384,48,alg))"),
    )
end

budget_probes() = (LEGACY_PROBES...,core_probes()...,optional_probes()...,triangular_choice_probes()...)

# Classify the cost without conflating first use of Tuned with a kernel call
# whose concrete profile was prepared before the timer.
probe_phase(name) = name == "profile resolution" ? "profile_resolution" :
    occursin("Tuned cold",name) ? "selection_and_kernel" : "kernel"

end
