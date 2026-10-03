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
valid: bounds checking forced on, which disables `@inbounds` (as under
`Pkg.test` on Julia 1.12 and in CI, and under `--check-bounds=yes`), or
flush-to-zero or a rounding mode other than round-to-nearest on the calling
thread or on any thread of the default pool.
"""
function check_measurement_settings()
    Base.JLOptions().check_bounds == 1 &&
        error("measurements must not run with --check-bounds=yes")
    ok = zeros(Bool, Threads.nthreads())
    Threads.@threads :static for i in 1:Threads.nthreads()
        ok[i] = default_fp_environment()
    end
    (all(ok) && default_fp_environment()) ||
        error("measurements require gradual underflow and round-to-nearest on every thread")
    return nothing
end

default_fp_environment() =
    !get_zero_subnormals() && rounding(Float64) == RoundNearest &&
    rounding(Float32) == RoundNearest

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

The Julia command-line options that change code generation or threading.
"""
function julia_settings()
    opts = Base.JLOptions()
    check_bounds = ("default", "yes", "no")[opts.check_bounds + 1]
    cpu_target = opts.cpu_target == C_NULL ? "native" : unsafe_string(opts.cpu_target)
    return Dict("check_bounds" => check_bounds, "opt_level" => Int(opts.opt_level),
                "cpu_target" => cpu_target, "threads" => Threads.nthreads())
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
                       extra::AbstractDict=Dict{String,Any}())
    src = git_state()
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
