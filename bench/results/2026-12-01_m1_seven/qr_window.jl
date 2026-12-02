# Scan consecutive reflector counts in both layouts across the observed crossover.
driver = abspath(popfirst!(ARGS))
family, seed, output = ARGS
@assert family == "qr_window"
ARGS[1], ARGS[3] = "qr", "check"
include(driver)
grid(f::Symbol) = f === :qr_window ?
    [(Float64, m, n, pad) for k in 69:164 for (m,n) in ((k,k),(3k÷2,k),(k,3k÷2))
     for pad in (0,3)] : invoke(grid,Tuple{Any},f)
fixture(::Val{:qr_window},args...) = fixture(Val(:qr),args...)
H.calibrate()
GC.gc()
main(:qr_window,parse(Int,seed),output)
record = TOML.parsefile(output)
record["preliminary_full_calibration"] = true
record["warmup_script_sha256"] = H.file_hash(@__FILE__)
open(io -> TOML.print(io,record),output,"w")
