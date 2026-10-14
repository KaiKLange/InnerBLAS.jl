# The specialization budget (implementation plan, section 3.2): the time to
# precompile InnerBLAS, the size of the compiled package image, the time to
# load it, the first and second calls in a selected workload, and the retained
# package methods and external specializations involving package types.
# Each quantity is measured in fresh Julia processes, with the
# package precompiled into a temporary depot, so the user's compile cache is
# not changed. Writes a record with suite `budget` and one row per quantity.
#
# Usage: julia --project=bench bench/budget.jl [--repeats=3] [--image-threads=1]
#                 [--eltypes=Float64,ComplexF64] [--kernels=regex] [--out=dir]
#
# The image requests `--image-threads` partitions (`JULIA_IMAGE_THREADS`,
# section 1.5 of the plan), 1 by default, so that its size and code do not
# depend on the number of CPU threads of the machine; a default precompilation
# uses half of them.
# The loaded image's observed count is recorded separately; 0 means unknown.
# Filters select first calls and the retained-instance workload, not the package
# precompile workload. Case labels distinguish entry forms and algorithms.
#
# Repeat the measurement after a change that adds many specializations, so its
# compilation and image-size costs are recorded. The first call includes
# the compilation of the kernel's specializations; the second call is made
# from global scope, so it measures dynamic dispatch more than the kernel. The
# times scale with the clock: a record made in a low-power mode, which the
# header states, understates the machine.

include("common.jl")

const DEFAULTS = Dict{String,Any}("repeats" => 3, "image-threads" => 1,
                                  "eltypes" => ["Float32", "Float64", "ComplexF32", "ComplexF64"],
                                  "kernels" => ".*",
                                  "out" => MEASUREMENT_DIR)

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

# Preserve the small default workload; added matrix cases use order 64.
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

const CALLS = (map(case -> (case..., SETUP), SMALL_CALLS)..., matrix_budget_calls()...)

function budget_first_call_code(T, case)
    _, call, setup = case
    return "using InnerBLAS, LinearAlgebra, Random; Random.seed!(0); T = $T; $setup; " *
           "t1 = @elapsed $call; t2 = @elapsed $call; print(t1, \" \", t2)"
end

function budget_calls(opts)
    opts["repeats"] >= 1 || error("--repeats must be at least 1")
    opts["image-threads"] >= 1 || error("--image-threads must be at least 1")
    pattern = Regex(opts["kernels"])
    calls = filter(case -> occursin(pattern, first(case)), CALLS)
    isempty(calls) && error("--kernels must match at least one first-call case")
    return calls
end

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

# The regular compiled files of InnerBLAS in `depot`, by extension, in bytes.
# Debug-symbol bundles are directories, not package images; omit them.
function image_bytes(depot::AbstractString)
    dir = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
    sizes = Dict{String,Int}()
    for f in readdir(dir; join=true)
        isfile(f) || continue
        ext = splitext(f)[2]
        sizes[ext] = get(sizes, ext, 0) + filesize(f)
    end
    return sizes
end

# Section sizes reported by the native object tool. They can include zero-fill
# memory and omit file metadata; they are not a decomposition of file bytes or
# a measurement of retained Julia IR.
function parse_image_sections(output::AbstractString, format::Symbol)
    format in (:mach_o, :sysv) || throw(ArgumentError("unknown image section format"))
    sections = Dict{String,Any}[]
    segment = ""
    for line in split(output, '\n')
        if format === :mach_o
            m = match(r"^Segment (\S+):", line)
            if m !== nothing
                segment = m[1]
                continue
            end
            m = match(r"^\s+Section (\S+):\s+(\d+)", line)
            (m === nothing || isempty(segment)) && continue
            name = segment * "/" * m[1]
        else
            m = match(r"^\s*(\S+)\s+(\d+)\s+(\d+)\s*$", line)
            m === nothing && continue
            name = String(m[1])
        end
        bytes = tryparse(Int, m[2])
        bytes === nothing && return Dict{String,Any}[]
        push!(sections, Dict("section" => name, "bytes" => bytes))
    end
    # Repeated names may represent multiple architectures in one tool output.
    length(unique(s["section"] for s in sections)) == length(sections) || empty!(sections)
    return sections
end

function image_sections(depot::AbstractString; find_tool=Sys.which,
                        read_output=cmd -> read(pipeline(cmd; stderr=devnull), String),
                        format::Symbol=Sys.isapple() ? :mach_o : :sysv)
    dir = joinpath(depot, "compiled", "v$(VERSION.major).$(VERSION.minor)", "InnerBLAS")
    tool = find_tool("size")
    records = Dict{String,Any}[]
    for file in sort(readdir(dir; join=true))
        isfile(file) && splitext(file)[2] in (".so", ".dylib", ".dll") || continue
        record = Dict{String,Any}("native_file" => basename(file), "status" => "unknown",
            "format" => string(format), "scope" => "object_tool_section_sizes_v1")
        if tool === nothing
            record["reason"] = "size tool unavailable"
        else
            try
                output = read_output(`$tool $(format === :mach_o ? "-m" : "-A") $file`)
                sections = parse_image_sections(output, format)
                if isempty(sections)
                    record["reason"] = "unrecognized or ambiguous section output"
                else
                    record["status"] = "observed"
                    record["sections"] = sections
                end
            catch err
                err isa InterruptException && rethrow()
                record["reason"] = "size tool failed"
            end
        end
        push!(records, record)
    end
    return records
end

function main(args)
    check_measurement_settings()
    opts = parse_args(args, String[], DEFAULTS)
    # The children load the tree as it is now; a later edit marks the record
    # disturbed rather than attributing their code to the edited tree.
    source_at_start = git_state()
    repeats = opts["repeats"]
    image_threads = opts["image-threads"]
    calls = budget_calls(opts)
    eltypes = opts["eltypes"]
    observed_image_threads = 0
    observed_image_target = "unknown"
    rows = Dict{String,Any}[]
    mktempdir() do depot
        precompile = parse(Float64, run_fresh(
            "t = @elapsed Base.compilecache(Base.identify_package(\"InnerBLAS\")); " *
            "print(t)",
            depot, "JULIA_IMAGE_THREADS" => string(image_threads)))
        push!(rows, Dict{String,Any}("quantity" => "precompile", "seconds" => precompile))
        println("precompile: $(round(precompile; digits=2)) s")
        # Read the loaded image in a child; the parent never loads InnerBLAS.
        threads_line, observed_image_target = split(run_fresh(
            "using InnerBLAS; include($(repr(joinpath(@__DIR__, "common.jl")))); " *
            "print(image_threads(), '\\n', image_target())", depot), '\n'; limit=2)
        observed_image_threads = parse(Int, threads_line)
        observed_image_threads == image_threads ||
            @warn "Image partition count is unknown or differs from the request" requested=image_threads observed=observed_image_threads
        for (ext, bytes) in image_bytes(depot)
            push!(rows, Dict{String,Any}("quantity" => "image", "file_type" => ext,
                                         "bytes" => bytes))
            println("image $ext: $bytes bytes")
        end
        for composition in image_sections(depot)
            push!(rows, merge(Dict{String,Any}("quantity" => "image_sections"), composition))
        end
        loads = [parse(Float64, run_fresh(
                     "using LinearAlgebra; t = @elapsed (@eval using InnerBLAS); print(t)",
                     depot))
                 for _ in 1:repeats]
        push!(rows, Dict{String,Any}("quantity" => "load", "seconds_min" => minimum(loads),
                                     "seconds_all" => loads))
        println("load: $(round(1e3 * minimum(loads); digits=2)) ms")
        for T in eltypes, case in calls
            name, call, setup = case
            code = budget_first_call_code(T, case)
            t1, t2 = parse.(Float64, split(run_fresh(code, depot)))
            push!(rows, Dict{String,Any}("quantity" => "first_call", "kernel" => name,
                                         "eltype" => T, "seconds_first" => t1,
                                         "seconds_second" => t2))
            println(rpad("first call $name, $T:", 40), round(1e3 * t1; digits=2),
                    " ms, then ", round(1e6 * t2; digits=2), " µs")
        end
        # The total retained after the selected workload includes image-loaded
        # instances, not only new compilation caused by these calls.
        workload = join(["let T = $T; $setup; $call; end" for T in eltypes
                         for (_, call, setup) in calls], "; ")
        code = "using InnerBLAS, LinearAlgebra, Random, TOML; Random.seed!(0); $workload; " *
               "include($(repr(joinpath(@__DIR__, "budget_specializations.jl")))); " *
               "TOML.print(stdout, merge(budget_specialization_counts(InnerBLAS), Dict(\"inferred_code\" => budget_inferred_code(InnerBLAS))))"
        counts = TOML.parse(run_fresh(code, depot))
        push!(rows, merge(Dict{String,Any}("quantity" => "specializations"), counts))
        println("method specializations retained after the calls: ", counts["count"])
    end
    source = Dict{String,Any}()
    try
        source_at_end = git_state()
        source["source_changed"] = source_at_end != source_at_start
        source["source_end_commit"] = source_at_end.commit
        source["source_end_diff_hash"] = source_at_end.diff_hash
        source["disturbed"] = source["source_changed"]
    catch err
        err isa InterruptException && rethrow()
        source["source_check_error"] = join(split(sprint(showerror, err)), " ")
        source["disturbed"] = true
    end
    header = record_header(; suite="budget", backend="innerblas",
                           backend_version=string(pkgversion_innerblas()),
                           backend_config="",
                           callers=1, t_min=0.0, input_seed=0, order_seed=0,
                           source_state=source_at_start,
                           extra=Dict{String,Any}(source...,
                                                  "image_target" => String(observed_image_target),
                                                  "power_mode" => power_mode(),
                                                  "machine_settings" => machine_settings(),
                                                  "repeats" => repeats,
                                                  "image_threads_requested" => image_threads,
                                                  "image_threads" => observed_image_threads,
                                                  "image_threads_verified" => observed_image_threads > 0 && observed_image_threads == image_threads,
                                                  "image_size_scope" => "regular_files_excluding_debug_bundles_v1",
                                                  "eltypes" => eltypes,
                                                  "first_call_workload" => "default8_matrix64_v2",
                                                  "first_call_cases" => collect(first.(calls))))
    path = write_record(record_path("budget", "innerblas", 1, header["run_id"];
                                    dir=opts["out"]), header, rows)
    println("record: ", path)
    return path
end

# The version in the package's Project.toml, read without loading InnerBLAS.
pkgversion_innerblas() =
    VersionNumber(TOML.parsefile(joinpath(REPO_ROOT, "Project.toml"))["version"])

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
