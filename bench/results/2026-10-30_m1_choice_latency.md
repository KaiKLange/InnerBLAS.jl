# M1 first use of explicit algorithms, 2026-10-30

The measured explicit TRSM choices have a first-use compilation cost even with
the current package image cached. Candidate first-call medians range from
0.64 to 3.24 seconds on this grid, almost all Julia compilation. Every second
call reports zero additional compilation. This is a setup tradeoff to consider
alongside the calibrated throughput results, not a reason to select a profile
inside every kernel call.

## Conditions and boundaries

Clean source `ee87ff3`, Julia 1.13.0, native `apple-m1` image, automatic bounds
checks, one Julia thread, one BLAS thread, one image partition, AC power and
low-power mode disabled. The existing benchmark environment uses manifest hash
`db6fa30e32ae39837bfb2a7e5c38007f7b56b561722b6d899b3d2594a21dd26c`.
Thirty fresh child processes ran serially: three observations for each of ten
kernel/type/algorithm combinations. Source identity was checked before and
after the run. The package and dependency caches were already available; this
is neither an empty-depot image build nor a package loading measurement.

The probes reuse `budget_first_call_code` and `run_fresh` from `bench/budget.jl`.
They measure setup separately, including random fixture generation, algorithm
construction and workspace allocation. Package loading precedes those timers.
First- and second-call wall and cumulative Julia compilation clocks surround
the public call from global scope. Each child uses random seed zero. The second
call reuses the first call's output as input; it is not a calibrated repeated
throughput benchmark. No numerical or allocation claim is derived from these
latency rows: the preceding calibrated harness runs validate the algorithms.

TRSM uses a dense well-conditioned lower non-unit triangle of order 513,
right-side normal solves with 48 B rows and alpha 0.75. The default is the
portable TRSM profile. Candidates are NEON for Float32, Float64 and ComplexF32,
and portable `right.unpacked` for ComplexF64. TRMM uses Float64, left lower
transpose, non-unit diagonal, order 384, 48 B columns and alpha 0.75; it
compares default Fast with `Fast(trmm_pack_columns=32)`.

## Observations

All times below are seconds. Medians and first-call ranges use three fresh
processes per row. Setup includes compilation of setup operations and should
not be interpreted as just the cost of resolving a profile.

| Kernel | Type | Choice | Setup median | First median | First range | First compile median |
|:--|:--|:--|--:|--:|:--|--:|
| trsm! | Float32 | default | 0.158 | 0.020 | 0.020–0.021 | 0.020 |
| trsm! | Float32 | candidate | 0.191 | 0.698 | 0.696–0.706 | 0.698 |
| trsm! | Float64 | default | 0.218 | 0.006 | 0.005–0.006 | 0.005 |
| trsm! | Float64 | candidate | 0.306 | 0.639 | 0.633–0.642 | 0.638 |
| trsm! | ComplexF32 | default | 0.146 | 0.027 | 0.027–0.030 | 0.026 |
| trsm! | ComplexF32 | candidate | 0.189 | 1.680 | 1.602–1.936 | 1.679 |
| trsm! | ComplexF64 | default | 0.148 | 0.008 | 0.007–0.008 | 0.005 |
| trsm! | ComplexF64 | candidate | 0.147 | 3.235 | 3.228–3.266 | 3.233 |
| trmm! | Float64 | default | 0.184 | 0.532 | 0.517–0.704 | 0.531 |
| trmm! | Float64 | cap32 | 0.192 | 0.538 | 0.519–0.558 | 0.538 |

The full [CSV](https://github.com/KaiKLange/InnerBLAS.jl/blob/records/bench/results/2026-10-30_m1_choice_latency.csv) includes every setup, first-call
and second-call clock. All 30 second calls report exactly zero additional
Julia compilation. Both Float64 TRMM choices have similar first-call costs
in these observations; the packing-column override does not eliminate the
first-use work of this entry form.

The execution order is fixed, the sample count is small and no throughput
calibration gate applies to these compilation probes. Do not infer universal
latency budgets, compiler-internal causes or an amortization crossover from
these times. Shapes, flags, views, wrappers and derivative entry points can
require different specializations. Measurements on another image or target
may differ. The result supports explicitly preparing and warming the exact
application calls before latency-sensitive work, then using calibrated
workload timings to judge whether the choice is worthwhile.

## Reproduction

Instantiate the benchmark environment and first ensure its normal package image
is cached. Save this script outside the repository and run it from the
repository root using Julia 1.13 with `--project=bench --threads=1
--startup-file=no --check-bounds=auto --heap-size-hint=1G`,
`JULIA_IMAGE_THREADS=1`, `JULIA_NUM_PRECOMPILE_TASKS=1` and
`OPENBLAS_NUM_THREADS=1`. Pass a scratch TOML output path as its argument.
Use the same dependency/cache environment for all cases; the first depot must
be writable. Prevent idle sleep only while the job runs.

```julia
include(joinpath(pwd(), "bench", "budget.jl"))
source = git_state()
rows = Dict{String,Any}[]
for pass in 1:3
    for T in ("Float32", "Float64", "ComplexF32", "ComplexF64"), name in ("default", "candidate")
        alg = name == "default" ? "InnerBLAS.gemm_profile(T,:default).trsm" :
              T == "ComplexF64" ? "InnerBLAS.gemm_profile(T,:default).trsm.right.unpacked" :
              "InnerBLAS.gemm_profile(T,:neon).trsm"
        setup = "A=randn(T,513,513)/513; for i in 1:513; A[i,i]=2; end; B=randn(T,48,513); alg=$alg; ws=Vector{UInt8}(undef,InnerBLAS.trsm_workspace_size(T,'R',48,513,alg))"
        call = "InnerBLAS.trsm!('R','L','N','N',0.75,A,B,ws,alg)"
        timing = TOML.parse(run_fresh(budget_first_call_code(T,(name,call,setup)), first(DEPOT_PATH)))
        push!(rows,merge(Dict{String,Any}("pass"=>pass,"kernel"=>"trsm!","eltype"=>T,"variant"=>name),timing))
        println("Completed ",pass," ",T," ",name); flush(stdout)
    end
    for cap in (0,32)
        setup = "A=randn(T,384,384)/384; B=randn(T,384,48); alg=" * (cap == 0 ? "InnerBLAS.Fast()" : "InnerBLAS.Fast(trmm_pack_columns=32)") * "; ws=Vector{UInt8}(undef,InnerBLAS.trmm_workspace_size(T,'L',384,48,alg))"
        call = "InnerBLAS.trmm!('L','L','T','N',0.75,A,B,ws,alg)"
        timing=TOML.parse(run_fresh(budget_first_call_code("Float64",("trmm",call,setup)),first(DEPOT_PATH)))
        push!(rows,merge(Dict{String,Any}("pass"=>pass,"kernel"=>"trmm!","eltype"=>"Float64","variant"=>cap==0 ? "default" : "cap32"),timing))
        println("Completed ",pass," TRMM ",cap); flush(stdout)
    end
    open(ARGS[1],"w") do io
        TOML.print(io,Dict("source"=>Dict(string(k)=>v for (k,v) in pairs(source)),"complete"=>pass==3,"julia"=>string(VERSION),"cpu"=>Sys.CPU_NAME,"rows"=>rows))
    end
end
@assert git_state()==source
```
