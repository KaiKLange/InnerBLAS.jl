# The specialization budget (implementation plan, section 3.2): the time to
# precompile InnerBLAS, the size of the compiled package image, the time to
# load it, the time of the first and second call of each kernel for each BLAS
# element type, and the number of method specializations that these calls
# retain. Each quantity is measured in fresh Julia processes, with the
# package precompiled into a temporary depot, so the user's compile cache is
# not changed. Writes a record with suite `budget` and one row per quantity.
#
# Usage: julia --project=bench bench/budget.jl [--repeats=3] [--image-threads=1]
#                                              [--out=dir]
#
# The image is compiled in `--image-threads` partitions (`JULIA_IMAGE_THREADS`,
# section 1.5 of the plan), 1 by default, so that its size and code do not
# depend on the number of CPU threads of the machine; a default precompilation
# uses half of them.
#
# Repeat the measurement after a change that adds many specializations, so its
# compilation and image-size costs are recorded. The first call includes
# the compilation of the kernel's specializations; the second call is made
# from global scope, so it measures dynamic dispatch more than the kernel. The
# times scale with the clock: a record made in a low-power mode, which the
# header states, understates the machine.

include("common.jl")

const DEFAULTS = Dict{String,Any}("repeats" => 3, "image-threads" => 1,
                                  "out" => MEASUREMENT_DIR)

const ELTYPE_NAMES = ("Float32", "Float64", "ComplexF32", "ComplexF64")

# The first calls: a name and the call on the operands of `SETUP`.
const CALLS = (("dotc", "InnerBLAS.dotc(x, y)"), ("dotu", "InnerBLAS.dotu(x, y)"),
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

# The output of `code` run in a fresh process of the benchmark environment,
# whose committed manifest records the version of every dependency, with
# `depot` in front of this process's depots, so that InnerBLAS is compiled
# there and its dependencies are found where they are installed. (A trailing
# separator in JULIA_DEPOT_PATH would add only the bundled depots, not the
# user's.) `env` adds environment variables.
function run_fresh(code::AbstractString, depot::AbstractString, env::Pair...)
    cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(@__DIR__) -e $code`
    sep = Sys.iswindows() ? ";" : ":"
    return strip(read(addenv(cmd, "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], sep),
                             env...), String))
end

# The compiled files of InnerBLAS in `depot`, by extension, in bytes.
function image_bytes(depot::AbstractString)
    dir = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
    sizes = Dict{String,Int}()
    for f in readdir(dir; join=true)
        ext = splitext(f)[2]
        sizes[ext] = get(sizes, ext, 0) + filesize(f)
    end
    return sizes
end

function main(args)
    check_measurement_settings()
    opts = parse_args(args, String[], DEFAULTS)
    repeats = opts["repeats"]
    image_threads = opts["image-threads"]
    image_threads >= 1 || error("--image-threads must be at least 1")
    rows = Dict{String,Any}[]
    mktempdir() do depot
        precompile = parse(Float64, run_fresh(
            "t = @elapsed Base.compilecache(Base.identify_package(\"InnerBLAS\")); " *
            "print(t)",
            depot, "JULIA_IMAGE_THREADS" => string(image_threads)))
        push!(rows, Dict{String,Any}("quantity" => "precompile", "seconds" => precompile))
        println("precompile: $(round(precompile; digits=2)) s")
        for (ext, bytes) in image_bytes(depot)
            push!(rows, Dict{String,Any}("quantity" => "image", "file_type" => ext,
                                         "bytes" => bytes))
            println("image $ext: $bytes bytes")
        end
        loads = [parse(Float64, run_fresh(
                     "using LinearAlgebra; t = @elapsed (@eval using InnerBLAS); print(t)",
                     depot))
                 for _ in 1:repeats]
        push!(rows, Dict{String,Any}("quantity" => "load", "seconds_min" => minimum(loads),
                                     "seconds_all" => loads))
        println("load: $(round(1e3 * minimum(loads); digits=2)) ms")
        for T in ELTYPE_NAMES, (name, call) in CALLS
            code = "using InnerBLAS, LinearAlgebra; T = $T; $SETUP; " *
                   "t1 = @elapsed $call; t2 = @elapsed $call; print(t1, \" \", t2)"
            t1, t2 = parse.(Float64, split(run_fresh(code, depot)))
            push!(rows, Dict{String,Any}("quantity" => "first_call", "kernel" => name,
                                         "eltype" => T, "seconds_first" => t1,
                                         "seconds_second" => t2))
            println(rpad("first call $name, $T:", 40), round(1e3 * t1; digits=2),
                    " ms, then ", round(1e6 * t2; digits=2), " µs")
        end
        # Retained method specializations after the calls for all element
        # types. This includes inferred instances without emitted native code.
        calls = join(["let T = $T; $SETUP; $call; end" for T in ELTYPE_NAMES
                      for (_, call) in CALLS], "; ")
        code = "using InnerBLAS, LinearAlgebra; $calls; let n = 0; " *
               "for name in names(InnerBLAS; all=true); " *
               "f = getfield(InnerBLAS, name); f isa Function || continue; " *
               "for m in methods(f); m.module === InnerBLAS || continue; " *
               "n += count(_ -> true, Base.specializations(m)); end; end; print(n); end"
        n = parse(Int, run_fresh(code, depot))
        push!(rows, Dict{String,Any}("quantity" => "specializations", "count" => n))
        println("method specializations retained after the calls: $n")
    end
    header = record_header(; suite="budget", backend="innerblas",
                           backend_version=string(pkgversion_innerblas()),
                           backend_config="",
                           callers=1, t_min=0.0, input_seed=0, order_seed=0,
                           extra=Dict{String,Any}("power_mode" => power_mode(),
                                                  "repeats" => repeats,
                                                  "image_threads" => image_threads))
    path = write_record(record_path("budget", "innerblas", 1, header["run_id"];
                                    dir=opts["out"]), header, rows)
    println("record: ", path)
    return path
end

# The version in the package's Project.toml, read without loading InnerBLAS.
pkgversion_innerblas() =
    VersionNumber(TOML.parsefile(joinpath(REPO_ROOT, "Project.toml"))["version"])

main(ARGS)
