"""
    InnerBLAS.rot!(x, y, c, s[, alg]) -> (x, y)

Apply the plane rotation `[c s; -conj(s) c]` to the pairs `(xᵢ, yᵢ)`:
overwrite `x` with `c*x + s*y` and `y` with `c*y - conj(s)*x`, each pair
computed from its old values. `x` and `y` must have equal length and must not
alias. `c` is real, and `s` is real or complex.

The kernel computes in `T`, the promotion of the element types of `x` and `y`.
`c` is converted to `real(T)`, and `s` to `real(T)` if it is real and to `T`
otherwise; the kernel computes with the converted values. Each pair is
`x = fma_axpy(s, y, scale(c, x))` and `y = fma_axpy(-conj(s), x, scale(c, y))`
from the old `x` and `y`: for real data, `fma(s, y, c*x)` and
`fma(-s, x, c*y)`. There are no quick paths, as in the BLAS: `c == 1` with
`s == 0` still reads and writes both vectors, so NaN and Inf entries
propagate.

Raises a `DimensionMismatch` if the lengths differ, and an `ArgumentError` for
arrays with offset axes or with element types that are not concrete, for a `c`
with a nonzero imaginary part, for a complex `s` with a nonzero imaginary part
when `T` is real, and for an `x` or `y` that cannot hold values of `T`
(`check_result_type`): a real one for a complex `T`, or an integer or rational
one for floating-point data. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(rot!, x, y)`](@ref default_algorithm).
"""
function rot!(x::AbstractVector, y::AbstractVector, c::Number, s::Number)
    cT = plain_scalar(:rot!, :c, c, x, y)
    sT = plain_scalar(:rot!, :s, s, x, y)
    return rot!(x, y, cT, sT, plain_algorithm(rot!, x, y))
end
function rot!(x::AbstractVector, y::AbstractVector, c::Number, s::Number,
              alg::Algorithm)
    rot_checked!(x, y, c, s, alg)
    return (x, y)
end

# Keep validation and mutation separate from constructing the public return
# tuple. An out-of-line call can then return nothing without rooting a tuple
# in a GC frame for every rotation.
function rot_checked!(x::AbstractVector, y::AbstractVector, c::Number, s::Number,
                      alg::Algorithm)
    check_arrays(:rot!, x, y)
    n = check_lengths(:rot!, x, y)
    check_algorithm(:rot!, alg, x, y)
    T = compute_type(alg, x, y)
    check_result_type(:rot!, T, x, :x)
    check_result_type(:rot!, T, y)
    cT = convert_cosine(:rot!, T, c)
    sT = convert_scalar(:rot!, :s, T, s)
    n == 0 && return nothing
    rot_kernel!(alg, layout(x, y), cT, sT, x, y, n)
    return nothing
end

"""
    convert_cosine(kernel::Symbol, T::Type, c::Number) -> real(T)

The cosine of a plane rotation converted to `real(T)`. Raises an
`ArgumentError` for a `c` with a nonzero imaginary part, or with components
that `real(T)` cannot hold (`drops_components`), before any write.
"""
function convert_cosine(kernel::Symbol, ::Type{T}, c::Number) where {T}
    drops_components(real(typeof(c)), real(T)) && throw_dropped_components(kernel, :c, T, c)
    exact_real(c) || throw_complex_cosine(kernel, c)
    return convert(real(T), store_value(real(T), real(c)))
end

@noinline throw_complex_cosine(kernel::Symbol, c) =
    throw(ArgumentError("$kernel: c = $c must be real"))

"""
    rot_kernel!(alg, layout, c, s, x, y, n)

Apply the plane rotation with the converted `c` and `s` to nonempty `x` and
`y` of length `n`. Methods are defined per algorithm and layout.
"""
function rot_kernel! end

"""
    InnerBLAS.rotg(a, b[, alg]) -> (c, s, r)

The plane rotation that zeros `b`: `c`, `s` and `r` with
`[c s; -conj(s) c] * [a; b] = [r; 0]` and `c² + |s|² = 1`, by the algorithm
of Anderson (2017) as in the reference BLAS `drotg` and `zrotg` since LAPACK
3.10. Scaling keeps intermediate results from overflowing or underflowing
harmfully when `r` is representable. When `r` is subnormal, `c` and `s` are
computed from the scaled inputs, so that `c² + |s|² = 1` still holds to a few
units of roundoff; the reference `drotg` gives `c = s = 1` for the smallest
subnormal `a = b`. For finite Float16, Float32 and Float64 inputs and
their complex types, a component of `r` that overflows on rescaling is
checked against the exact overflow midpoint. If its exact magnitude is
below the midpoint, the component is returned at the largest finite
magnitude with its computed sign.

The inputs are converted to `T`, the floating-point type of their promotion;
`c` has type `real(T)`, and `s` and `r` have type `T`. The conventions are
those of the reference BLAS:

- `b == 0`: `c = 1`, `s = 0` and `r = a`, also for a NaN `a`.
- For real data with `a == 0` and `b != 0`: `c = 0`, `s = 1` and `r = b`.
  Otherwise `r` has the sign of the input of larger magnitude, of `b` on a
  tie. For finite normal `r`, `c = a/r` and `s = b/r`; for a subnormal or
  overflowing `r`, the ratios use scaled inputs and a finite scaled norm.
- For complex data with `a == 0` and `b != 0`: `c = 0`, `r = |b|` and
  `s = conj(b)/|b|`. Otherwise `c >= 0`, and `r` has the phase of `a` and the
  modulus `sqrt(|a|² + |b|²)`; `c` is zero for a nonzero `a` only when
  `|a|/|r|` underflows, and `r` is then computed from the scaled inputs.

An infinite input with a zero partner follows the rule for `b == 0`, and for
real data the rule for `a == 0`. Otherwise a NaN or an infinite input gives
NaN in at least one result. Unlike `drotg`,
`rotg` does not return the value `z` from which the BLAS reconstructs `c` and
`s`. Raises an `ArgumentError` for an algorithm other than
[`Reference`](@ref) or [`Fast`](@ref), which selects Reference, or if
promotion and `float` do not yield a type with
`AbstractFloat` components.
"""
@inline function rotg(a::Number, b::Number, alg::Algorithm=plain_algorithm(rotg, a, b))
    alg isa Reference ||
        throw(ArgumentError("rotg: only the Reference and Fast algorithms are supported"))
    P = promote_type(typeof(a), typeof(b))
    T = rotg_float_type(P)
    rotg_supported(T) || throw_norm_type(:rotg, T)
    return rotg_kernel(alg, convert(T, a), convert(T, b))
end

"""
    rotg_kernel(alg, a, b) -> (c, s, r)

The plane rotation for `a` and `b` of one floating-point type. Methods are
defined per algorithm and for real and complex types.
"""
function rotg_kernel end

function rotg_float_type(::Type{T}) where {T}
    try
        return float(T)
    catch err
        err isa MethodError || rethrow()
        return throw_norm_type(:rotg, T)
    end
end
