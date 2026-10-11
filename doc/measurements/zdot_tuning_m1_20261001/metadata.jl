using InnerBLAS, LinearAlgebra, TOML, Dates
BLAS.set_num_threads(1)
root = normpath(joinpath(@__DIR__, "..", "..", ".."))
record = Dict(
    "commit" => strip(read(`git -C $root rev-parse HEAD`, String)),
    "cpu" => Sys.CPU_NAME,
    "julia" => string(VERSION),
    "cpu_target" => unsafe_string(Base.JLOptions().cpu_target),
    "julia_threads" => Threads.nthreads(),
    "blas_threads" => BLAS.get_num_threads(),
    "blas_config" => sprint(show, BLAS.get_config()),
    "simd" => string(Base.pkgversion(InnerBLAS.SIMD)),
    "recorded_utc" => string(now(UTC)),
    "pinning" => "none",
    "power_mode" => "low power; AC power; unchanged",
    "memory_bytes" => 8589934592,
    "load_during_sweep" => [2.85, 2.25, 2.32],
    "background_activity" => "Desktop active: Chrome renderer about 30% CPU and WindowServer about 26%; one Julia benchmark process",
    "method" => "Original sweep unchanged, minimum over five rounds. Focused repeat retains six rounds in alternating configuration order.",
    "tests" => "not run; original benchmark output comparisons retained",
    "commands" => [
        "julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_skylake-avx512_20261001/sweep.jl innerblas > doc/measurements/zdot_tuning_m1_20261001/innerblas.csv",
        "julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_m1_20261001/repeat.jl innerblas > doc/measurements/zdot_tuning_m1_20261001/repeat.csv",
        "julia --startup-file=no --project=bench -t 1 doc/measurements/zdot_tuning_m1_20261001/loops.jl > doc/measurements/zdot_tuning_m1_20261001/loops.csv",
        "julia --startup-file=no doc/measurements/zdot_tuning_m1_20261001/summarize.jl > doc/measurements/zdot_tuning_m1_20261001/tables.md",
    ])
TOML.print(stdout, record)
