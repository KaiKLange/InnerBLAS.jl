"""
    Algorithm

Selects the implementation of a kernel and carries its parameters.

Every parameter that can change the order of floating-point operations, such
as a vector width, an unroll width, an accumulator count or a block size, is a
type parameter or a field of an `Algorithm`, so that it is a stated input of
the call. A parameter that fixes the shape of the generated code is a type
parameter; a parameter that only sets loop bounds is a field.
"""
abstract type Algorithm end

"""
    Reference() <: Algorithm

The reference implementation: plain loops over the indices in increasing
order, no SIMD, for every supported element type, stride, transpose and
conjugation. Its order of operations is fixed in its source file under
`src/reference/`, and its rounding depth is stated by
[`rounding_depth`](@ref).

The reference kernels are generic over the element type, so the tests run them
on `Float64` or `BigFloat` copies of the operands to compute higher-precision
results.
"""
struct Reference <: Algorithm end

"""
    default_algorithm(kernel, args...) -> Algorithm

Return the algorithm that `kernel` uses when the caller does not pass one. The
result depends only on the kernel and the types of `args`, never on global
state. Every kernel currently defaults to [`Reference`](@ref).
"""
default_algorithm(kernel, args...) = Reference()
