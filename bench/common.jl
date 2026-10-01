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

"""
    parse_args(args, positional::Vector{String}, defaults::Dict) -> Dict{String,Any}

Parse command-line arguments: the positional arguments named in `positional`,
in order, and options `--key=value` or `--flag`, whose keys must appear in
`defaults`. A value is converted to the type of its default; a flag sets a
`Bool` default to true. Raise an error for an unknown option or a missing
positional argument.
"""
function parse_args(args::AbstractVector{<:AbstractString}, positional::Vector{String},
                    defaults::AbstractDict)
    parsed = Dict{String,Any}(defaults)
    values = String[]
    for a in args
        if startswith(a, "--")
            key, value = occursin('=', a) ? split(a[3:end], '='; limit=2) :
                         (a[3:end], nothing)
            haskey(defaults, key) || error("unknown option --$key; known: " *
                                           join(sort!(collect(keys(defaults))), ", "))
            d = defaults[key]
            parsed[key] = if value === nothing
                d isa Bool || error("option --$key needs a value")
                true
            elseif d isa Bool
                parse(Bool, value)
            elseif d isa Integer
                parse(Int, value)
            elseif d isa AbstractFloat
                parse(Float64, value)
            elseif d isa AbstractVector
                String.(split(value, ','; keepempty=false))
            else
                String(value)
            end
        else
            push!(values, a)
        end
    end
    length(values) == length(positional) ||
        error("expected arguments: $(join(positional, " ")); got $(length(values))")
    for (name, value) in zip(positional, values)
        parsed[name] = String(value)
    end
    return parsed
end

"""
    cache_levels() -> Vector{Dict{String,Any}}

The data caches reported by the operating system: one entry per level with
`name` (`"L1"`, `"L2"`, ...),
`bytes` and `shared_by`, the number of cores that share it. Logical
processors of one core (SMT siblings) count once: the callers of a
concurrent run use one core each, so a per-core L1 or L2 is not divided
among them. On macOS the values of the performance cores (`hw.perflevel0`)
are used; on Linux those of CPU 0. The process is not pinned to either core
class. An empty result means that the sizes are unknown.
"""
function cache_levels()
    levels = Dict{String,Any}[]
    if Sys.isapple()
        l1 = sysctl_int("hw.perflevel0.l1dcachesize")
        l2 = sysctl_int("hw.perflevel0.l2cachesize")
        per_l2 = sysctl_int("hw.perflevel0.cpusperl2")
        l1 === nothing || push!(levels, Dict{String,Any}("name" => "L1", "bytes" => l1,
                                                          "shared_by" => 1))
        l2 === nothing ||
            push!(levels, Dict{String,Any}("name" => "L2", "bytes" => l2,
                                           "shared_by" => something(per_l2, 1)))
    elseif Sys.islinux()
        root = "/sys/devices/system/cpu/cpu0/cache"
        isdir(root) || return levels
        for index in sort!(filter(startswith("index"), readdir(root)))
            dir = joinpath(root, index)
            kind = strip(read(joinpath(dir, "type"), String))
            kind in ("Data", "Unified") || continue
            level = parse(Int, strip(read(joinpath(dir, "level"), String)))
            bytes = parse_size(strip(read(joinpath(dir, "size"), String)))
            list = strip(read(joinpath(dir, "shared_cpu_list"), String))
            shared = cores_in_cpu_list(list)
            push!(levels, Dict{String,Any}("name" => "L$level", "bytes" => bytes,
                                           "shared_by" => shared))
        end
    end
    return levels
end

"""
    cache_line_bytes() -> Int

The cache line size reported by the operating system, or 64 if unknown.
"""
function cache_line_bytes()
    if Sys.isapple()
        return something(sysctl_int("hw.cachelinesize"), 64)
    end
    path = "/sys/devices/system/cpu/cpu0/cache/index0/coherency_line_size"
    return isfile(path) ? parse(Int, strip(read(path, String))) : 64
end

function sysctl_int(name::AbstractString)
    out = try
        read(pipeline(`sysctl -n $name`; stderr=devnull), String)
    catch
        return nothing
    end
    value = tryparse(Int, strip(out))
    return value
end

# "48K", "1280K", "30M" or a plain number of bytes.
function parse_size(s::AbstractString)
    factor = endswith(s, "K") ? 1024 : endswith(s, "M") ? 1024^2 :
             endswith(s, "G") ? 1024^3 : 1
    digits = factor == 1 ? s : s[1:end-1]
    return parse(Int, digits) * factor
end

# The CPUs of a list such as "0-3,8-11", and their number.
function cpu_list(s::AbstractString)
    cpus = Int[]
    for part in split(s, ','; keepempty=false)
        if occursin('-', part)
            a, b = parse.(Int, split(part, '-'))
            append!(cpus, a:b)
        else
            push!(cpus, parse(Int, part))
        end
    end
    return cpus
end
cpu_list_length(s::AbstractString) = length(cpu_list(s))

"""
    cores_in_cpu_list(s; root = "/sys/devices/system/cpu") -> Int

The number of distinct cores among the logical CPUs of the Linux CPU list
`s`, from `cpuN/topology/core_id` and `physical_package_id` under `root`. A
CPU without topology files counts as a core of its own.
"""
function cores_in_cpu_list(s::AbstractString;
                           root::AbstractString="/sys/devices/system/cpu")
    keys = map(cpu_list(s)) do c
        dir = joinpath(root, "cpu$c", "topology")
        files = (joinpath(dir, "physical_package_id"), joinpath(dir, "core_id"))
        all(isfile, files) || return (-1, c)
        return Tuple(parse(Int, strip(read(f, String))) for f in files)
    end
    return length(unique(keys))
end

"""
    power_mode() -> String

The power setting that limits the clock: `"low power"` or `"normal"` from
`pmset` on macOS, the frequency governor of CPU 0 on Linux, or `"unknown"`. A
calibration in a low-power mode does not represent the machine and does not
support a performance claim.
"""
function power_mode()
    if Sys.isapple()
        out = try
            read(pipeline(`pmset -g`; stderr=devnull), String)
        catch
            return "unknown"
        end
        m = match(r"lowpowermode\s+(\d)", out)
        m === nothing && return "unknown"
        return m.captures[1] == "1" ? "low power" : "normal"
    end
    path = "/sys/devices/system/cpu/cpu0/cpufreq/scaling_governor"
    return isfile(path) ? "governor " * strip(read(path, String)) : "unknown"
end

"""
    machine_settings() -> Dict

The Linux settings besides the governor that change measured speeds, each
`"unknown"` where the system does not report it: `turbo`, `"on"` or `"off"`,
from `intel_pstate/no_turbo` or `cpufreq/boost`; `uncore_khz`, the lower and
upper limit of the clock of the L3 cache and the on-chip network of each die
from `intel_uncore_frequency`, such as `"2400000-2400000"`; and
`transparent_hugepage`, the selected mode. A quiet measurement on x86 fixes
all three (implementation plan, section 1.2).
"""
function machine_settings()
    function setting(path)
        isfile(path) || return ""
        return try
            strip(read(path, String))
        catch
            ""
        end
    end
    cpu = "/sys/devices/system/cpu"
    no_turbo = setting("$cpu/intel_pstate/no_turbo")
    boost = setting("$cpu/cpufreq/boost")
    turbo = no_turbo != "" ? (no_turbo == "1" ? "off" : "on") :
            boost != "" ? (boost == "1" ? "on" : "off") : "unknown"
    uncore = String[]
    dir = "$cpu/intel_uncore_frequency"
    if isdir(dir)
        for die in sort!(readdir(dir))
            lo = setting(joinpath(dir, die, "min_freq_khz"))
            hi = setting(joinpath(dir, die, "max_freq_khz"))
            (lo == "" || hi == "") || push!(uncore, "$lo-$hi")
        end
    end
    m = match(r"\[(\w+)\]", setting("/sys/kernel/mm/transparent_hugepage/enabled"))
    return Dict{String,Any}("turbo" => turbo,
                            "uncore_khz" =>
                                isempty(uncore) ? "unknown" : join(uncore, ", "),
                            "transparent_hugepage" =>
                                m === nothing ? "unknown" : m.captures[1])
end

"""
    SpinBarrier(n)

A reusable barrier for `n` tasks on distinct threads, which spin while they
wait, so that a round starts on every thread within a short time. The spin
loop reaches a garbage-collector safepoint in every iteration; without one, a
waiting thread would block a collection that another thread has started, and
both would wait forever.
"""
mutable struct SpinBarrier
    const n::Int
    @atomic count::Int
    @atomic generation::Int
    @atomic failed::Bool
end
function SpinBarrier(n::Integer)
    n >= 1 || throw(ArgumentError("a barrier needs at least one caller"))
    return SpinBarrier(n, 0, 0, false)
end

# Release waiting callers when another caller fails before reaching the barrier.
abort_barrier!(bar::SpinBarrier) = (@atomic bar.failed = true; nothing)

function wait_barrier(bar::SpinBarrier)
    (@atomic bar.failed) && error("another caller failed during the concurrent measurement")
    gen = @atomic bar.generation
    if (@atomic bar.count += 1) == bar.n
        @atomic bar.count = 0
        @atomic bar.generation += 1
    else
        while (@atomic bar.generation) == gen
            (@atomic bar.failed) &&
                error("another caller failed during the concurrent measurement")
            ccall(:jl_cpu_pause, Cvoid, ())
            GC.safepoint()
        end
    end
    return nothing
end
