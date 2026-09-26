# Shared benchmark settings and measurement records (implementation plan,
# section 1.5 and rule 4). Each TOML record contains run metadata at the top
# level and one `[[rows]]` table per case.

using Dates
using LinearAlgebra
using SHA
using TOML
using UUIDs

const REPO_ROOT = normpath(joinpath(@__DIR__, ".."))
const MEASUREMENT_DIR = joinpath(REPO_ROOT, "doc", "measurements")

"""
    check_measurement_settings()

Raise an error if the process runs with settings under which timings are not
valid: bounds checking forced on (as under `Pkg.test`, which disables
`@inbounds`), or flush-to-zero or a rounding mode other than round-to-nearest on
the calling thread.
"""
function check_measurement_settings()
    Base.JLOptions().check_bounds == 1 &&
        error("measurements must not run with --check-bounds=yes")
    get_zero_subnormals() && error("measurements require gradual underflow")
    rounding(Float64) == RoundNearest || error("measurements require round-to-nearest")
    return nothing
end

"""
    git_state(root = REPO_ROOT) -> (commit, dirty, diff_hash)

Return the commit, whether the tree has uncommitted changes, and a SHA-256
fingerprint of those changes. The fingerprint includes the binary diff from
HEAD and the paths, file types and contents of untracked files. Ignored files
are excluded. A clean tree has an empty fingerprint.
"""
function git_state(root::AbstractString=REPO_ROOT)
    git(args...) = read(`git -C $root $args`, String)
    commit = chomp(git("rev-parse", "HEAD"))
    dirty = !isempty(git("status", "--porcelain", "--untracked-files=all"))
    diff_hash = ""
    if dirty
        changes = IOBuffer()
        write(changes, git("diff", "--binary", "--no-ext-diff", "--no-textconv", "HEAD", "--"), '\0')
        paths = sort!(split(git("ls-files", "--others", "--exclude-standard", "-z"), '\0'; keepempty=false))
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
    record_header(; suite, backend, backend_version, callers, t_min, input_seed,
                  order_seed, compare_id = "", pass = 1, position = 1,
                  calibration_before = Dict(), calibration_after = Dict()) -> Dict

The top-level fields of a measurement record: run identity, machine, source,
dependencies, settings and seeds.
"""
function record_header(; suite::AbstractString, backend::AbstractString,
                       backend_version::AbstractString, callers::Integer, t_min::Real,
                       input_seed::Integer, order_seed::Integer,
                       compare_id::AbstractString="", pass::Integer=1, position::Integer=1,
                       calibration_before::AbstractDict=Dict{String,Any}(),
                       calibration_after::AbstractDict=Dict{String,Any}())
    src = git_state()
    return Dict{String,Any}(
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
        "backend_config" => string(BLAS.get_config()),
        "backend_threads" => BLAS.get_num_threads(),
        "settings" => julia_settings(),
        "callers" => callers,
        "t_min" => t_min,
        "input_seed" => input_seed,
        "order_seed" => order_seed,
    )
end

"""
    record_path(suite, cpu = Sys.CPU_NAME, date = today()) -> String

The path `doc/measurements/<suite>_<cpu>_<yyyymmdd>.toml`.
"""
function record_path(suite::AbstractString, cpu::AbstractString=Sys.CPU_NAME,
                     date::Date=today())
    return joinpath(MEASUREMENT_DIR, "$(suite)_$(cpu)_$(Dates.format(date, "yyyymmdd")).toml")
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
