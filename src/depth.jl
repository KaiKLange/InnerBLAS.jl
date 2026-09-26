"""
    rounding_depth(kernel, alg::Algorithm, T::Type, dims...) -> Int

The rounding depth `D` of `kernel` computed with `alg` on element type `T` for
the dimensions `dims`: the largest number of roundings on the path from an
exact term of the result to the output, counted over the kernel's
accumulators, tails, blocks and the final scaling and addition (theory, chapter
"Rounding-error analysis"). For a complex `T` the count is over real
operations.

The tests use it in the bound `|ĉ - c| <= K γ(D) S + μ η`, and the benchmark
harness records it with every case. Each kernel defines its methods next to
its implementation; the dimensions are those of the kernel's docstring, for
example `rounding_depth(InnerBLAS.dotc, Reference(), Float64, n)`.
"""
function rounding_depth end

"""
    underflow_weight(kernel, alg::Algorithm, T::Type, α, dims...) -> Real

The weight `μ` of the underflow term of `kernel` computed with `alg` on element
type `T` with scalar `α`: the sum, over the product, scaling, division and FMA
roundings on a path to one output element, of the product of the absolute
values of the scalars applied after that rounding (theory, proposition on
underflow). Additions contribute nothing, because a sum in the subnormal range
is exact. The tests add `(1 + γ(D))/2 μ η` to the bound, where `η` is the
smallest positive subnormal number; for a real product that applies `α` after
the accumulation, `μ = |α| k + 2`.
"""
function underflow_weight end
