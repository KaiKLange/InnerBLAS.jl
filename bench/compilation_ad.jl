# Run in an environment containing InnerBLAS and Enzyme, for example the
# package test environment. Enzyme is not a dependency of the ordinary harness.
# julia --check-bounds=auto --project=<environment> bench/compilation_ad.jl
# Output is TOML; redirect it to retain the record. Repeat in a fresh process.
using TOML

include("compilation_timing.jl")
Base.cumulative_compile_timing(true)
compilation_stamp()
records = Dict{String,Any}[]
function record_phase!(records, phase, start, stop)
    seconds, compiled = compilation_seconds(start, stop)
    push!(records, Dict("phase" => phase, "seconds" => seconds,
                        "julia_compile_seconds" => compiled))
end
start = compilation_stamp()
using InnerBLAS
stop = compilation_stamp()
record_phase!(records, "package_load", start, stop)
start = compilation_stamp()
using Enzyme
stop = compilation_stamp()
record_phase!(records, "ad_load", start, stop)

x, dx, y = ones(8), ones(8), fill(2.0, 8)
# Warm the exact primal and construct annotations before the AD timer.
start = compilation_stamp()
InnerBLAS.dotc(x, y, InnerBLAS.Fast())
stop = compilation_stamp()
record_phase!(records, "primal_prepare", start, stop)
ax, ay, policy = Enzyme.Duplicated(x, dx), Enzyme.Const(y), Enzyme.Const(InnerBLAS.Fast())
# Keep the calls at top level so the clocks include compilation of each entry.
ad_start = compilation_stamp()
result = Enzyme.autodiff(Enzyme.Forward, InnerBLAS.dotc, ax, ay, policy)
ad_stop = compilation_stamp()
record_phase!(records, "ad_first", ad_start, ad_stop)
only(result) == 16.0 || error("Incorrect dot tangent in compilation probe")
ad_start = compilation_stamp()
result = Enzyme.autodiff(Enzyme.Forward, InnerBLAS.dotc, ax, ay, policy)
ad_stop = compilation_stamp()
record_phase!(records, "ad_second", ad_start, ad_stop)
only(result) == 16.0 || error("Incorrect dot tangent in compilation probe")

project = Base.active_project()
options = Base.JLOptions()
TOML.print(stdout,Dict("workload"=>"forward_fast_dot_v1", "julia"=>string(VERSION),
    "enzyme"=>string(pkgversion(Enzyme)), "innerblas"=>string(pkgversion(InnerBLAS)),
    "project"=>something(project,""), "cpu"=>Sys.CPU_NAME,
    "julia_cpu_target"=>get(ENV,"JULIA_CPU_TARGET",""),
    "jit_cpu_target"=>unsafe_string(options.cpu_target),
    "check_bounds"=>Int(options.check_bounds), "opt_level"=>Int(options.opt_level),
    "compile_counter_scope"=>"Julia cumulative compilation; not all Enzyme LLVM work",
    "rows"=>records))
