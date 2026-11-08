# Measurement records: the settings check, the Git and Julia state of a run,
# the record header, its path and the TOML writer.

const REPO_ROOT = normpath(joinpath(@__DIR__, ".."))
const MEASUREMENT_DIR = joinpath(REPO_ROOT, "doc", "measurements")

# Directories of generated output, relative to the repository root, that the
# source fingerprint excludes.
const GENERATED_DIRS = ("doc/measurements",)

"""
    check_measurement_settings()

Raise an error if the process runs with settings under which timings are not
valid: coverage or allocation instrumentation, disabled inlining or
compilation, optimization below `-O2`, bounds checking forced on, which
disables `@inbounds` (as in CI and under `--check-bounds=yes`), or
flush-to-zero or a rounding mode other than round-to-nearest on the calling
thread or on any thread of the default pool.
"""
function check_measurement_settings()
    opts = Base.JLOptions()
    (opts.code_coverage == 0 && opts.malloc_log == 0 && opts.can_inline == 1 &&
     opts.compile_enabled in (1, 2) && opts.opt_level >= 2) ||
        error("measurements require optimized native code, inlining, and no coverage or allocation instrumentation")
    opts.check_bounds == 1 &&
        error("measurements must not run with --check-bounds=yes")
    InnerBLAS.check_environment(threads=true)
    return nothing
end

"""
    git_state(root = REPO_ROOT; exclude = GENERATED_DIRS) -> (commit, dirty, diff_hash)

Return the commit, whether the tree has uncommitted changes, and a SHA-256
fingerprint of those changes. The fingerprint includes the binary diff from
HEAD and the paths, file types and contents of untracked files. Ignored files
are excluded, and so are the directories in `exclude`, relative to `root`,
which hold generated output such as measurement records: writing a record
must not change the identity of the source that produced it. A clean tree
has an empty fingerprint.
"""
function git_state(root::AbstractString=REPO_ROOT; exclude=GENERATED_DIRS)
    git(args...) = read(`git -C $root $args`, String)
    # Pathspecs: the whole tree except the excluded directories.
    spec = ["."; [":(exclude)$d" for d in exclude]]
    commit = chomp(git("rev-parse", "HEAD"))
    dirty = !isempty(git("status", "--porcelain", "--untracked-files=all", "--", spec...))
    diff_hash = ""
    if dirty
        changes = IOBuffer()
        write(changes, git("diff", "--binary", "--no-ext-diff", "--no-textconv", "HEAD",
                           "--", spec...), '\0')
        paths = sort!(split(git("ls-files", "--others", "--exclude-standard", "-z", "--",
                                spec...), '\0'; keepempty=false))
        for path in paths
            fullpath = joinpath(root, path)
            kind, digest = if islink(fullpath)
                ("symlink", bytes2hex(sha256(readlink(fullpath))))
            else
                ("file", bytes2hex(open(sha256, fullpath)))
            end
            write(changes, path, '\0', kind, '\0', digest, '\0')
        end
        diff_hash = bytes2hex(sha256(take!(changes)))
    end
    return (; commit, dirty, diff_hash)
end

"""
    file_hash(path) -> String

The SHA-256 of the file at `path`, or an empty string if it does not exist.
"""
file_hash(path::AbstractString) = isfile(path) ? bytes2hex(open(sha256, path)) : ""

"""
    julia_settings() -> Dict

The Julia command-line options that change code generation or threading, and
whether a startup file ran, which can load packages that change the methods
the measurement calls; and the environment variables `JULIA_CPU_TARGET`,
`JULIA_LLVM_ARGS` (such as the branch alignment
`-x86-branches-within-32B-boundaries`) and `JULIA_IMAGE_THREADS` of the
process. The package image is not keyed on `JULIA_LLVM_ARGS`: a run with
other LLVM options needs its own depot (`JULIA_DEPOT_PATH`), or it loads an
image compiled without them.
"""
function julia_settings()
    opts = Base.JLOptions()
    check_bounds = ("default", "yes", "no")[opts.check_bounds + 1]
    cpu_target = opts.cpu_target == C_NULL ? "native" : unsafe_string(opts.cpu_target)
    return Dict("check_bounds" => check_bounds, "opt_level" => Int(opts.opt_level),
                "cpu_target" => cpu_target, "threads" => Threads.nthreads(),
                "interactive_threads" => Threads.nthreads(:interactive),
                "startup_file" => opts.startupfile != 2,
                "julia_cpu_target" => get(ENV, "JULIA_CPU_TARGET", ""),
                "julia_llvm_args" => get(ENV, "JULIA_LLVM_ARGS", ""),
                "julia_image_threads" => get(ENV, "JULIA_IMAGE_THREADS", ""),
                "coverage" => Int(opts.code_coverage), "allocation_tracking" => Int(opts.malloc_log),
                "inlining" => Int(opts.can_inline), "compile" => Int(opts.compile_enabled))
end

"""
    image_target() -> String

Target names available in the loaded InnerBLAS package image, or `"unknown"`
when no readable image header exists. A multi-target image lists candidates;
these names do not identify which candidate the loader selected.
"""
function image_target()
    id = Base.identify_package("InnerBLAS")
    (id === nothing || !haskey(Base.pkgorigins, id)) && return "unknown"
    path = Base.pkgorigins[id].cachepath
    path === nothing && return "unknown"
    try
        targets = Base.parse_image_targets(Base.parse_cache_header(path)[6])
        return join((t.name for t in targets), ", ")
    catch err
        err isa InterruptException && rethrow()
        return "unknown"
    end
end

"""
    image_threads() -> Int

The number of partitions of the package image of InnerBLAS loaded in this
process, read from the header that Julia writes into the image: the number of
threads that compiled it, `JULIA_IMAGE_THREADS` if set and otherwise half the
CPU threads available to the compiling process. Julia optimizes each partition
on its own, and a function or a constant of another partition is an external
declaration to it. Partition count can therefore change generated code and
instruction placement without changing the arithmetic. Return 0 if InnerBLAS is not
loaded from a package image or the header cannot be read; reading it requires
`nm`.
"""
function image_threads()
    id = Base.identify_package("InnerBLAS")
    (id === nothing || !haskey(Base.pkgorigins, id)) && return 0
    cache = Base.pkgorigins[id].cachepath
    cache === nothing && return 0
    image = Base.ocachefile_from_cachefile(cache)
    Libdl = Base.Libc.Libdl
    try
        handle = Libdl.dlopen(image, Libdl.RTLD_NOLOAD; throw_error=false)
        handle === nothing && return 0
        # Addresses in the file; on macOS the symbols have a leading underscore.
        addresses = Dict{String,UInt}()
        for line in eachline(`nm $image`)
            fields = split(line)
            length(fields) == 3 || continue
            name = lstrip(fields[3], '_')
            name in ("jl_image_pointers", "jl_image_header") &&
                (addresses[name] = parse(UInt, fields[1]; base=16))
        end
        length(addresses) == 2 || return 0
        base = UInt(Libdl.dlsym(handle, :jl_image_pointers)) - addresses["jl_image_pointers"]
        # The header: version, threads, and the numbers of functions and globals.
        version, threads = unsafe_load(Ptr{NTuple{4,UInt32}}(base +
                                                              addresses["jl_image_header"]))
        return version == 1 ? Int(threads) : 0
    catch
        return 0
    end
end

"""
    record_header(; suite, backend, backend_version, backend_config, callers, t_min,
                  input_seed, order_seed, compare_id = "", pass = 1, position = 1,
                  calibration_before = Dict(), calibration_after = Dict(),
                  extra = Dict()) -> Dict

The top-level fields of a measurement record: run identity, machine, source,
dependencies, settings and seeds. `extra` adds run-specific fields, such as the
calibration drift.
"""
function record_header(; suite::AbstractString, backend::AbstractString,
                       backend_version::AbstractString, backend_config::AbstractString,
                       callers::Integer, t_min::Real, input_seed::Integer,
                       order_seed::Integer, compare_id::AbstractString="",
                       pass::Integer=1, position::Integer=1,
                       calibration_before::AbstractDict=Dict{String,Any}(),
                       calibration_after::AbstractDict=Dict{String,Any}(),
                       extra::AbstractDict=Dict{String,Any}(),
                       source_state=git_state())
    src = source_state
    header = Dict{String,Any}(
        "suite" => suite,
        "run_id" => string(uuid4()),
        "compare_id" => compare_id,
        "pass" => pass,
        "position" => position,
        "date" => string(now(UTC)),
        "cpu" => Sys.CPU_NAME,
        "arch" => string(Sys.ARCH),
        "os" => string(Sys.KERNEL),
        "machine_identity" => machine_identity(),
        "calibration_before" => calibration_before,
        "calibration_after" => calibration_after,
        "innerblas_commit" => src.commit,
        "innerblas_dirty" => src.dirty,
        "innerblas_diff_hash" => src.diff_hash,
        "julia" => string(VERSION),
        "julia_commit" => Base.GIT_VERSION_INFO.commit,
        "manifest_hash" => file_hash(joinpath(@__DIR__, "Manifest.toml")),
        "backend" => backend,
        "backend_version" => backend_version,
        "backend_config" => backend_config,
        "backend_threads" => BLAS.get_num_threads(),
        "settings" => julia_settings(),
        "image_threads" => image_threads(),
        "image_target" => image_target(),
        "callers" => callers,
        "t_min" => t_min,
        "input_seed" => input_seed,
        "order_seed" => order_seed,
        "bigfloat_precision" => precision(BigFloat),
    )
    return merge(header, extra)
end

"""
    record_path(suite, backend, callers, run_id; dir = MEASUREMENT_DIR,
                cpu = Sys.CPU_NAME, date = today()) -> String

The path `<dir>/<suite>_<cpu>_<yyyymmdd>_<backend>_c<callers>_<id>.toml`, where
`<id>` is the first eight characters of the run identifier, so that the
records of one day, one backend and one caller count do not collide.
"""
function record_path(suite::AbstractString, backend::AbstractString, callers::Integer,
                     run_id::AbstractString; dir::AbstractString=MEASUREMENT_DIR,
                     cpu::AbstractString=Sys.CPU_NAME, date::Date=today())
    day = Dates.format(date, "yyyymmdd")
    name = "$(suite)_$(cpu)_$(day)_$(backend)_c$(callers)_$(first(run_id, 8)).toml"
    return joinpath(dir, name)
end

"""
    write_record(path, header, rows)

Write a record: the fields of `header` at the top level and one `[[rows]]`
table per element of `rows`. Refuses to overwrite an existing file.
"""
function write_record(path::AbstractString, header::AbstractDict,
                      rows::AbstractVector{<:AbstractDict})
    ispath(path) && error("record $path exists; records are never overwritten")
    mkpath(dirname(path))
    record = Dict{String,Any}(header)
    record["rows"] = collect(rows)
    open(io -> TOML.print(io, record; sorted=true), path, "w")
    return path
end
