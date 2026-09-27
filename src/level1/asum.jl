"""
    InnerBLAS.asum(x[, alg]) -> Real

The sum of the absolute values of the real components of `x`:
`Σᵢ |xᵢ|` for real and `Σᵢ (|re xᵢ| + |im xᵢ|)` for complex data, as in the
BLAS, not the sum of the moduli. The result has the real type of the element
type. A sum of nonnegative terms has a relative error bound,
`|ŝ - s| <= γ(D) s` for the depth `D` of [`rounding_depth`](@ref). A NaN
entry gives NaN; otherwise an infinite entry gives `Inf`, and a sum beyond the
largest finite value overflows to `Inf`.

Returns zero for an empty vector without reading it. Raises an
`ArgumentError` for arrays with offset axes. `alg` defaults to
[`default_algorithm(asum, x)`](@ref default_algorithm).
"""
function asum(x::AbstractVector, alg::Algorithm=default_algorithm(asum, x))
    check_one_based(:asum, x)
    isempty(x) && return zero(asum_result_type(x))
    return asum_kernel(alg, layout(x), x)
end

asum_result_type(x::AbstractVector) = typeof(abs(zero(real(eltype(x)))) + abs(zero(real(eltype(x)))))

"""
    InnerBLAS.iamax(x[, alg]) -> Int

The index of the first element of `x` with the largest key, where the key is
`|xᵢ|` for real and `|re xᵢ| + |im xᵢ|` for complex data, as in the BLAS,
computed in the real type of the element type. The index counts elements of
`x`, from 1, whatever its stride.

If a key is NaN, the result is the index of the first NaN key, so that a NaN
is never hidden behind a larger finite entry; implementations of the BLAS
differ on NaN. A complex key can overflow to `Inf` for finite parts, as in
the BLAS; such keys are equal. The result is exact and the same for every
algorithm.

Returns 0 for an empty vector without reading it. Raises an `ArgumentError`
for arrays with offset axes. `alg` defaults to
[`default_algorithm(iamax, x)`](@ref default_algorithm).
"""
function iamax(x::AbstractVector, alg::Algorithm=default_algorithm(iamax, x))
    check_one_based(:iamax, x)
    isempty(x) && return 0
    return iamax_kernel(alg, layout(x), x)
end

"""
    iamax_key(a)

`|a|` for a real and `|re a| + |im a|` for a complex `a`: the key of `iamax`.
"""
@inline iamax_key(a::Real) = abs(a)
@inline iamax_key(a::Complex) = abs(real(a)) + abs(imag(a))

"""
    asum_kernel(alg, layout, x)

The absolute sum of nonempty `x`. Methods are defined per algorithm and
layout.
"""
function asum_kernel end

"""
    iamax_kernel(alg, layout, x)

The index of the first largest key of nonempty `x`, or of its first NaN key.
Methods are defined per algorithm and layout.
"""
function iamax_kernel end
