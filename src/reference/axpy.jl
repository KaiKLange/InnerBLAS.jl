# Reference kernel of `axpy!`.
#
# Evaluation: for i = 1, ..., n, `y[i] = fma(α, x[i], y[i])` for a real type.
# For a complex type each real component is two explicit `fma`:
# `yr = fma(αr, xr, fma(-αi, xi, yr)); yi = fma(αr, xi, fma(αi, xr, yi))`.

function axpy_kernel!(::Reference, ::Layout, α::Number, x::AbstractVector, y::AbstractVector)
    throw(ErrorException("InnerBLAS.axpy!: the Reference kernel has no implementation"))
end
