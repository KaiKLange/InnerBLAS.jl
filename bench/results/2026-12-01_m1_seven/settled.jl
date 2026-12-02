# Compile calibration on the caller configuration before collecting the timed pair.
driver = abspath(popfirst!(ARGS))
family_name, input_seed, output = ARGS
fixtures_file = joinpath(@__DIR__,"refinement_cases.jl")
refinement = family_name in ("qr_refine","tri_refine")
ARGS[1] = first(split(family_name,'_'))
ARGS[3] = "check"
include(driver)
ARGS[1], ARGS[3] = family_name, output
refinement && include(fixtures_file)
GC.gc()
H.calibrate(; callers=collect(1:Threads.nthreads()))
GC.gc()
main(Symbol(family_name),parse(Int,input_seed),output)
record = TOML.parsefile(output)
record["preliminary_full_calibration"] = true
record["warmup_script_sha256"] = H.file_hash(@__FILE__)
refinement && (record["case_script_sha256"] = H.file_hash(fixtures_file))
open(io -> TOML.print(io,record),output,"w")
