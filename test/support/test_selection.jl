module TestSelection
const DOMAINS = (:products, :structured, :compositions, :enzyme_factorizations,
                 :enzyme, :contracts, :other)

function load_only(args)
    "--load-only" in args || return false
    length(args) == 1 || throw(ArgumentError("--load-only must be the only argument"))
    return true
end

function name_patterns(args)
    patterns = String[]
    for arg in args
        if !startswith(arg, "--")
            push!(patterns, arg)
        elseif arg ∉ ("--codegen", "--sweep") &&
               !any(startswith(arg, prefix) for prefix in ("--workers=", "--group=", "--tag=", "--shard="))
            throw(ArgumentError("unknown test option: $arg"))
        end
    end
    return patterns
end

function selected(tags, tier, domain, required)
    # Tiers are exclusive: selecting sweeps or codegen never silently adds
    # the default suite. Domain and required-tag filters then narrow that tier.
    actual = :codegen in tags ? :codegen : :sweep in tags ? :sweep : :default
    return actual === tier && (domain === nothing || domain in tags) &&
           (required === nothing || required in tags)
end

# The shard, 1 to `n`, of the item `name`: a hash of the code units of the
# name, FNV-1a of 64 bits followed by the finalizer of MurmurHash3, the same
# in every process and Julia version, so that the jobs of a matrix that
# each run one shard run every item once. `SHARD_OFFSET` is added to the
# offset basis of the hash: a few sweep items take 10 to 25 minutes each,
# and with this offset the sweep items fall into eight shards of 18 to 46
# minutes by the durations measured on a Xeon W-2145 on 2026-11-20
# (`dev/shard_loads.jl` computes the loads of a log).
const SHARD_OFFSET = 374
function shard(name::AbstractString, n::Integer, offset::Integer=SHARD_OFFSET)
    n >= 1 || throw(ArgumentError("the number of shards must be positive, got $n"))
    h = 0xcbf29ce484222325 + UInt64(offset)
    for byte in codeunits(name)
        h = (h ⊻ byte) * 0x00000100000001b3
    end
    h ⊻= h >> 33
    h *= 0xff51afd7ed558ccd
    h ⊻= h >> 33
    h *= 0xc4ceb9fe1a85ec53
    h ⊻= h >> 33
    return Int(h % UInt64(n)) + 1
end

# `(k, n)` of the argument `--shard=k/n`, or `nothing` for `nothing`.
function parse_shard(argument::Union{AbstractString,Nothing})
    argument === nothing && return nothing
    m = match(r"^(\d+)/(\d+)$", argument)
    m === nothing && throw(ArgumentError("--shard takes k/n, got $argument"))
    k, n = parse(Int, m[1]), parse(Int, m[2])
    1 <= k <= n || throw(ArgumentError("--shard=k/n needs 1 <= k <= n, got $argument"))
    return (k, n)
end
in_shard(name::AbstractString, ::Nothing) = true
in_shard(name::AbstractString, (k, n)::Tuple{Int,Int}) = shard(name, n) == k
end
