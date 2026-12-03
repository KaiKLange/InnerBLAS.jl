"""
    rounding_depth(kernel, alg::Algorithm, T::Type, dims...) -> Int

The rounding depth `D` of `kernel` computed with `alg` in the compute type `T`
for the dimensions `dims`: the largest number of roundings on the path from an
exact term of the result to the output, counted over the kernel's
accumulators, tails, blocks and the final scaling and addition (theory, chapter
"Rounding-error analysis"). For a complex `T` the count is over real
operations. The value is an upper bound over the scalars and the quick paths
of the kernel. The depth and the bound below apply to the value computed in
`T`. A product or elementwise update stored in a narrower output type adds
one rounding, bounded by that type's unit roundoff and smallest subnormal
number. Triangular solves reuse each stored unknown; their compute-type
bound does not cover repeated rounding through narrower output storage.
For `Tuned`, the bound covers both the measured profile and the reference
fallback for mixed input types, without measuring a profile.

The tests use it in the bound `|ĉ - c| <= K γ(D) S + (1 + γ(D))/2 μ η`,
where `γ(D) = D u / (1 - D u)` requires `D u < 1`. Here `u` is the unit
roundoff, `S` is the absolute-term scale, `K` accounts for complex arithmetic,
`μ` is the underflow weight, and `η` is the smallest positive subnormal.
The benchmark harness records the depth with every case. Each kernel defines
its methods next to its implementation. A bound is defined only for element
types supported by the selected algorithm. Dimensions are the vector length for
level 1; `(m, n)` of `op(A)` for `gemv!` and of `A` for `ger!`; the order `n`
for `symv!`, `hemv!`, `syr!`, `her!`, `syr2!`, `her2!`, `potrf!`, `trtri!`, `potri!`, `potrs!` and `getrs!`;
`(m, n, k)` for `gemm!`, and for `symm!` and `hemm!` with `k` the order of
`A`; `(n, k)` for `syrk!` and `herk!`; `(m, n)` for `getrf!` and `geqrf!`; and
the order of the triangular matrix for `trsv!`, `trmv!`, `trsm!` and `trmm!`.
For example
`rounding_depth(InnerBLAS.dotc, Reference(), Float64, n)`. A dimension
that is negative or above `MAX_DEPTH_DIM` raises an `ArgumentError`. QR, factor-solve,
three-matrix product and congruence queries also raise an `ArgumentError` if the depth exceeds `typemax(Int)`.
"""
rounding_depth(f, alg::Algorithm, T::Type, dims...) =
    throw_accuracy_query(:rounding_depth, f, alg, length(dims))
@noinline throw_accuracy_query(query::Symbol, f, alg::Algorithm, n::Int) =
    throw(ArgumentError("$query: no method for $f with the algorithm " *
                        "$(nameof(typeof(alg))) and $n arguments after the compute " *
                        "type; the function, the algorithm or the number of scalars " *
                        "and dimensions is not supported"))

"""
    underflow_weight(kernel, alg::Algorithm, T::Type, scalars..., dims...) -> Real

The weight `μ` of the underflow term of `kernel` computed with `alg` in the
compute type `T`, for the scalars of the kernel in the order of its arguments
(`α` of `axpy!`, `scal!`, `gemv!`, `symv!`/`hemv!`, `ger!`/`geru!`/`gerc!`,
`syr!`/`her!`, `syr2!`/`her2!`, `gemm!`, `symm!`/`hemm!`, `syrk!`, `herk!`,
`trsm!` and `trmm!`; `α` and `β` of `axpby!`; `c` and `s` of `rot!`; none
for reductions, `trsv!`, `trmv!` and the factorizations): the sum,
over the product, scaling, division and FMA roundings on a path to one output
element, of the product of the absolute values of the scalars applied after
that rounding (theory, proposition on underflow). Additions contribute
nothing, because a sum in the subnormal range is exact. For a complex `T` the
weights of the two real components are added separately and multiplied by
`√2`, which bounds the modulus of the error. The tests add `(1 + γ(D))/2 μ η`
to the bound, where `η` is the smallest positive subnormal number; for a real
product that applies `α` after the accumulation, `μ = |α| k + 2`.

The scalars are converted as the kernel converts them, and a scalar that the
kernel rejects raises the kernel's `ArgumentError`. A weight that is not
an integer is returned as a `Float64` upper bound: each operation is rounded
to nearest and then increased by one unit in the last place.
"""
underflow_weight(f, alg::Algorithm, T::Type, args...) =
    throw_accuracy_query(:underflow_weight, f, alg, length(args))

# Upper bounds in Float64. `up` returns a value at least `a` for `a >= 0`; the
# arguments of `mul_up` and `add_up` must already be upper bounds, and the
# result is then an upper bound of their exact product or sum.
up(a::Real) = nextfloat(Float64(a))
mul_up(a::Float64, b::Float64) = nextfloat(a * b)
add_up(a::Float64, b::Float64) = nextfloat(a + b)

# An upper bound of √2.
const SQRT2_UP = up(sqrt(2.0))

"""
    MAX_DEPTH_DIM = typemax(Int) ÷ 4

The largest dimension that `rounding_depth` and `underflow_weight` accept.
The limit applies to each input dimension. A computed depth, such as the QR
depth that grows with both matrix dimensions, can reach the `Int` limit sooner.
"""
const MAX_DEPTH_DIM = typemax(Int) ÷ 4

# Raise an ArgumentError for a negative dimension or one above MAX_DEPTH_DIM.
function check_dims(dims::Integer...)
    all(d -> 0 <= d <= MAX_DEPTH_DIM, dims) || throw_dims(dims)
    return nothing
end

@noinline throw_dims(dims) =
    throw(ArgumentError("dimensions must be between 0 and $MAX_DEPTH_DIM, got $dims"))

# Narrow only after computing the complete depth in Int128.
function checked_depth(depth::Int128)
    depth <= typemax(Int) || throw(ArgumentError("rounding depth $depth exceeds typemax(Int)"))
    return Int(depth)
end

checked_depth_sum(a::Int, b::Int) = checked_depth(Int128(a) + b)
