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
    Vectorized{W,U}() <: Algorithm

The SIMD kernels: vectors of `W` lanes, a power of two, and `U` vectors per
main-loop iteration. For a reduction, `U` is also the number of independent
vector accumulators. Unit-stride arrays whose components are aligned are read
with vector loads (`layout`). A
reduction reads other strided and generic arrays with loads of one element at
a time into the same vectors; an elementwise kernel, whose elements do not
depend on each other, processes them one element per step. Every layout gives
the same results. The sign and payload of a
NaN result of arithmetic are unspecified: they depend on the instructions
that the compiler selects, which differ between the scalar and vector code
of one kernel. The order of operations and the default `U` of each kernel are
stated at the top of its source file under `src/level1/`, next to the
implementation; its docstring lists its quick paths. The element types must
be one of the four BLAS types and the same for all arrays; other types raise
an `ArgumentError`.

`W` is at most `MAX_VECTOR_LANES = 256` and `U` at most `MAX_UNROLL = 64`,
several times the widest vectors and the most accumulators of any register
file, so that `U W` and the loop bounds built from it stay far within `Int`;
other parameters raise an `ArgumentError`. The kernels accept lengths up to
`typemax(Int) ÷ 2` (`check_vectorized_length`).
"""
struct Vectorized{W,U} <: Algorithm
    function Vectorized{W,U}() where {W,U}
        (W isa Int && ispow2(W) && W <= MAX_VECTOR_LANES && U isa Int &&
         1 <= U <= MAX_UNROLL) ||
            throw(ArgumentError("Vectorized{W,U} needs a power of two W <= " *
                                "$MAX_VECTOR_LANES and 1 <= U <= $MAX_UNROLL, " *
                                "got W = $W, U = $U"))
        return new{W,U}()
    end
end

const MAX_VECTOR_LANES = 256
const MAX_UNROLL = 64

"""
    default_algorithm(kernel, args...) -> Algorithm

Return the algorithm that `kernel` uses when the caller does not pass one. The
result depends only on the kernel and the types of `args`, never on global
state or on the machine. A kernel with an optimized implementation defaults to
[`Vectorized`](@ref) with the width `default_width(T)`, or `narrow_width(T)`
where its register budget requires it, when all its arrays have the same
element type `T` among the four BLAS types; every other call defaults to
[`Reference`](@ref).
"""
default_algorithm(kernel, args...) = Reference()

"""
    DEFAULT_VECTOR_BYTES = 64

The size in bytes of the vectors of the default algorithms, the same on every
target. LLVM splits wider vectors into the vectors the hardware supports.
Lane arithmetic and explicit reduction trees retain their order, so default
parameters do not depend on instruction-set detection or the machine that
compiled a package image. Results agree under the same floating-point
environment, except for the sign and payload of arithmetic NaNs. On 128-bit
NEON a 64-byte vector occupies four registers.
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

"""
    narrow_width(T) -> Int

The number of lanes of a vector of half the default size, 32 bytes: the
default width of a kernel whose operands and scalar broadcasts of one vector
exceed the register budget with 64-byte vectors. The budget is 384 bytes,
three quarters of the 512 bytes of vector registers of both 128-bit NEON and
AVX2 (implementation plan, section 3.4). The complex `axpby!` and `rot!`,
whose scalar broadcasts need the parts of their scalars, and the complex
`nrm2` and `asum`, whose vectors of components are twice as wide as their
vectors of elements, use it; like `default_width`, the value is the same on
every target.
"""
narrow_width(::Type{T}) where {T<:Number} = (DEFAULT_VECTOR_BYTES ÷ 2) ÷ sizeof(real(T))
