"""
    InnerBLAS.nrm2(x[, alg]) -> Real

The Euclidean norm `sqrt(Σᵢ |xᵢ|²)` of a vector. Safe scaling avoids
intermediate overflow and harmful underflow for finite inputs when the norm
is representable, following LAPACK 3.10 (Anderson 2017); an accumulator that
exceeds half of the overflow threshold is moved to the next scaled one, so
that long vectors do not overflow either. A NaN entry gives NaN; otherwise an
infinite entry gives `Inf`.

Returns zero for an empty vector without reading it. Raises an
`ArgumentError` for arrays with offset axes. `alg` defaults to
[`default_algorithm(nrm2, x)`](@ref default_algorithm).
"""
function nrm2(x::AbstractVector, alg::Algorithm=default_algorithm(nrm2, x))
    check_one_based(:nrm2, x)
    isempty(x) && return zero(nrm2_result_type(x))
    return nrm2_kernel(alg, layout(x), x)
end

nrm2_result_type(x::AbstractVector) = typeof(sqrt(abs2(zero(eltype(x)))))

"""
    nrm2_kernel(alg, layout, x)

The Euclidean norm of nonempty `x`. Methods are defined per algorithm and
layout.
"""
function nrm2_kernel end
