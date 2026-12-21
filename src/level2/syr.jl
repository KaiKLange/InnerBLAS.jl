"""
    InnerBLAS.syr!(uplo, α, x, A[, ws][, alg]) -> A
    InnerBLAS.her!(uplo, α, x, A[, ws][, alg]) -> A

Overwrite the triangle `uplo` of `A` with the same triangle of
`A + α*x*transpose(x)`, the symmetric rank-one update of the BLAS `syr`, or
of `A + α*x*adjoint(x)` with a real `α`, the Hermitian rank-one update of
`her`. `A` is `n × n` for `x` of length `n`, and must not alias `x`; `uplo`
is `'U'` for the upper triangle, `i <= j`, and `'L'` for the lower one. The
other triangle is not read or written. `her!` for a real element type is
`syr!`.

The kernel computes in `T`, the promotion of the element types of `x` and
`A`. `α` is converted to `real(T)` if it is real and to `T` otherwise for
`syr!`, and to `real(T)` for `her!`, which raises an `ArgumentError` for a
complex `α` with a nonzero imaginary part. Each element of the triangle is
`fma_axpy(α, scale(op(x[j]), x[i]), A[i, j])`, the element formula of
[`ger!`](@ref) with `op(x[j]) = x[j]` for `syr!` and `conj(x[j])` for
`her!`, in the order of `ger!` over the rows of each column, so the bits are
those of `ger!` on the elements of the triangle. The diagonal of `her!` for
a complex type takes the rule of [`herk!`](@ref): its real part with an
imaginary part of positive zero, since the product `conj(x[j]) x[j]` leaves
the rounding error of its two real products in the imaginary part.

With `α == 0` after conversion or an empty `A`, returns `A` unchanged
without reading `x` or `A`, with the diagonal bits of `her!` untouched, as
the reference `zher` does; a scalar with a zero value and nonzero further
components, such as a dual number, is not zero. Raises a
`DimensionMismatch` if `A` is not square with the length of `x`, and an
`ArgumentError` for an invalid `uplo`, for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when the scalar must be real, and for an `A` that cannot
hold values of `T` (`check_result_type`), and for a workspace shorter
than [`syr_workspace_size`](@ref) for the algorithm. A call without `alg` runs [`Fast`](@ref). The reproducible default is
[`default_algorithm(syr!, x, A)`](@ref default_algorithm); with
[`Vectorized`](@ref) every layout gives the bits of the reference kernel,
and a unit-stride `A` is loaded and stored by vectors whatever the stride
of `x`. A workspace `ws` of [`syr_workspace_size`](@ref) bytes, which must
not alias `x` or `A`, lets `Vectorized` copy a strided `x` of the element
type of a unit-stride `A` of a BLAS type into it once, with the same bits:
without it, each column loads the strided elements of its rows again.
"""
function syr!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix)
    a = plain_scalar(:syr!, :α, α, x, A)
    return syr!(uplo, a, x, A, plain_algorithm(syr!, x, A))
end
function syr!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              alg::Algorithm)
    syr_checked!(:syr!, Val(false), uplo_flag(uplo), α, x, A, nothing, alg)
    return A
end
function syr!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              ws::Workspace)
    a = plain_scalar(:syr!, :α, α, x, A)
    return syr!(uplo, a, x, A, ws, plain_algorithm(syr!, x, A))
end
function syr!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              ws::Workspace, alg::Algorithm)
    syr_checked!(:syr!, Val(false), uplo_flag(uplo), α, x, A, ws, alg)
    return A
end
function her!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix)
    a = plain_scalar(:her!, :α, α, x, A)
    return her!(uplo, a, x, A, plain_algorithm(her!, x, A))
end
function her!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              alg::Algorithm)
    syr_checked!(:her!, Val(true), uplo_flag(uplo), α, x, A, nothing, alg)
    return A
end
function her!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              ws::Workspace)
    a = plain_scalar(:her!, :α, α, x, A)
    return her!(uplo, a, x, A, ws, plain_algorithm(her!, x, A))
end
function her!(uplo::AbstractChar, α::Number, x::AbstractVector, A::AbstractMatrix,
              ws::Workspace, alg::Algorithm)
    syr_checked!(:her!, Val(true), uplo_flag(uplo), α, x, A, ws, alg)
    return A
end

@doc (@doc syr!) her!

const SyrKernel = Union{typeof(syr!),typeof(her!)}

"""
    InnerBLAS.syr2!(uplo, α, x, y, A[, ws][, alg]) -> A
    InnerBLAS.her2!(uplo, α, x, y, A[, ws][, alg]) -> A

Overwrite the triangle `uplo` of `A` with the same triangle of
`A + α*x*transpose(y) + α*y*transpose(x)`, the symmetric rank-two update of
the BLAS `syr2`, or of `A + α*x*adjoint(y) + conj(α)*y*adjoint(x)`, the
Hermitian rank-two update of `her2`. `A` is `n × n` for `x` and `y` of
length `n`, and must not alias `x` or `y`; `uplo` selects the triangle as
in [`syr!`](@ref), and the other triangle is not read or written. `her2!`
for a real element type is `syr2!`.

The kernel computes in `T`, the promotion of the element types of `x`, `y`
and `A`, with `α` converted as in [`ger!`](@ref). Each element of the
triangle receives the two rank-one updates one after the other, each by the
element formula of `ger!`: `fma_axpy(α, scale(op(y[j]), x[i]), A[i, j])`,
then `fma_axpy(α', scale(op(x[j]), y[i]), ·)` with `α' = α` for `syr2!` and
`conj(α)` for `her2!`, where `op` conjugates for `her2!`; the diagonal of a
complex `her2!` then takes the rule of [`herk!`](@ref), the real part with
an imaginary part of positive zero. For an `A` of the compute type the bits
are those of two calls of `ger!` (`gerc!`) on the elements of the triangle;
an `A` of a narrower type, or a [`Widened`](@ref) call, rounds each element
to storage once, after the second update, where two calls round twice.

The quick paths, errors, algorithms and workspace are those of
[`syr!`](@ref), with a `DimensionMismatch` for lengths of `x` and `y` that
differ; the workspace holds a copy of each strided vector operand.
"""
function syr2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix)
    a = plain_scalar(:syr2!, :α, α, x, y, A)
    return syr2!(uplo, a, x, y, A, plain_algorithm(syr2!, x, y, A))
end
function syr2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, alg::Algorithm)
    syr2_checked!(:syr2!, Val(false), uplo_flag(uplo), α, x, y, A, nothing, alg)
    return A
end
function syr2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:syr2!, :α, α, x, y, A)
    return syr2!(uplo, a, x, y, A, ws, plain_algorithm(syr2!, x, y, A))
end
function syr2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, ws::Workspace,
               alg::Algorithm)
    syr2_checked!(:syr2!, Val(false), uplo_flag(uplo), α, x, y, A, ws, alg)
    return A
end
function her2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix)
    a = plain_scalar(:her2!, :α, α, x, y, A)
    return her2!(uplo, a, x, y, A, plain_algorithm(her2!, x, y, A))
end
function her2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, alg::Algorithm)
    syr2_checked!(:her2!, Val(true), uplo_flag(uplo), α, x, y, A, nothing, alg)
    return A
end
function her2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:her2!, :α, α, x, y, A)
    return her2!(uplo, a, x, y, A, ws, plain_algorithm(her2!, x, y, A))
end
function her2!(uplo::AbstractChar, α::Number, x::AbstractVector, y::AbstractVector,
               A::AbstractMatrix, ws::Workspace,
               alg::Algorithm)
    syr2_checked!(:her2!, Val(true), uplo_flag(uplo), α, x, y, A, ws, alg)
    return A
end

@doc (@doc syr2!) her2!

const Syr2Kernel = Union{typeof(syr2!),typeof(her2!)}

function syr2_checked!(kernel::Symbol, herm::Val, uplo::UpLo, α::Number, x::AbstractVector,
                       y::AbstractVector, A::AbstractMatrix, ws::Union{Workspace,Nothing},
                       alg::Algorithm, fast::Bool=false)
    check_arrays(kernel, x, y, A)
    n = check_syr2_dims(kernel, x, y, A)
    check_algorithm(kernel, alg, x, y, A)
    T = compute_type(alg, x, y, A)
    check_result_type(kernel, T, A, :A)
    αT = convert_scalar(kernel, :α, T, α)
    ws === nothing || check_workspace(kernel, ws, syr_workspace_size(T, n, alg))
    (n == 0 || exact_zero(αT)) && return nothing
    h = T <: Real ? Val(false) : herm
    if Sys.ARCH === :aarch64 && fast && h === Val(true) && T === ComplexF64 &&
       eltype(x) === eltype(y) === eltype(A) === T &&
       32 <= n <= 64 && layout(x, y, A) isa UnitStride
        GC.@preserve x y A hermitian_pair!(uplo, αT, address(UnitStride(), x),
                                           address(UnitStride(), y), ColumnAddress(A), n,
                                           Val(false))
        hermitian_diagonal!(A, n)
    elseif ws !== nothing && copies_vectors(alg, A, x, y)
        syr2_copied!(alg, uplo, h, αT, x, y, A, n, ws)
    else
        syr2_kernel!(alg, layout(x, y, A), uplo, h, αT, x, y, A, n)
    end
    return nothing
end

"""
    check_syr2_dims(kernel, x, y, A) -> n

Raise a `DimensionMismatch` unless `A` is `n × n` for `x` and `y` of length
`n`, and return `n`.
"""
function check_syr2_dims(kernel::Symbol, x::AbstractVector, y::AbstractVector,
                         A::AbstractMatrix)
    n = vector_length(x)
    ny = vector_length(y)
    n == ny && size(A) == (n, n) && return n
    throw_syr2_dims(kernel, size(A), n, ny)
end

@noinline throw_syr2_dims(kernel::Symbol, sa, n::Int, ny::Int) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $n, " *
                            "y has length $ny; A must be square with the common length"))

"""
    syr2_kernel!(alg, layout, uplo, herm, α, x, y, A, n)

Overwrite the triangle `uplo` of nonempty `A` of size `n × n` with that of
`A + α*x*op(y)ᵀ + α'*y*op(x)ᵀ` for nonzero `α` converted to the compute
type, where `op` conjugates and `α' = conj(α)` if `herm` is `Val(true)`,
in which case the diagonal is made real, and `α' = α` otherwise. Methods
are defined per algorithm and layout. Returns `nothing`.
"""
function syr2_kernel! end

# Check the arguments and run the selected kernel; the public entry point
# returns `A`. For a real type her! is syr!.
function syr_checked!(kernel::Symbol, herm::Val, uplo::UpLo, α::Number, x::AbstractVector,
                      A::AbstractMatrix, ws::Union{Workspace,Nothing}, alg::Algorithm)
    check_arrays(kernel, x, A)
    n = check_syr_dims(kernel, x, A)
    check_algorithm(kernel, alg, x, A)
    T = compute_type(alg, x, A)
    check_result_type(kernel, T, A, :A)
    αT = product_scalar(kernel, :α, T, α, herm)
    ws === nothing || check_workspace(kernel, ws, syr_workspace_size(T, n, alg))
    (n == 0 || exact_zero(αT)) && return nothing
    h = T <: Real ? Val(false) : herm
    if ws !== nothing && copies_vectors(alg, A, x)
        syr_copied!(alg, uplo, h, αT, x, A, n, ws)
    else
        syr_kernel!(alg, layout(x, A), uplo, h, αT, x, A, n)
    end
    return nothing
end

"""
    syr_workspace_size(T, n[, alg]) -> Int

The number of bytes of workspace that `syr!`, `her!`, `syr2!` and `her2!`
with the algorithm `alg` can use for vectors of length `n` in the compute
type `T`: for [`Vectorized`](@ref), copies of the two vector operands at
64-byte boundaries, `2 * (n * sizeof(T) + 63)` bytes, and 0 for the other
algorithms. The kernels run without a workspace and copy only a strided
vector operand of the element type of a unit-stride `A` of a BLAS type.
Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`. A
negative dimension or a byte count that does not fit `Int` raises an
`ArgumentError`, and an algorithm that the kernels reject for arrays of
element type `T` raises their `ArgumentError`.
"""
function syr_workspace_size(::Type{T}, n::Integer, alg::Algorithm=plain_algorithm()) where {T}
    n >= 0 || throw_workspace_dims(:syr_workspace_size, n, n)
    check_algorithm(:syr!, alg, NoElements{T}())
    alg isa Vectorized || return 0
    n <= (typemax(Int) ÷ 2 - 63) ÷ sizeof(T) || throw_workspace_dims(:syr_workspace_size, n, n)
    return 2 * (Int(n) * sizeof(T) + 63)
end

"""
    check_syr_dims(kernel, x, A) -> n

Raise a `DimensionMismatch` unless `A` is `n × n` for `x` of length `n`, and
return `n`.
"""
function check_syr_dims(kernel::Symbol, x::AbstractVector, A::AbstractMatrix)
    n = vector_length(x)
    size(A) == (n, n) && return n
    throw_syr_dims(kernel, size(A), n)
end

@noinline throw_syr_dims(kernel::Symbol, sa, n::Int) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), x has length $n; " *
                            "A must be square with the length of x"))

"""
    syr_kernel!(alg, layout, uplo, herm, α, x, A, n)

Overwrite the triangle `uplo` of nonempty `A` of size `n × n` with that of
`A + α*x*op(x)ᵀ` for nonzero `α` converted to the compute type, where `op`
conjugates `x` if `herm` is `Val(true)`, in which case `α` is real and the
diagonal is made real. Methods are defined per algorithm and layout.
Returns `nothing`.
"""
function syr_kernel! end
