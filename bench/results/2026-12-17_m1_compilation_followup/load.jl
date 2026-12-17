# Capture the load separately from first use. Read RSS with the same command
# before and after, outside the timed region. macOS ps reports KiB.
using LinearAlgebra, Random, SHA, TOML
include(joinpath(pwd(), "bench", "compilation_timing.jl"))
BLAS.set_num_threads(1)
Base.cumulative_compile_timing(true)
rss() = 1024 * parse(Int, strip(read(`ps -p $(getpid()) -o rss=`, String)))
compilation_stamp()
rss()
Sys.maxrss()
before = rss()
start = compilation_stamp()
using InnerBLAS
load_time = compilation_seconds(start, compilation_stamp())
peak = Sys.maxrss()
after = rss()
include(joinpath(pwd(), "bench", "common.jl"))
check_measurement_settings()
cache = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
lib = Base.ocachefile_from_cachefile(cache)
@assert startswith(realpath(lib), realpath(first(DEPOT_PATH)) * "/")
@assert image_threads() == 1 && image_target() == Sys.CPU_NAME == "apple-m1"
@assert Set(InnerBLAS.PRECOMPILE_TYPES) == Set((Float32, Float64, ComplexF32, ComplexF64))
TOML.print(stdout, Dict("load"=>collect(load_time), "load_peak"=>Int(peak),
    "rss_before"=>before, "rss_after"=>after, "library"=>filesize(lib),
    "metadata"=>filesize(cache), "image_sha256"=>bytes2hex(open(sha256, lib))))
