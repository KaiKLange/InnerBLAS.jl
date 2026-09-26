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

"""
    DEFAULT_VECTOR_BYTES = 64

The size in bytes of the vectors of the default algorithms, the same on every
target. LLVM splits a vector wider than the hardware's into the vectors it
has without changing any lane's arithmetic, so a width fixed in bytes gives
the default parameters the same order of operations, and the same results,
on every machine, needs no detection of the instruction set, and cannot be
reused wrongly from a package image compiled on another machine. On 128-bit
NEON a 64-byte vector occupies four registers, which a kernel design counts.
"""
const DEFAULT_VECTOR_BYTES = 64

"""
    default_width(T) -> Int

The number of lanes `W` of a default vector for data of element type `T`:
`DEFAULT_VECTOR_BYTES ÷ sizeof(real(T))`, so 8 for `Float64` and 16 for
`Float32`. For complex data the vectors hold real or imaginary parts
(`load_split`), so the width counts complex elements.
"""
default_width(::Type{T}) where {T<:Number} = DEFAULT_VECTOR_BYTES ÷ sizeof(real(T))
