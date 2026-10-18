# The dual numbers of ForwardDiff through the reference kernels (refactoring
# plan, step D9). A `Dual` is a real number with a value and partials; the
# reference kernels apply their documented operations to it, and the
# rounding of the partials is that of the scalar operations of `Dual` in the
# order of the reference kernels (section 5, decision 6). The extension
# supplies the fused multiply-add of duals through the fused arithmetic of
# this package, the three tests of the kernel contracts that read every
# field of a scalar, so that a scalar with a zero value and nonzero partials
# takes no quick path and loses no partial in a conversion; the solves and
# the factorizations of real duals on the reference, whose branches read the
# value; and the rejection of `rotg`, whose floating-point type a dual has
# but whose rotation is not defined for it.

module InnerBLASForwardDiffExt

using InnerBLAS
using ForwardDiff: Dual, Partials, value, partials, valtype, tagtype, npartials

# The fused multiply-add of duals of one type, by the fused arithmetic of
# the package on the components, so that Float16 components take the
# correctly rounded `InnerBLAS.fma` and not `Base.fma`: the value is
# `fma(a, b, c)` of the values, and partial `k` is
# `fma(a, ∂b, fma(∂a, b, ∂c))`, the order of decision 6. A nested dual
# applies the same operations to its components. Duals of different types
# and duals with real numbers promote to one type first, in
# `InnerBLAS.fma(a::Number, b::Number, c::Number)`.
function InnerBLAS.fma(a::D, b::D, c::D) where {D<:Dual}
    va, vb = value(a), value(b)
    v = InnerBLAS.fma(va, vb, value(c))
    p = ntuple(Val(npartials(D))) do k
        @inline
        return InnerBLAS.fma(va, partials(b, k), InnerBLAS.fma(partials(a, k), vb, partials(c, k)))
    end
    return D(v, Partials(p))
end

# Every field: the value and all the partials, recursively for a nested dual,
# whose value and partials are duals of the inner tag.
InnerBLAS.exact_zero(a::Dual) =
    InnerBLAS.exact_zero(value(a)) & all(InnerBLAS.exact_zero, partials(a).values)
InnerBLAS.exact_one(a::Dual) =
    InnerBLAS.exact_one(value(a)) & all(InnerBLAS.exact_zero, partials(a).values)

# A dual scalar converted to the compute type `R` keeps its partials when `R`
# is a dual of the same tag and partial count, whose components can hold the
# components of the scalar, or a dual nested over such a type; it loses them
# for a floating-point `R`, a dual of another tag, a dual of another partial
# count, or the inner type of the scalar.
function InnerBLAS.drops_components(::Type{D}, ::Type{R}) where {D<:Dual,R<:Real}
    D <: R && return false
    if R <: Dual
        tagtype(D) === tagtype(R) && npartials(D) == npartials(R) &&
            return InnerBLAS.drops_components(valtype(D), valtype(R))
        return InnerBLAS.drops_components(D, valtype(R))
    end
    return true
end

# The solves of real duals run the reference kernels: each unknown is the
# quotient of duals, stored in the output before the later unknowns read it.
# A complex dual compute type is not supported by the solves.
InnerBLAS.solve_supported(::Type{D}) where {D<:Dual} = InnerBLAS.solve_supported(valtype(D))

# The factorizations, inverses and solves of real duals over a supported
# type run the reference kernels; their branches read the value, since the
# comparisons and `iszero` of a dual also read the partials. `geqrf!`
# rejects duals by `norm_supported`.
InnerBLAS.factorization_supported(::Type{D}) where {D<:Dual} =
    InnerBLAS.factorization_supported(valtype(D))
InnerBLAS.branch_value(a::Dual) = InnerBLAS.branch_value(value(a))

# rotg takes floating-point components only.
InnerBLAS.rotg_float_type(::Type{D}) where {D<:Dual} = InnerBLAS.throw_norm_type(:rotg, D)

end
