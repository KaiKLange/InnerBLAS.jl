# The command-line arguments of the scripts.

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
    seen = Set{String}()
    for a in args
        if startswith(a, "--")
            key, value = occursin('=', a) ? split(a[3:end], '='; limit=2) :
                         (a[3:end], nothing)
            haskey(defaults, key) || error("unknown option --$key; known: " *
                                           join(sort!(collect(keys(defaults))), ", "))
            key in seen && error("option --$key is repeated")
            push!(seen, key)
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
                String.(split(value, ','; keepempty=key in ("callers", "backends")))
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
    validate_options(parsed)
    return parsed
end

function case_shard(value::AbstractString)
    parts = split(value, '/')
    length(parts) == 2 || throw(ArgumentError("--case-shard must be i/n"))
    i, n = tryparse.(Int, parts)
    (i !== nothing && n !== nothing && 1 <= i <= n) ||
        throw(ArgumentError("--case-shard requires 1 <= i <= n"))
    return i, n
end

# The longest busy period of the timed rounds, in seconds. The bound keeps the
# deadline of a caller inside the range of `time_ns`.
const MAX_BUSY_SECONDS = 3600

valid_busy_seconds(seconds::Real) = 0 <= seconds <= MAX_BUSY_SECONDS

# Reject invalid configurations before allocating operands or calibrating.
function validate_options(opts)
    haskey(opts, "case-shard") && case_shard(opts["case-shard"])
    for key in ("seconds", "drift", "lambda")
        haskey(opts, key) || continue
        value = opts[key]
        isfinite(value) && value > 0 || error("--$key must be finite and positive")
    end
    if haskey(opts, "busy-seconds")
        valid_busy_seconds(opts["busy-seconds"]) ||
            error("--busy-seconds must be between 0 and $MAX_BUSY_SECONDS")
    end
    for key in ("rounds", "position")
        haskey(opts, key) && opts[key] < 1 && error("--$key must be at least 1")
    end
    for key in ("pass", "passes")
        haskey(opts, key) && !(opts[key] in (1, 2)) && error("--$key must be 1 or 2")
    end
    for key in ("input-seed", "order-seed")
        haskey(opts, key) && opts[key] < 0 && error("--$key must be nonnegative")
    end
    if haskey(opts, "input-seed")
        opts["input-seed"] <= typemax(Int) ÷ 1_000_003 || error("--input-seed is too large")
    end
    for key in ("backends", "callers")
        haskey(opts, key) && opts[key] isa AbstractVector || continue
        values = opts[key]
        !isempty(values) && all(v -> !isempty(strip(v)), values) ||
            error("--$key requires a nonempty list")
        if key == "callers"
            values = parse.(Int, values)
            all(>(0), values) || error("--callers must be positive")
        end
        allunique(values) || error("--$key must be unique")
    end
    if haskey(opts, "eltypes")
        types = opts["eltypes"]
        !isempty(types) && allunique(types) || error("--eltypes must be nonempty and unique")
        all(t -> t in ("Float16", "Float32", "Float64", "ComplexF16", "ComplexF32", "ComplexF64"),
            types) || error("--eltypes must name BLAS element types or Float16 and ComplexF16")
    end
    return nothing
end

"""
    default_register_file() -> Symbol

The register file of the profile that a study script compares with the
portable defaults when no `--profile` is given: `:neon` on AArch64, `:avx512`
on x86 with AVX-512F and `:avx2` on other x86 CPUs. It reads the host's CPU
features, not the code variant that Julia loaded; pass `--profile` for an
image built for a narrower target.
"""
function default_register_file()
    Sys.ARCH === :aarch64 && return :neon
    if Sys.ARCH === :x86_64
        cpuid = Base.BinaryPlatforms.CPUID
        return cpuid.test_cpu_feature(cpuid.JL_X86_avx512f) ? :avx512 : :avx2
    end
    error("no default register file for $(Sys.ARCH); pass --profile=<register file>")
end

"""
    profile_option(args) -> (register_file::Symbol, rest::Vector{String})

The register file of an option `--profile=<file>` among `args`, a key of
`InnerBLAS.GEMM_TILES` such as `avx512`, `avx2` or `neon`, or
`default_register_file()` without one, and the other arguments in order.
"""
function profile_option(args::AbstractVector{<:AbstractString})
    rest = String[]
    file = nothing
    for a in args
        if startswith(a, "--profile=")
            file === nothing || error("--profile is repeated")
            file = Symbol(a[(length("--profile=") + 1):end])
        else
            push!(rest, String(a))
        end
    end
    return (file === nothing ? default_register_file() : file, rest)
end
