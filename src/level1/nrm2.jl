"""
    InnerBLAS.nrm2(x[, alg]) -> Real

The Euclidean norm `sqrt(Σᵢ |xᵢ|²)` of a vector. Scaling follows LAPACK 3.10
(Anderson 2017), with thresholds adjusted for `Float16` and accumulator
transfers for long vectors. These avoid intermediate overflow and harmful
underflow for finite inputs when the norm is representable. The relative
error is bounded by `|r̂ - r| <= γ(D) r + (1 + γ(D))/2 μ η`, where `D` is
[`rounding_depth`](@ref), `μ` is [`underflow_weight`](@ref) and `η` the
smallest subnormal number, provided `D*u < 1` for the unit roundoff `u` of the
result type; the absolute term covers subnormal results, for which no relative
bound holds (`nrm2([η, η]) == η`). With `Float16` the condition holds only up
to 1767 real components (883 complex elements). Beyond 2^11 equal terms,
the sum of squares also stops growing. Under that condition the result is
finite whenever the norm is at most `floatmax`: a computed norm above
`floatmax` by no more than the bound, which depends on the algorithm through
`D`, is returned as `floatmax`; a library without this rule can return `Inf`.
A NaN entry gives NaN; otherwise an infinite entry gives `Inf`.

Returns zero for an empty vector without reading it. Raises an `ArgumentError`
for arrays with offset axes, non-concrete element types, or a norm result type
that is not an `AbstractFloat`. `alg`
defaults to [`default_algorithm(nrm2, x)`](@ref default_algorithm).
[`Nrm2Sequential{W,U}`](@ref Nrm2Sequential) uses the same arithmetic as
`Vectorized{W,U}` with a different load schedule; pass it explicitly when
measurements of the caller's input and machine favor it.
"""
function nrm2(x::AbstractVector, alg::Algorithm=default_algorithm(nrm2, x))
    check_arrays(:nrm2, x)
    if alg isa Nrm2Sequential
        check_vectorized(:nrm2, x)
    else
        check_algorithm(:nrm2, alg, x)
    end
    norm_supported(eltype(x)) || throw_norm_type(:nrm2, eltype(x))
    R = nrm2_result_type(alg, x)
    n = vector_length(x)
    n == 0 && return zero(R)
    return nrm2_kernel(alg, layout(x), x, n)
end

nrm2_result_type(x::AbstractVector) = typeof(sqrt(abs2(zero(eltype(x)))))
nrm2_result_type(alg::Algorithm, x::AbstractVector) = widened(alg, nrm2_result_type(x))

"""
    nrm2_kernel(alg, layout, x, n)

The Euclidean norm of nonempty `x` of length `n`. Methods are defined per
algorithm and layout.
"""
function nrm2_kernel end
