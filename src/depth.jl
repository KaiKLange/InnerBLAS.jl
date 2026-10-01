"""
    rounding_depth(kernel, alg::Algorithm, T::Type, dims...) -> Int

The rounding depth `D` of `kernel` computed with `alg` in the compute type `T`
for the dimensions `dims`: the largest number of roundings on the path from an
exact term of the result to the output, counted over the kernel's
accumulators, tails, blocks and the final scaling and addition (theory, chapter
"Rounding-error analysis"). For a complex `T` the count is over real
operations. The value is an upper bound over the scalars and the quick paths
of the kernel.

The tests use it in the bound `|ĉ - c| <= K γ(D) S + (1 + γ(D))/2 μ η`,
where `γ(D) = D u / (1 - D u)` requires `D u < 1`. Here `u` is the unit
roundoff, `S` is the absolute-term scale, `K` accounts for complex arithmetic,
`μ` is the underflow weight, and `η` is the smallest positive subnormal.
The benchmark harness records the depth with every case. Each kernel defines
its methods next to its implementation; the dimensions are those in the
kernel's docstring, for example
`rounding_depth(InnerBLAS.dotc, Reference(), Float64, n)`.
"""
function rounding_depth end

"""
    underflow_weight(kernel, alg::Algorithm, T::Type, [α, [β,]] dims...) -> Real

The weight `μ` of the underflow term of `kernel` computed with `alg` in the
compute type `T`, for a kernel with the scalar `α` if it takes one, and `β`
for `axpby!`, whose weight depends on both: the sum,
over the product, scaling, division and FMA roundings on a path to one output
element, of the product of the absolute values of the scalars applied after
that rounding (theory, proposition on underflow). Additions contribute
nothing, because a sum in the subnormal range is exact. For a complex `T` the
weights of the two real components are added separately and multiplied by
`√2`, which bounds the modulus of the error. The tests add `(1 + γ(D))/2 μ η`
to the bound, where `η` is the smallest positive subnormal number; for a real
product that applies `α` after the accumulation, `μ = |α| k + 2`.

The scalars are converted as the kernel converts them. A weight that is not
an integer is returned as a `Float64` upper bound: each operation is rounded
to nearest and then increased by one unit in the last place.
"""
function underflow_weight end

# Upper bounds in Float64. `up` returns a value at least `a` for `a >= 0`; the
# arguments of `mul_up` and `add_up` must already be upper bounds, and the
# result is then an upper bound of their exact product or sum.
up(a::Real) = nextfloat(Float64(a))
mul_up(a::Float64, b::Float64) = nextfloat(a * b)
add_up(a::Float64, b::Float64) = nextfloat(a + b)

# An upper bound of √2.
const SQRT2_UP = up(sqrt(2.0))

# Raise an ArgumentError for a negative dimension.
function check_dims(dims::Integer...)
    all(>=(0), dims) || throw_dims(dims)
    return nothing
end

@noinline throw_dims(dims) =
    throw(ArgumentError("dimensions must be nonnegative, got $dims"))
