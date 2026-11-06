"""
    OpFlag

The operation applied to a matrix operand: [`NoTrans`](@ref), [`Trans`](@ref)
or [`ConjTrans`](@ref). The flags are internal: the public entry points accept
a BLAS character or a `LinearAlgebra` wrapper and convert it once to an
`OpFlag`; the code below the entry point dispatches on the flag type, so no
loop tests a flag.
"""
abstract type OpFlag end

"""
    NoTrans() <: OpFlag

The matrix is used as stored: `op(A) = A`.
"""
struct NoTrans <: OpFlag end

"""
    Trans() <: OpFlag

The matrix is used transposed: `op(A) = transpose(A)`.
"""
struct Trans <: OpFlag end

"""
    ConjTrans() <: OpFlag

The matrix is used conjugated and transposed: `op(A) = adjoint(A)`. For a real
element type this is the same as [`Trans`](@ref), and [`op_flag`](@ref) and
[`unwrap_op`](@ref) return `Trans()` instead.
"""
struct ConjTrans <: OpFlag end

"""
    op_flag(c::AbstractChar, ::Type{T}) -> OpFlag

Convert a BLAS character flag for a matrix with element type `T`: `'N'` gives
`NoTrans()`, `'T'` gives `Trans()`, and `'C'` gives `ConjTrans()` for complex
`T` and `Trans()` for real `T`. Lowercase letters are accepted, as in the
reference BLAS. Any other character raises an `ArgumentError`.
"""
function op_flag(c::AbstractChar, ::Type{T}) where {T}
    if c == 'N' || c == 'n'
        return NoTrans()
    elseif c == 'T' || c == 't'
        return Trans()
    elseif c == 'C' || c == 'c'
        return T <: Real ? Trans() : ConjTrans()
    end
    throw_op_flag(c)
end

@noinline throw_op_flag(c::AbstractChar) =
    throw(ArgumentError("transpose flag must be 'N', 'T' or 'C', got $(repr(c))"))

"""
    unwrap_op(A::AbstractMatrix) -> (flag::OpFlag, parent::AbstractMatrix)

Split a matrix operand given as a `LinearAlgebra` wrapper into the operation
and the stored matrix: `transpose(P)` gives `(Trans(), P)`, `adjoint(P)` gives
`(ConjTrans(), P)` for a complex `P` and `(Trans(), P)` for a real one, and any
other matrix `A` gives `(NoTrans(), A)`.

A wrapper around a vector, such as `transpose(x)` for a vector `x`, is a
`1 × n` matrix without a stored matrix behind it; it is returned unchanged
with `NoTrans()` and takes the generic path. A transpose of an adjoint, or an
adjoint of a transpose, of a complex matrix is the conjugate without
transposition, which BLAS does not provide; it raises an `ArgumentError`. For
a real matrix the two wrappers cancel.
"""
unwrap_op(A::AbstractMatrix) = (NoTrans(), A)
unwrap_op(A::Transpose{<:Any,<:AbstractMatrix}) = (Trans(), parent(A))
function unwrap_op(A::Adjoint{T,<:AbstractMatrix}) where {T}
    return T <: Real ? (Trans(), parent(A)) : (ConjTrans(), parent(A))
end
unwrap_op(A::Transpose{<:Any,<:Adjoint{<:Any,<:AbstractMatrix}}) = _unwrap_double(A)
unwrap_op(A::Adjoint{<:Any,<:Transpose{<:Any,<:AbstractMatrix}}) = _unwrap_double(A)

function _unwrap_double(A::AbstractMatrix{T}) where {T}
    T <: Real && return (NoTrans(), parent(parent(A)))
    throw(ArgumentError("conjugation without transposition is not supported; " *
                        "pass the conjugated matrix instead"))
end

"""
    op_size(flag::OpFlag, A::AbstractMatrix) -> (m, n)

The size of `op(A)`, where `A` is the stored matrix.
"""
op_size(::NoTrans, A::AbstractMatrix) = size(A)
op_size(::Union{Trans,ConjTrans}, A::AbstractMatrix) = reverse(size(A))

"""
    op_conj(flag::OpFlag, a)

`conj(a)` for [`ConjTrans`](@ref), `a` otherwise: the conjugation that `op`
applies to one element of the stored matrix.
"""
op_conj(::ConjTrans, a) = conj(a)
op_conj(::Union{NoTrans,Trans}, a) = a

"""
    op_getindex(flag::OpFlag, A::AbstractMatrix, i, j)

The element `(i, j)` of `op(A)`, where `A` is the stored matrix.
"""
@inline op_getindex(::NoTrans, A::AbstractMatrix, i::Integer, j::Integer) = A[i, j]
@inline function op_getindex(flag::Union{Trans,ConjTrans}, A::AbstractMatrix, i::Integer,
                             j::Integer)
    return op_conj(flag, A[j, i])
end

"""
    op_widened(flag::OpFlag, R, A::AbstractMatrix, i, j)

The element `(i, j)` of `op(A)` with its components converted to the real type
`R` ([`widen_to`](@ref)) before it is conjugated, so that the conjugation
happens in the compute type: conjugating `Complex{Int8}(1, -128)` in its own
type overflows.
"""
@inline op_widened(::NoTrans, ::Type{R}, A::AbstractMatrix, i::Integer,
                   j::Integer) where {R} = widen_to(R, A[i, j])
@inline op_widened(flag::Union{Trans,ConjTrans}, ::Type{R}, A::AbstractMatrix, i::Integer,
                   j::Integer) where {R} = op_conj(flag, widen_to(R, A[j, i]))

"""
    Upper(), Lower()

The triangle of a symmetric or Hermitian matrix that a kernel reads or writes:
the upper triangle, `i <= j`, or the lower one, `i >= j`, the diagonal
included. Internal, as the transpose flags: the entry points take a BLAS
character, `'U'` or `'L'` (`uplo_flag`).
"""
abstract type UpLo end
struct Upper <: UpLo end
struct Lower <: UpLo end

"""
    uplo_flag(c::AbstractChar) -> UpLo

`Upper()` for `'U'` and `Lower()` for `'L'`; lowercase letters are accepted.
Any other character raises an `ArgumentError`.
"""
function uplo_flag(c::AbstractChar)
    (c == 'U' || c == 'u') && return Upper()
    (c == 'L' || c == 'l') && return Lower()
    throw_uplo_flag(c)
end

@noinline throw_uplo_flag(c::AbstractChar) =
    throw(ArgumentError("triangle flag must be 'U' or 'L', got $(repr(c))"))

# The rows of column j of an n × n matrix in the triangle, by the flag or by
# a Boolean `lower`.
@inline triangle_rows(::Upper, j::Int, n::Int) = 1:j
@inline triangle_rows(::Lower, j::Int, n::Int) = j:n
@inline triangle_rows(lower::Bool, j::Int, n::Int) = lower ? (j:n) : (1:j)

# The real diagonal of a complex Hermitian update (`herk!`, `her!`): the
# kernels compute the real part of a diagonal element with the operations
# of the reference kernel and also an imaginary part, which is replaced by
# zero. For a strided matrix only the imaginary parts are stored, one at a
# time: the loop of loads and stores of whole elements, whose addresses lie
# a run-time stride apart, compiles to gathers and scatters with AVX-512,
# which cost about 30 cycles each under the microcode of a Xeon W-2145.
# The method takes the IEEE types only: the elements of other complex types,
# such as `Complex{BigFloat}`, are not stored inline as two real parts.
function real_diagonal!(C::AbstractMatrix{T}, n::Int) where {T<:Complex}
    @inbounds for i in 1:n
        C[i, i] = complex(real(C[i, i]), zero(real(T)))
    end
    return nothing
end
@eval function real_diagonal!(C::StridedMatrix{T},
                               n::Int) where {T<:Union{ComplexF16,ComplexF32,ComplexF64}}
    R = real(T)
    step = (stride(C, 1) + stride(C, 2)) * sizeof(T)
    GC.@preserve C begin
        p = Ptr{R}(pointer(C)) + sizeof(R)
        for i in 0:(n - 1)
            unsafe_store!(p + i * step, zero(R))
            $(Expr(:loopinfo, (Symbol("llvm.loop.vectorize.enable"), false)))
        end
    end
    return nothing
end

"""
    side_flag(c::AbstractChar) -> Bool

`true` for `'L'`, the triangular matrix of `trsm!` on the left, and `false`
for `'R'`; lowercase letters are accepted. Any other character raises an
`ArgumentError`. The side, the triangle and the diagonal of `trsm!` are
run-time values below its entry point, so that one compiled kernel serves
them; the transpose flag is a type (`OpFlag`).
"""
function side_flag(c::AbstractChar)
    (c == 'L' || c == 'l') && return true
    (c == 'R' || c == 'r') && return false
    throw_side_flag(c)
end

@noinline throw_side_flag(c::AbstractChar) =
    throw(ArgumentError("side flag must be 'L' or 'R', got $(repr(c))"))

"""
    diag_flag(c::AbstractChar) -> Bool

`true` for `'U'`, a unit diagonal that is not read, and `false` for `'N'`;
lowercase letters are accepted. Any other character raises an
`ArgumentError`.
"""
function diag_flag(c::AbstractChar)
    (c == 'U' || c == 'u') && return true
    (c == 'N' || c == 'n') && return false
    throw_diag_flag(c)
end

@noinline throw_diag_flag(c::AbstractChar) =
    throw(ArgumentError("diagonal flag must be 'U' or 'N', got $(repr(c))"))

# Whether op(A) is lower triangular, for A upper triangular or not.
@inline op_lower(upper::Bool, ::NoTrans) = !upper
@inline op_lower(upper::Bool, ::Union{Trans,ConjTrans}) = upper

"""
    TrsmFlags(left, forward, unit)

The side, the direction and the diagonal of a call of `trsm!`: `left` for
`op(A)` on the left (`is_left`); `forward` for a substitution from the first
row (side 'L') or column (side 'R'), which is that of a lower triangular
`op(A)` on the left and an upper triangular one on the right; and `unit` for
a unit diagonal. Run-time flags share compiled drivers across triangles and
diagonal kinds. The side can also be `Val(true)` or `Val(false)`, as passed
by a [`Sided`](@ref) algorithm, so each side's algorithm compiles only its
own driver.
"""
struct TrsmFlags{S<:Union{Bool,Val{true},Val{false}}}
    left::S
    forward::Bool
    unit::Bool
end

# Whether the flags are those of side 'L', a constant for a side of type `Val`.
@inline is_left(flags::TrsmFlags{Bool}) = flags.left
@inline is_left(::TrsmFlags{Val{L}}) where {L} = L
