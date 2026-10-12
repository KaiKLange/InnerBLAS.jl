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
        return linux_cache_levels(root)
    end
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
