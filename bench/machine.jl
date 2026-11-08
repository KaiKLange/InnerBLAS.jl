# Machine inspection: the caches, the CPU list, the power mode and the
# machine settings of a record.

"""
    cache_levels() -> Vector{Dict{String,Any}}

The data caches reported by the operating system: one entry per level with
`name` (`"L1"`, `"L2"`, ...),
`bytes` and `shared_by`, the number of cores that share it. Logical
processors of one core (SMT siblings) count once: the callers of a
concurrent run use one core each, so a per-core L1 or L2 is not divided
among them. On macOS the values of the performance cores (`hw.perflevel0`)
are used; on Linux those of CPU 0. The process is not pinned to either core
class. On Linux without a complete sysfs description the sizes come from
`lscpu -C` (`linux_cache_metadata`). An empty result means that the sizes are
unknown.
"""
function cache_levels()
    Sys.isapple() && return apple_cache_metadata()["levels"]
    Sys.islinux() && return linux_cache_metadata()["levels"]
    return Dict{String,Any}[]
end

"""
    linux_cache_metadata(; root, lscpu) -> Dict

The data caches of CPU 0 with their source: from sysfs under `root` when it
describes every data cache (`"sysfs cpu0/cache"`); otherwise from the table
of `lscpu -C` (`lscpu`, a function that returns its output), each level
shared by the physical cores divided by its number of instances (`"lscpu
-C; sharing from instances and physical cores"`); otherwise empty (`"none"`).
`complete` states whether levels were found.
"""
function linux_cache_metadata(; root::AbstractString="/sys/devices/system/cpu/cpu0/cache",
                              lscpu=() -> read(pipeline(`lscpu -C=NAME,ONE-SIZE,ALL-SIZE,TYPE,LEVEL --bytes`;
                                                        stderr=devnull), String))
    levels = linux_cache_levels(root)
    isempty(levels) || return Dict{String,Any}("levels" => levels, "complete" => true,
                                               "source" => "sysfs cpu0/cache")
    levels = try
        lscpu_cache_levels(lscpu())
    catch err
        err isa InterruptException && rethrow()
        Dict{String,Any}[]
    end
    isempty(levels) || return Dict{String,Any}("levels" => levels, "complete" => true,
        "source" => "lscpu -C; sharing from instances and physical cores")
    return Dict{String,Any}("levels" => levels, "complete" => false, "source" => "none")
end

# The data and unified caches of the table of `lscpu -C` with the columns
# NAME, ONE-SIZE, ALL-SIZE, TYPE and LEVEL in bytes. A level of `i`
# instances is shared by `cores / i` cores, `cores` the physical cores.
function lscpu_cache_levels(table::AbstractString; cores=linux_physical_cores())
    levels = Dict{String,Any}[]
    for line in Iterators.drop(split(table, '\n'; keepempty=false), 1)
        fields = split(line)
        length(fields) == 5 || continue
        fields[4] in ("Data", "Unified") || continue
        one, all, level = parse(Int, fields[2]), parse(Int, fields[3]), parse(Int, fields[5])
        one > 0 || continue
        instances = max(1, all ÷ one)
        shared = cores isa Integer ? max(1, cores ÷ instances) : 1
        push!(levels, Dict{String,Any}("name" => "L$level", "bytes" => one,
                                       "shared_by" => shared))
    end
    sort!(levels; by=l -> l["name"])
    return levels
end

# sysfs may expose only part of a cache description in a container. A partial
# hierarchy cannot support cache-level labels, so report it as unknown.
function linux_cache_levels(root::AbstractString)
    levels = Dict{String,Any}[]
    isdir(root) || return levels
    try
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
    catch err
        err isa InterruptException && rethrow()
        return Dict{String,Any}[]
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
    return sysctl_probe(name).value
end

function sysctl_probe(name::AbstractString)
    diagnostic = IOBuffer()
    out = try
        read(pipeline(`sysctl -n $name`; stderr=diagnostic), String)
    catch err
        err isa InterruptException && rethrow()
        return (; value=nothing, error=String(take!(diagnostic)) * sprint(showerror, err))
    end
    value = tryparse(Int, strip(out))
    return (; value, error=value === nothing ? "not an integer: $(strip(out))" : "")
end

function apple_cache_metadata(; probe=sysctl_probe)
    names = ("hw.perflevel0.l1dcachesize", "hw.perflevel0.l2cachesize",
             "hw.perflevel0.cpusperl2", "hw.cachelinesize")
    values = map(probe, names)
    valid(v) = v.value !== nothing && v.value > 0
    complete = all(valid, values[1:3])
    levels = Dict{String,Any}[]
    if complete
        push!(levels, Dict("name" => "L1", "bytes" => values[1].value, "shared_by" => 1))
        push!(levels, Dict("name" => "L2", "bytes" => values[2].value,
                           "shared_by" => values[3].value))
    end
    return Dict{String,Any}("levels" => levels, "complete" => complete,
        "source" => "sysctl hw.perflevel0; core residency unobserved",
        "cache_line" => valid(values[4]) ? values[4].value : 64,
        "cache_line_known" => valid(values[4]),
        "diagnostics" => Dict(name => v.error for (name, v) in zip(names, values)))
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

The power-mode label: `"low power"` or `"normal"` from `pmset` on macOS,
the frequency governor of CPU 0 on Linux, or `"unknown"`. A Linux governor
name alone does not establish a frequency limit; `power_warnings` interprets
it with the CPU-frequency settings recorded by `machine_settings`.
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
    governor = cpufreq_settings()["scaling_governor"]
    return governor == "unknown" ? "unknown" : "governor " * governor
end

# CPU 0 is a representative policy, not a census of heterogeneous policies.
function cpufreq_settings(root::AbstractString="/sys/devices/system/cpu/cpu0/cpufreq")
    fields = ("scaling_driver", "scaling_governor", "energy_performance_preference",
              "scaling_min_freq", "scaling_max_freq", "cpuinfo_min_freq", "cpuinfo_max_freq")
    return Dict{String,Any}(field => try
        value = strip(read(joinpath(root, field), String))
        isempty(value) ? "unknown" : value
    catch
        "unknown"
    end for field in fields)
end

"""
    power_warnings(mode, settings) -> Vector{String}

Reasons to qualify a performance claim: macOS low-power mode, ACPI powersave,
an energy-biased EPP, or a configured maximum below the reported hardware
maximum. Missing data gives no conclusion. Frequencies are sysfs values in kHz;
a silent result does not establish a quiet machine or absence of throttling.
"""
function power_warnings(mode::AbstractString, settings::AbstractDict)
    reasons = String[]
    mode == "low power" && push!(reasons, "macOS low-power mode is enabled")
    driver = get(settings, "scaling_driver", "unknown")
    governor = get(settings, "scaling_governor", "unknown")
    if driver == "acpi-cpufreq" && governor == "powersave"
        push!(reasons, "acpi-cpufreq uses the powersave governor")
    end
    epp = get(settings, "energy_performance_preference", "unknown")
    epp in ("power", "balance_power") && push!(reasons, "energy preference is $epp")
    limit = tryparse(Int, string(get(settings, "scaling_max_freq", "unknown")))
    maximum = tryparse(Int, string(get(settings, "cpuinfo_max_freq", "unknown")))
    if limit !== nothing && maximum !== nothing && 0 < limit < maximum
        push!(reasons, "CPU 0 maximum frequency is capped at $limit kHz (reported maximum $maximum kHz)")
    end
    return reasons
end

"""
    machine_settings() -> Dict

The Linux CPU-0 frequency driver, governor, energy preference and configured
and hardware min/max frequencies (sysfs kHz strings), plus the settings below,
each
`"unknown"` where the system does not report it: `turbo`, `"on"` or `"off"`,
from `intel_pstate/no_turbo` or `cpufreq/boost`; `uncore_khz`, the lower and
upper limit of the clock of the L3 cache and the on-chip network of each die
from `intel_uncore_frequency`, such as `"2400000-2400000"`; and
`transparent_hugepage`, the selected mode. `bench/README.md`, section 1.2,
lists the conditions for a performance claim; these settings record the state of the
machine under which a measurement ran.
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
    return merge(cpufreq_settings(), Dict{String,Any}("turbo" => turbo,
                            "uncore_khz" =>
                                isempty(uncore) ? "unknown" : join(uncore, ", "),
                            "transparent_hugepage" =>
                                m === nothing ? "unknown" : m.captures[1]))
end

# Missing host metadata must not prevent a measurement record from being saved.
function observed_setting(read_value)
    try
        value = read_value()
        return value === nothing || value == "" ? "unknown" : value
    catch err
        err isa InterruptException && rethrow()
        return "unknown"
    end
end

"""
    load_snapshot() -> Dict

UTC time and system-wide load averages over 1, 5 and 15 minutes. These include
this process and, on Linux, uninterruptible tasks; they do not isolate competing
CPU work. Unsupported or invalid readings are `"unknown"`, never zero by default.
"""
function load_snapshot(; supported::Bool=Sys.isunix(), read_load=Sys.loadavg)
    averages = supported ? observed_setting() do
        values = read_load()
        length(values) == 3 && all(x -> isfinite(x) && x >= 0, values) || return nothing
        Float64.(collect(values))
    end : "unknown"
    return Dict{String,Any}("time_utc" => string(now(UTC)),
                            "average_1_5_15_minutes" => averages)
end

# Count only complete topology descriptions of the online CPUs. Unlike the
# cache-sharing estimate, missing topology must not imply separate cores.
function linux_physical_cores(root::AbstractString="/sys/devices/system/cpu")
    return observed_setting() do
        cpus = cpu_list(strip(read(joinpath(root, "online"), String)))
        isempty(cpus) && return nothing
        keys = map(cpus) do cpu
            dir = joinpath(root, "cpu$cpu", "topology")
            package = parse(Int, strip(read(joinpath(dir, "physical_package_id"), String)))
            core = parse(Int, strip(read(joinpath(dir, "core_id"), String)))
            package >= 0 && core >= 0 || error("unknown topology")
            (package, core)
        end
        length(unique(keys))
    end
end

"""
    machine_identity() -> Dict

Reported CPU models, logical CPUs, physical cores, Linux SMT control, OS
release, the CPUs and memory nodes of the process (`process_placement`) and,
on AArch64 Linux, the core's MIDR fields (`arm_cpu_identity`). Counts describe the host's visible CPUs, not thread placement or a
container's CPU quota. Unknown values are explicit; no hostname is collected.
"""
function machine_identity()
    info = observed_setting(Sys.cpu_info)
    models = info isa AbstractVector ? unique([String(c.model) for c in info]) : String[]
    filter!(!isempty, models)
    cores = Sys.isapple() ? observed_setting(() -> sysctl_int("hw.physicalcpu")) :
            Sys.islinux() ? linux_physical_cores() : "unknown"
    smt = Sys.islinux() ? observed_setting(() ->
        strip(read("/sys/devices/system/cpu/smt/control", String))) : "unknown"
    release = Sys.isunix() ? observed_setting(() ->
        strip(read(pipeline(`uname -r`; stderr=devnull), String))) : "unknown"
    return merge(Dict{String,Any}("cpu_models" => isempty(models) ? "unknown" : models,
                                  "logical_cpus" => info isa AbstractVector && !isempty(info) ?
                                                    length(info) : "unknown",
                                  "physical_cores" => cores,
                                  "smt_control" => smt, "os_release" => release),
                 process_placement(), arm_cpu_identity())
end

"""
    process_placement() -> Dict

The CPUs and memory nodes that the process may use, `Cpus_allowed_list` and
`Mems_allowed_list` of `/proc/self/status` on Linux (set by `taskset` and
`numactl`), and `"unknown"` elsewhere.
"""
function process_placement(; status=() -> read("/proc/self/status", String),
                           system::Bool=Sys.islinux())
    fields = Dict{String,Any}("cpus_allowed_list" => "unknown",
                              "mems_allowed_list" => "unknown")
    system || return fields
    text = observed_setting(status)
    text isa AbstractString || return fields
    for (key, name) in (("cpus_allowed_list", "Cpus_allowed_list"),
                        ("mems_allowed_list", "Mems_allowed_list"))
        m = match(Regex("^" * name * ":\\s*(\\S+)", "m"), text)
        m === nothing || (fields[key] = String(m.captures[1]))
    end
    return fields
end

"""
    arm_cpu_identity() -> Dict

On Linux for AArch64, the `CPU implementer`, `CPU variant`, `CPU part` and
`CPU revision` of the first processor in `/proc/cpuinfo` (the fields of its
MIDR register), which name the core where `/proc/cpuinfo` has no model name:
implementer `0x41` (Arm) with part `0xd40` is a Neoverse V1, `0xd4f` a
Neoverse V2, `0xd0c` a Neoverse N1. Empty elsewhere.
"""
function arm_cpu_identity(; cpuinfo=() -> read("/proc/cpuinfo", String),
                          system::Bool=Sys.islinux() && Sys.ARCH === :aarch64)
    fields = Dict{String,Any}()
    system || return fields
    text = observed_setting(cpuinfo)
    text isa AbstractString || return fields
    for name in ("CPU implementer", "CPU variant", "CPU part", "CPU revision")
        m = match(Regex("^" * name * "\\s*:\\s*(\\S+)", "m"), text)
        m === nothing || (fields[lowercase(replace(name, ' ' => '_'))] = String(m.captures[1]))
    end
    return fields
end
