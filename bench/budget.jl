# The specialization budget (doc/design.md, section 2): the time to
# precompile InnerBLAS, the size of the compiled package image, the time to
# load it, the first and second calls in a selected workload, and the retained
# package methods and external specializations involving package types.
# Each quantity is measured in fresh Julia processes, with the
# package precompiled into a temporary depot, so the user's compile cache is
# not changed. Writes a record with suite `budget` and one row per quantity.
#
# Usage: julia --project=bench bench/budget.jl [--repeats=3] [--image-threads=1]
#                 [--eltypes=Float64,ComplexF64] [--kernels=regex] [--out=dir]
#                 [--max-image-mib=0] [--max-precompile-seconds=0]
#                 [--max-load-seconds=0] [--max-first-call-seconds=0]
#
# A positive `--max-*` value is a limit that fails the run when exceeded; zero
# disables it (bench/README.md, section 2.7).
#
# The image requests `--image-threads` partitions (`JULIA_IMAGE_THREADS`,
# bench/README.md, section 1.5), 1 by default. The package sets one image
# thread for its own precompilation (src/precompile.jl), so that the size and
# code of its image do not depend on the number of CPU threads of the machine:
# another request is recorded with the observed count and a warning.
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

# common.jl imports InnerBLAS. A cold parent would build a second image in
# the user's depot before the timed child can select its temporary depot.
include("records.jl")
include("cli.jl")

const DEFAULTS = Dict{String,Any}("repeats" => 3, "image-threads" => 1,
                                  "eltypes" => ["Float32", "Float64", "ComplexF32", "ComplexF64"],
                                  "kernels" => ".*",
                                  "max-image-mib" => 0.0,
                                  "max-precompile-seconds" => 0.0,
                                  "max-load-seconds" => 0.0,
                                  "max-first-call-seconds" => 0.0,
                                  "out" => MEASUREMENT_DIR)

include(joinpath(@__DIR__, "..", "src", "precompile", "workloads.jl"))
include("compilation_probes.jl")
const CALLS = CompilationProbes.budget_probes()
matrix_budget_calls() = CompilationProbes.matrix_budget_calls()

function budget_first_call_code(T, case)
    _, call, setup = case
    return """
    using InnerBLAS, LinearAlgebra, Random, TOML
    Random.seed!(0)
    T = $T
    include($(repr(joinpath(@__DIR__, "compilation_timing.jl"))))
    Base.cumulative_compile_timing(true)
    compilation_stamp() # Compile the clock reader before the measured intervals.
    start = compilation_stamp()
    $setup
    stop = compilation_stamp()
    ts, cs = compilation_seconds(start, stop)
    start = compilation_stamp()
    $call
    stop = compilation_stamp()
    t1, c1 = compilation_seconds(start, stop)
    start = compilation_stamp()
    $call
    stop = compilation_stamp()
    t2, c2 = compilation_seconds(start, stop)
    TOML.print(stdout, Dict("seconds_setup"=>ts, "compile_seconds_setup"=>cs,
        "seconds_first"=>t1, "compile_seconds_first"=>c1,
        "seconds_second"=>t2, "compile_seconds_second"=>c2))
    """
end

# Limits are explicit inputs. Zero disables a limit; no machine-independent
# time threshold is inferred from a record measured on another host.
function budget_violations(rows, opts)
    violations = String[]
    bytes = sum((r["bytes"] for r in rows if r["quantity"] == "image"); init=0)
    limit = opts["max-image-mib"]
    limit > 0 && bytes > limit * 2^20 && push!(violations, "image exceeds $limit MiB")
    for (quantity,key,option) in (("precompile","seconds","max-precompile-seconds"),
                                 ("load","seconds_min","max-load-seconds"),
                                 ("first_call","seconds_first","max-first-call-seconds"))
        limit = opts[option]
        limit == 0 && continue
        for row in rows
            row["quantity"] == quantity || continue
            row[key] > limit || continue
            label = get(row,"kernel",quantity)
            push!(violations,"$label exceeds $option=$limit")
        end
    end
    return violations
end

function budget_calls(opts)
    opts["repeats"] >= 1 || error("--repeats must be at least 1")
    opts["image-threads"] >= 1 || error("--image-threads must be at least 1")
    for key in ("max-image-mib", "max-precompile-seconds", "max-load-seconds",
                "max-first-call-seconds")
        v = opts[key]
        isfinite(v) && v >= 0 || error("--$key must be finite and nonnegative")
    end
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
# user's.) `env` adds environment variables. The code runs from a script
# file: the workload of every element type exceeds the length that the
# operating system accepts for one command-line argument (128 KiB on Linux).
function run_fresh(code::AbstractString, depot::AbstractString, env::Pair...; reuse=false)
    sep = Sys.iswindows() ? ";" : ":"
    return mktempdir() do dir
        script = joinpath(dir, "budget_call.jl")
        write(script, code)
        flags = reuse ? ["--compiled-modules=strict"] : String[]
        cmd = `$(Base.julia_cmd()) --startup-file=no --project=$(@__DIR__) $flags $script`
        strip(read(addenv(cmd, "JULIA_DEPOT_PATH" => join([depot; DEPOT_PATH], sep),
                          env...), String))
    end
end

# Fail if a probe would have to build an image. Its time would include the
# rebuild and its code might differ from the image whose size we report.
probe(code, depot) = run_fresh(code, depot; reuse=true)

function budget_image_info(depot)
    code = """
    include($(repr(joinpath(@__DIR__, "common.jl"))))
    check_measurement_settings()
    cache = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    startswith(realpath(cache), realpath(first(DEPOT_PATH)) * Base.Filesystem.path_separator) ||
        error("budget probe loaded InnerBLAS outside the temporary depot")
    TOML.print(stdout, Dict("image_threads" => image_threads(), "image_target" => image_target(),
                           "precompile_types" => [string(T) for T in InnerBLAS.PRECOMPILE_TYPES]))
    """
    return TOML.parse(probe(code, depot))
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
    check_compiler_settings()
    opts = parse_args(args, String[], DEFAULTS)
    # The children load the tree as it is now; a later edit marks the record
    # disturbed rather than attributing their code to the edited tree.
    source_at_start = git_state()
    repeats = opts["repeats"]
    image_threads = opts["image-threads"]
    calls = budget_calls(opts)
    eltypes = opts["eltypes"]
    rows = Dict{String,Any}[]
    image = mktempdir() do depot
        precompile = parse(Float64, run_fresh(
            "t = @elapsed Base.compilecache(Base.identify_package(\"InnerBLAS\")); " *
            "print(t)",
            depot, "JULIA_IMAGE_THREADS" => string(image_threads)))
        push!(rows, Dict{String,Any}("quantity" => "precompile", "seconds" => precompile))
        println("precompile: $(round(precompile; digits=2)) s")
        info = budget_image_info(depot)
        observed_image_threads = info["image_threads"]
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
        loads = [parse(Float64, probe(
                     "using LinearAlgebra; t = @elapsed (@eval using InnerBLAS); print(t)",
                     depot))
                 for _ in 1:repeats]
        push!(rows, Dict{String,Any}("quantity" => "load", "seconds_min" => minimum(loads),
                                     "seconds_all" => loads))
        println("load: $(round(1e3 * minimum(loads); digits=2)) ms")
        for T in eltypes, case in calls
            name, call, setup = case
            code = budget_first_call_code(T, case)
            timing = TOML.parse(probe(code, depot))
            t1, t2 = timing["seconds_first"], timing["seconds_second"]
            push!(rows, merge(Dict{String,Any}("quantity" => "first_call", "kernel" => name,
                "eltype" => T, "phase" => CompilationProbes.probe_phase(name)), timing))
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
        counts = TOML.parse(probe(code, depot))
        push!(rows, merge(Dict{String,Any}("quantity" => "specializations"), counts))
        println("method specializations retained after the calls: ", counts["count"])
        return info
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
    violations = budget_violations(rows, opts)
    header = record_header(; suite="budget", backend="innerblas",
                           backend_version=string(pkgversion_innerblas()),
                           backend_config="",
                           callers=1, t_min=0.0, input_seed=0, order_seed=0,
                           source_state=source_at_start,
                           extra=Dict{String,Any}(source..., image...,
                                                  "power_mode" => power_mode(),
                                                  "machine_settings" => machine_settings(),
                                                  "repeats" => repeats,
                                                  "image_threads_requested" => image_threads,
                                                  "image_threads_verified" => image["image_threads"] == image_threads,
                                                  "image_size_scope" => "regular_files_excluding_debug_bundles_v1",
                                                  "eltypes" => eltypes,
                                                  "first_call_workload" => CompilationWorkloads.CATALOGUE_VERSION * "_probes_v1",
                                                  "budget_pass" => isempty(violations),
                                                  "budget_violations" => violations,
                                                  "budget_limits" => Dict(k=>v for (k,v) in opts if startswith(k,"max-")),
                                                  "first_call_cases" => collect(first.(calls))))
    path = write_record(record_path("budget", "innerblas", 1, header["run_id"];
                                    dir=opts["out"]), header, rows)
    println("record: ", path)
    isempty(violations) || error("Compilation budget exceeded; record: $path; " * join(violations,"; "))
    return path
end

# The version in the package's Project.toml, read without loading InnerBLAS.
pkgversion_innerblas() =
    VersionNumber(TOML.parsefile(joinpath(REPO_ROOT, "Project.toml"))["version"])

abspath(PROGRAM_FILE) == @__FILE__() && main(ARGS)
