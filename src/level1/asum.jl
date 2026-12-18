"""
    InnerBLAS.asum(x[, alg]) -> Real

The sum of the absolute values of the real components of `x`:
`Σᵢ |xᵢ|` for real data and `Σᵢ (|re xᵢ| + |im xᵢ|)` for complex data.
The result type is that of a sum of two absolute real components, widened
when requested. For floating-point inputs without overflow, the error satisfies
`|ŝ - s| <= γ(D) s`, where `D` is [`rounding_depth`](@ref), provided
`D*u < 1` for unit roundoff `u`. A NaN entry gives NaN; otherwise an infinite
entry gives `Inf`. Rounding can cause a finite sum to overflow or absorb
a small term. Integer inputs use their type's integer arithmetic unless
an explicit algorithm changes it.

Returns zero for an empty vector without reading it. Raises an `ArgumentError`
for arrays with offset axes or with element types that are not concrete. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(asum, x)`](@ref default_algorithm).
"""
function asum(x::AbstractVector, alg::Algorithm=plain_algorithm(asum, x))
    check_arrays(:asum, x)
    check_algorithm(:asum, alg, x)
    n = vector_length(x)
    n == 0 && return integer_value(zero(asum_result_type(alg, x)))
    return integer_value(asum_kernel(alg, layout(x), x, n))
end

asum_result_type(x::AbstractVector) =
    typeof(abs(zero(real(eltype(x)))) + abs(zero(real(eltype(x)))))
asum_result_type(alg::Algorithm, x::AbstractVector) = widened(alg, asum_result_type(x))

"""
    InnerBLAS.iamax(x[, alg]) -> Int

The index of the first element of `x` with the largest key, where the key is
`|xᵢ|` for real and `|re xᵢ| + |im xᵢ|` for complex data, as in the BLAS,
computed with the arithmetic of the element's real components. The index
counts elements of `x` from 1, whatever its stride.

If a key is NaN, the result is the index of the first NaN key, so that a NaN
is never hidden behind a larger finite entry; implementations of the BLAS
differ on NaN. A complex key can overflow to `Inf` for finite parts, as in
the BLAS; such keys are equal. Fixed-width integer keys can also overflow,
including `abs(typemin(T))` for a signed integer type `T`. Comparisons of the
computed keys are exact, so algorithms using the same key arithmetic agree. Widening
can change the keys and the selected index. The
keys of dual numbers compare by their values: the partials never select an
index.

Returns 0 for an empty vector without reading it. Raises an `ArgumentError` for
arrays with offset axes or with element types that are not concrete. A call without `alg` runs [`Fast`](@ref). The reproducible default is [`default_algorithm(iamax, x)`](@ref default_algorithm).
"""
function iamax(x::AbstractVector, alg::Algorithm=plain_algorithm(iamax, x))
    check_arrays(:iamax, x)
    check_algorithm(:iamax, alg, x)
    n = vector_length(x)
    n == 0 && return 0
    return iamax_kernel(alg, layout(x), x, n)
end

"""
    iamax_key(a)

`|a|` for a real and `|re a| + |im a|` for a complex `a`: the key of `iamax`.
"""
@inline iamax_key(a::Real) = abs(a)
@inline iamax_key(a::Complex) = abs(real(a)) + abs(imag(a))

"""
    asum_kernel(alg, layout, x, n)

The absolute sum of nonempty `x` of length `n`. Methods are defined per
algorithm and layout.
"""
function asum_kernel end

"""
    iamax_kernel(alg, layout, x, n)

The index of the first largest key of nonempty `x` of length `n`, or of its
first NaN key. Methods are defined per algorithm and layout.
"""
function iamax_kernel end
