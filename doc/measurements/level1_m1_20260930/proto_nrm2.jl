# Experimental group-size variants for the local level-1 measurements.
# Include this file after loading InnerBLAS, then call
# Nrm2GroupPrototypes.nrm2_group32(x, alg) or nrm2_group64(x, alg).
# These variants retain the current source's lane assignment, accumulation
# order, scaling and move boundaries. Only the number of main-loop iterations
# between the medium-group checks changes. They define no InnerBLAS methods.

module Nrm2GroupPrototypes

import InnerBLAS
using InnerBLAS: Layout, VecLike, raw_type, nrm2_constants, nrm2_lane_threshold,
    nrm2_lane_block, nrm2_block_end, nrm2_medium_group, nrm2_has_small, nrm2_fold, nrm2_lane_move,
    rget_partial, nrm2_update, hsum, tree_sum, nrm2_combine

const IB = InnerBLAS

# Extract the current vnrm2 definition, so that all arithmetic continues to
# match the repository version under measurement. Fail if its delimiters or
# group expression change instead of silently measuring a different variant.
let
    path = normpath(joinpath(@__DIR__, "..", "..", "..", "src", "level1",
                             "nrm2_vectorized.jl"))
    source = read(path, String)
    first_marker = "function vnrm2("
    last_marker = "\n# Add the squares of the vectors"
    first_range = findfirst(first_marker, source)
    last_range = findfirst(last_marker, source)
    first_range === nothing && error("vnrm2 definition was not found in $path")
    last_range === nothing && error("vnrm2 end marker was not found in $path")
    first(first_range) < first(last_range) || error("vnrm2 source markers are out of order")
    definition = source[first(first_range):prevind(source, first(last_range))]
    group_expression = "stop = min(last, i + 16 * U * W - 1)"
    count(group_expression, definition) == 1 || error("vnrm2 group expression changed")
    for group in (32, 64)
        name = "vnrm2_group$group"
        variant = replace(definition, first_marker => "function $name("; count=1)
        variant = replace(variant, group_expression =>
                          "stop = min(last, i + $group * U * W - 1)"; count=1)
        variant = replace(variant, "A group of up to 16 iterations" =>
                          "A group of up to $group iterations"; count=1)
        include_string(@__MODULE__, variant, "$path ($name prototype)")
    end
end

# Match the public entry-point checks and layout selection for a comparison
# with InnerBLAS.nrm2. The prototypes accept the same BLAS element types as
# Vectorized; they leave the repository's default algorithm unchanged.
@inline function run_variant(f::F, x::AbstractVector,
                             alg::IB.Vectorized{W,U}) where {F,W,U}
    IB.check_one_based(:nrm2, x)
    IB.check_algorithm(:nrm2, alg, x)
    n = IB.vector_length(x)
    n == 0 && return zero(IB.nrm2_result_type(x))
    IB.check_vectorized(:nrm2, x)
    IB.check_vectorized_length(:nrm2, n)
    lay = IB.layout(x)
    if lay isa IB.NonUnitStride
        return GC.@preserve x f(Val(W), Val(U), lay, IB.Strided(x), n)
    end
    return f(Val(W), Val(U), lay, x, n)
end

@inline nrm2_group32(x::AbstractVector,
                     alg::IB.Vectorized=IB.default_algorithm(IB.nrm2, x)) =
    run_variant(vnrm2_group32, x, alg)

@inline nrm2_group64(x::AbstractVector,
                     alg::IB.Vectorized=IB.default_algorithm(IB.nrm2, x)) =
    run_variant(vnrm2_group64, x, alg)

export nrm2_group32, nrm2_group64

end
