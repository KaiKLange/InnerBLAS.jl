"""
    InnerBLAS.nrm2(x[, alg]) -> Real

The Euclidean norm `sqrt(Σᵢ |xᵢ|²)` of a vector. Scaling follows LAPACK 3.10
(Anderson 2017), with thresholds adjusted for `Float16` and accumulator
transfers for long vectors. These avoid intermediate overflow and harmful
underflow for finite inputs when the norm is representable. The error
bound is `|r̂ - r| <= γ(D) r + (1 + γ(D))/2 μ η`, where `D` is
[`rounding_depth`](@ref), `μ` is [`underflow_weight`](@ref) and `η` the
smallest subnormal number, provided `D*u < 1` for the unit roundoff `u` of the
result type; the absolute term covers subnormal results, for which no relative
bound holds (`nrm2([η, η]) == η`). With `Float16` the condition holds only up
to 1767 real components (883 complex elements). Beyond 2^11 equal terms,
the sum of squares also stops growing. Under that condition the result is
finite whenever the norm is at most `floatmax`: a computed norm above
`floatmax` by no more than the bound, which depends on the algorithm through
`D`, is returned as `floatmax`; a library without this rule can return `Inf`.
A NaN entry gives NaN; otherwise an infinite entry gives `Inf`. `nrm2(s)` of
the sums of squares [`SumOfSquares`](@ref) of [`sumsq`](@ref) gives their
norm.

Returns zero for an empty vector without reading it. Raises an `ArgumentError`
for arrays with offset axes, non-concrete element types, or a norm result type
that is not an `AbstractFloat`. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(nrm2, x)`](@ref default_algorithm).
[`Nrm2Sequential{W,U}`](@ref Nrm2Sequential) uses the same arithmetic as
`Vectorized{W,U}` with a different load schedule; pass it explicitly when
measurements of the caller's input and machine favor it.
"""
function nrm2(x::AbstractVector, alg::Algorithm=plain_algorithm(nrm2, x))
    R, n = nrm2_check(:nrm2, x, alg)
    n == 0 && return zero(R)
    return nrm2_kernel(alg, layout(x), x, n, NormResult())
end

# The checks of the entry points of the norms; returns the result type and
# the length.
@inline function nrm2_check(kernel::Symbol, x::AbstractVector, alg::Algorithm)
    check_arrays(kernel, x)
    if alg isa Nrm2Sequential
        check_vectorized(kernel, x)
    else
        check_algorithm(kernel, alg, x)
    end
    norm_supported(eltype(x)) || throw_norm_type(kernel, eltype(x))
    return (nrm2_result_type(alg, x), vector_length(x))
end

nrm2_result_type(x::AbstractArray) = typeof(sqrt(abs2(zero(eltype(x)))))
nrm2_result_type(alg::Algorithm, x::AbstractArray) = widened(alg, nrm2_result_type(x))

"""
    nrm2_kernel(alg, layout, x, n, out)

The Euclidean norm of nonempty `x` of length `n` for `out = NormResult()`,
and for `out = NormSums()` the accumulators `(a_sml, a_med, a_big)` from
which the norm is formed and a function that returns the rounding depth of
the norm. Methods are defined per algorithm and layout.
"""
function nrm2_kernel end

# What a norm kernel returns: the norm, or the sums of squares and the depth.
struct NormResult end
struct NormSums end

"""
    InnerBLAS.SumOfSquares{R}(small, medium, big, depth)

The sums of squares from which [`nrm2`](@ref) forms a norm of the real
floating-point type `R`. With the scale factors `s_sml` and `s_big` of
`nrm2` for `R`, powers of two, the sum of the squares of the real
components is `small / s_sml^2 + medium + big / s_big^2`: `small` holds the
squares of the components below the small threshold, scaled by `s_sml`,
`big` those above the large threshold, scaled by `s_big`, and `medium` the
others. `depth` is the rounding depth `D` of the norm `nrm2(s)`, which
bounds its error as for `nrm2` (`D` in the bound of its docstring, with the
underflow weight 1).

[`sumsq`](@ref) gives the sums of a vector and combines the sums of two
parts.
"""
struct SumOfSquares{R<:AbstractFloat}
    small::R
    medium::R
    big::R
    depth::Int
end

"""
    InnerBLAS.sumsq(x[, alg]) -> SumOfSquares
    InnerBLAS.sumsq(a::SumOfSquares{R}, b::SumOfSquares{R}) -> SumOfSquares{R}

The sums of squares of `x` from which `nrm2(x, alg)` forms the norm: the
accumulators of the kernel before its last step, so that `nrm2(sumsq(x,
alg))` gives the bits of `nrm2(x, alg)`, with `depth` for the schedule actually used.
[`rounding_depth`](@ref) bounds the possible schedules for the array type and
length. The depth counts accumulator transfers in the compute precision.
When widening leaves a BLAS type unchanged, widened Fast uses the same
schedule as Fast for both functions. An empty input has zero sums and zero depth. The checks and
errors are those of `nrm2`. Omitting `alg` selects [`Fast`](@ref).
The reproducible default is
[`default_algorithm(sumsq, x)`](@ref default_algorithm), the default of
`nrm2`.

The second form combines the sums of two parts of a vector into the sums
of the whole, for a norm of a vector in parts, such as the parts of a
vector that several threads hold. First, in each of `a` and `b`, an
accumulator above `2^(e_max - 2)`, where `2^e_max` is the largest power of
two of `R`, is moved into the next one, `small` to `medium` and then
`medium` to `big`, by the scaling of `nrm2`, which multiplies by powers of
two and is exact. Then the accumulators of `a` and `b` are added. Each
accumulator stays below `2^(e_max - 1)`, so a combination does not
overflow while the norm is at most `floatmax(R)`. The depth of the result
is `max(a.depth, b.depth) + 3`: a term passes at most one move of each of
two accumulators and one addition. The combination is commutative but not
associative: a fold over the parts in a fixed order, or a fixed tree, gives
the same bits on every call, and each order its own bits.
"""
function sumsq(x::AbstractVector, alg::Algorithm=plain_algorithm(sumsq, x))
    R, n = nrm2_check(:sumsq, x, alg)
    n == 0 && return SumOfSquares(zero(R), zero(R), zero(R), 0)
    small, medium, big, depth = nrm2_kernel(alg, layout(x), x, n, NormSums())
    return SumOfSquares{R}(small, medium, big, depth())
end
function sumsq(a::SumOfSquares{R}, b::SumOfSquares{R}) where {R}
    _, _, ssml, sbig = nrm2_constants(R)
    h = nrm2_lane_threshold(R, 2)
    ssml_inv = inv(ssml)
    # Move both inputs before adding: either accumulator can be near its
    # safe limit, even when their final combined norm is representable.
    as, am, ab = nrm2_move(a.small, a.medium, a.big, h, ssml_inv, sbig)
    bs, bm, bb = nrm2_move(b.small, b.medium, b.big, h, ssml_inv, sbig)
    return SumOfSquares{R}(as + bs, am + bm, ab + bb, max(a.depth, b.depth) + 3)
end

function nrm2(s::SumOfSquares{R}) where {R}
    _, _, ssml, sbig = nrm2_constants(R)
    return nrm2_combine(s.small, s.medium, s.big, ssml, sbig, () -> s.depth)
end

default_algorithm(::typeof(sumsq), x::AbstractVector) = default_algorithm(nrm2, x)
