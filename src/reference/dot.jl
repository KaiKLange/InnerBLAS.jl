# Reference kernel of `dotc`, `dotu` and `dot`.
#
# Evaluation: one accumulator per real component, starting at zero, updated for
# i = 1, ..., n with explicit `fma` on real components. For a real type this is
# `s = fma(x[i], y[i], s)`. For a complex type both real products of each
# complex product enter the same accumulator, real parts first:
# `sr = fma(xr, yr, sr); sr = fma(-xi, yi, sr); si = fma(xr, yi, si);
# si = fma(xi, yr, si)`, with the signs of `xi` flipped for `dotc`.

function dot_kernel(::Reference, ::Layout, flag::Union{Trans,ConjTrans},
                    x::AbstractVector, y::AbstractVector)
    throw(ErrorException("InnerBLAS.dot: the Reference kernel has no implementation"))
end
