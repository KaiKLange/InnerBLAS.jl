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
