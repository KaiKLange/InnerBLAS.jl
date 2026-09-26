# Reference kernel of `gemv!`.
#
# Evaluation: for each output element, the sum `s` over the inner index in
# increasing order, accumulated from zero with explicit `fma` on real
# components as in the reference `dot_kernel`, and then stored. For a real type
# the store is `y[i] = fma(α, s, β*y[i])`, or `y[i] = α*s` when `β == 0`,
# without reading `y[i]`. For a complex type the store is the corresponding
# real operations, written out: `tr = fma(-βi, yi, βr*yr)` and
# `ti = fma(βi, yr, βr*yi)` (`tr = ti = 0` when `β == 0`, without reading
# `y[i]`), then `yr = fma(αr, sr, fma(-αi, si, tr))` and
# `yi = fma(αr, si, fma(αi, sr, ti))`; with a real `α` or `β` the products
# with its imaginary part are omitted. The product terms then have depth
# `k + 1` for a real type and `2k + 2` for a complex type, and the term
# `β*y[i]` has depth 2 and 4. The element of `op(A)` is conjugated for
# `ConjTrans()`.

function gemv_kernel!(::Reference, ::Layout, flag::OpFlag, α::Number, A::AbstractMatrix,
                      x::AbstractVector, β::Number, y::AbstractVector)
    throw(ErrorException("InnerBLAS.gemv!: the Reference kernel has no implementation"))
end
