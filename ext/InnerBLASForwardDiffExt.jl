# The dual numbers of ForwardDiff through the reference kernels (refactoring
# plan, step D9). A `Dual` is a real number with a value and partials; the
# reference kernels apply their documented operations to it, and the
# rounding of the partials is that of the scalar operations of `Dual` in the
# order of the reference kernels (section 5, decision 6). The extension
# supplies the three tests of the kernel contracts that read every field of
# a scalar, so that a scalar with a zero value and nonzero partials takes no
# quick path and loses no partial in a conversion; the solves of real duals
# on the reference; and the rejection of `rotg`, whose floating-point type
# a dual has but whose rotation is not defined for it.

module InnerBLASForwardDiffExt

using InnerBLAS
using ForwardDiff: Dual, value, partials, valtype

# Every field: the value and all the partials, recursively for a nested dual,
# whose value and partials are duals of the inner tag.
InnerBLAS.exact_zero(a::Dual) =
    InnerBLAS.exact_zero(value(a)) & all(InnerBLAS.exact_zero, partials(a).values)
InnerBLAS.exact_one(a::Dual) =
    InnerBLAS.exact_one(value(a)) & all(InnerBLAS.exact_zero, partials(a).values)

# A dual scalar converted to a compute type that is not its own type or a
# dual nested over it loses its partials: a floating-point compute type, and
# a dual of another tag, or of the inner tag of the scalar.
function InnerBLAS.drops_components(::Type{D}, ::Type{R}) where {D<:Dual,R<:Real}
    D <: R && return false
    R <: Dual && return InnerBLAS.drops_components(D, valtype(R))
    return true
end

# The solves of real duals run the reference kernels: each unknown is the
# quotient of duals, stored in the output before the later unknowns read it.
# A complex dual compute type is not supported by the solves.
InnerBLAS.solve_supported(::Type{D}) where {D<:Dual} = InnerBLAS.solve_supported(valtype(D))

# rotg takes floating-point components only.
InnerBLAS.rotg_float_type(::Type{D}) where {D<:Dual} = InnerBLAS.throw_norm_type(:rotg, D)

end
