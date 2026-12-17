"""
    InnerBLAS.sycong!(uploC, trans, uploA, α, A, U, β, C, ws[, alg]) -> C
    InnerBLAS.hecong!(uploC, trans, uploA, α, A, U, β, C, ws[, alg]) -> C

Update the selected triangle of `C` by a symmetric or Hermitian congruence:

- `sycong!`: `α*U*A*transpose(U) + β*C` for `trans = 'N'`, or
  `α*transpose(U)*A*U + β*C` for `'T'`.
- `hecong!`: `α*U*A*adjoint(U) + β*C` for `'N'`, or
  `α*adjoint(U)*A*U + β*C` for `'C'`.

`A` is `m × m`, `C` is `n × n`, and `U` is `n × m` for `'N'` or
`m × n` otherwise. `uploA` and `uploC`, each `'U'` or `'L'`, select the
stored triangles. The other triangles are not read or written. Symmetric
updates support complex symmetric matrices. Real arrays accept both `'T'`
and `'C'`, with the same result in both kernels.

Hermitian updates require real `α` and `β`, ignore imaginary diagonal
parts of `A` and `C`, and write a real diagonal. With `β == 0`, `C` is
not read. With `α == 0` or `m == 0`, scale the selected triangle by `β`
without reading `A` or `U`.

A call without an algorithm runs [`Fast`](@ref). The reproducible default composes [`symm!`](@ref) or [`hemm!`](@ref) with
[`gemmt!`](@ref): first compute `Y = U*A` for `'N'` or `Y = A*U`
otherwise, then apply the remaining factor into the selected triangle.
The intermediate uses the compute type. Panels of at most 256 output
columns (rows for `'N'`) limit its workspace; GEMM handles off-diagonal
panels with the same arithmetic. The result has the bits of the composed
calls, and their depths add in [`rounding_depth`](@ref). The work is
`2m²n + mn²` floating-point operations. For `trans = 'N'` with arrays of
one BLAS type, orders `m` and `n` of at most 64, and an algorithm that sums
the inner dimension in one block (`Unpacked`, or `m <= kc` for `Packed` and
`BySize`), the call computes the triangle with the register tiles of the
small [`Fast`](@ref) routes instead, except at the complex orders where Fast
composes: they compute `(U*A)*op(U)` in the same order, with the same bits,
without the entry checks and packing of the composed kernels.

`alg` accepts Reference, Unpacked, Packed, BySize, Tuned, Fast, or the
supported Widened forms of Reference and Fast. The default is that of
[`gemm!`](@ref); Tuned uses the profile's BySize algorithm. [`Fast`](@ref)
may choose direct register tiles for small orders, the ordinary composition,
or the split form below. Direct tiles compute the triangle in the left
association of [`gemm3!`](@ref), potentially changing the bits. Their bounds
cover both products. Use the workspace query rather than assuming a layout
or a particular Fast route.

[`Split`](@ref)`(inner)` writes `A = H + Hᴴ` (with transpose for a
symmetric update), where `H` contains the stored triangle and half the
diagonal. It computes `Y = H*U`, or `X = U*H` for `'N'`, with
[`trmm!`](@ref), then combines the two terms with [`her2k!`](@ref) or
[`syr2k!`](@ref). This explicit association uses `m²n + 2mn²` operations.
Halving is exact unless the result is subnormal, when it rounds in the
compute type; a widened algorithm halves in the wider type. Integer
compute types are rejected because odd diagonal entries have no integer
half. The error depth combines TRMM and rank-2k depths, using
`|H| + |H|ᴴ = |A|`.

The required byte workspace is given by [`sycong_workspace_size`](@ref)
with the same type, orientation, dimensions and algorithm. It must be
exclusive to the call and must not alias `A`, `U` or `C`. A non-bits
compute type such as BigFloat uses an allocated intermediate array because
its values cannot be stored in a byte workspace.

Raises `DimensionMismatch` for incompatible dimensions, and `ArgumentError`
for invalid flags, offset axes, nonconcrete element types, unsupported
algorithms, invalid scalar or output types, or a short workspace.
"""
function sycong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace)
    a = plain_scalar(:sycong!, :α, α, A, U, C)
    b = plain_scalar(:sycong!, :β, β, A, U, C)
    return sycong!(uploC, trans, uploA, a, A, U, b, C, ws, plain_algorithm(sycong!, A, U, C))
end
function sycong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm)
    return congruence_update!(:sycong!, Val(false), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, β, C, ws, alg)
end
function hecong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace)
    a = plain_scalar(:hecong!, :α, α, A, U, C)
    b = plain_scalar(:hecong!, :β, β, A, U, C)
    return hecong!(uploC, trans, uploA, a, A, U, b, C, ws, plain_algorithm(hecong!, A, U, C))
end
function hecong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm)
    return congruence_update!(:hecong!, Val(true), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, β, C, ws, alg)
end

@doc (@doc sycong!) hecong!

const SymmetricWrapper = Union{LinearAlgebra.Symmetric,LinearAlgebra.Hermitian}

"""
    InnerBLAS.congruence!(α, A, U, β, C, ws[, alg]) -> C

The congruence update of [`sycong!`](@ref) and [`hecong!`](@ref) with the
kind and the triangles taken from the wrappers of LinearAlgebra: `A` is a
`Symmetric` or `Hermitian` matrix, and `C` a wrapper of the same kind whose
triangle `C.uplo` of `parent(C)` is written. The update is
`α*transpose(U)*A*U + β*C` for a symmetric `A`, the flag form of `sycong!`
with `trans = 'T'`, and `α*adjoint(U)*A*U + β*C` for a Hermitian `A`, that
of `hecong!` with `'C'`. A `U` given as `transpose(V)` for a symmetric `A`
or as `adjoint(V)` for a Hermitian one gives `α*V*A*transpose(V) + β*C` or
`α*V*A*adjoint(V) + β*C`, the flag form with `'N'` on `V`; for a real `U`
either wrapper does. A real `A` takes the kind of `C`, and for real arrays
the two kinds are the same update.

The call is that of the flag form on `parent(A)`, `U` or `V`, and
`parent(C)`, with the triangles of the wrappers, and gives its bits. Its
workspace is that of the flag form ([`sycong_workspace_size`](@ref)). For a
basis wrapper reduced to the flag `'N'`, use `'N'` in that query as well;
the two orientations can require different workspace sizes. A call without `alg` runs [`Fast`](@ref). The reproducible default is the default of the flag form. Another wrapper of `U` is an ordinary matrix
of the flag form, read through its own indexing. Raises an `ArgumentError`
when a complex `C` is of the other kind than `A`, and the errors of the flag
form.
"""
function congruence!(α::Number, A::SymmetricWrapper, U::AbstractMatrix, β::Number,
                     C::SymmetricWrapper, ws::Workspace)
    f, basis, trans = congruence_form(A, U, C)
    f(C.uplo, trans, A.uplo, α, parent(A), basis, β, parent(C), ws)
    return C
end
function congruence!(α::Number, A::SymmetricWrapper, U::AbstractMatrix, β::Number,
                     C::SymmetricWrapper, ws::Workspace,
                     alg::Algorithm)
    f, basis, trans = congruence_form(A, U, C)
    f(C.uplo, trans, A.uplo, α, parent(A), basis, β, parent(C), ws, alg)
    return C
end
default_algorithm(::typeof(congruence!), A::AbstractMatrix, U::AbstractMatrix,
                  C::AbstractMatrix) = default_algorithm(sycong!, A, U, C)
array_kinds(::typeof(congruence!)) = (:matrix, :matrix, :matrix)

function congruence_form(A::SymmetricWrapper, U::AbstractMatrix, C::SymmetricWrapper)
    herm = eltype(A) <: Real ? C isa LinearAlgebra.Hermitian : A isa LinearAlgebra.Hermitian
    eltype(C) <: Complex && herm != (C isa LinearAlgebra.Hermitian) &&
        throw_congruence_kind(herm)
    basis, trans = congruence_basis(U, Val(herm))
    return (herm ? hecong! : sycong!), basis, trans
end

# The basis of a congruence wrapper and its flag: `transpose(V)` of a
# symmetric update and `adjoint(V)` of a Hermitian one, or either of a real
# `V`, take `'N'` on `V`; another `U` takes `'T'` or `'C'` on itself.
congruence_basis(U::AbstractMatrix, ::Val{herm}) where {herm} = (U, herm ? 'C' : 'T')
congruence_basis(U::Transpose, ::Val{false}) = (parent(U), 'N')
congruence_basis(U::Adjoint, ::Val{true}) = (parent(U), 'N')
congruence_basis(U::Transpose{<:Real}, ::Val{true}) = (parent(U), 'N')
congruence_basis(U::Adjoint{<:Real}, ::Val{false}) = (parent(U), 'N')

@noinline throw_congruence_kind(herm::Bool) =
    throw(ArgumentError("congruence!: C must be " * (herm ? "Hermitian" : "Symmetric") *
                        " for a " * (herm ? "Hermitian" : "symmetric") * " update of a " *
                        "complex element type"))

const CongruenceKernel = Union{typeof(sycong!),typeof(hecong!)}

# The flag of a congruence: whether U multiplies A from the left, `'N'`, or
# its transpose or adjoint from the right; a complex type takes `'T'` for
# sycong! and `'C'` for hecong!.
function congruence_flag(kernel::Symbol, ::Val{herm}, c::AbstractChar,
                         ::Type{T}) where {herm,T}
    f = op_flag(c, T)
    T <: Complex && f isa (herm ? Trans : ConjTrans) && throw_congruence_flag(kernel, c, herm)
    return f
end

@noinline throw_congruence_flag(kernel::Symbol, c::AbstractChar, herm::Bool) =
    throw(ArgumentError("$kernel: the flag $(repr(c)) is not defined for a complex type; " *
                        "use 'N' or $(herm ? "'C'" : "'T'")"))

@inline function congruence_entry(kernel, herm, trans, α, A, U, β, C, alg)
    check_arrays(kernel, A, U, C)
    left = !(congruence_flag(kernel, herm, trans, eltype(U)) isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C)
    T = compute_type(alg, A, U, C)
    check_result_type(kernel, T, C, :C)
    return left, m, n, T, product_scalar(kernel, :α, T, α, herm),
           product_scalar(kernel, :β, T, β, herm)
end

function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                            β::Number, C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    f = herm === Val(true) ? hecong! : sycong!
    alg, policy = congruence_algorithms(f, alg, A, U, C)
    left, m, n, T, αT, βT = congruence_entry(kernel, herm, trans, α, A, U, β, C, alg)
    check_congruence_algorithm(kernel, inner_algorithm(alg), A, U, C)
    alg isa Split && check_split_type(kernel, T)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, policy))
    # Preserve an explicit Split across the driver boundary so inference can
    # skip the panel and small-matrix kernels. Fast still selects by shape.
    route = alg isa Split ? Val(:split) : congruence_small_route(alg, T, left, m, n)
    return congruence_kernel!(T, herm, uploC, uploA, αT, A, U, βT, C, ws,
                              inner_algorithm(alg), route, left, m, n, CONGRUENCE_PANEL)
end

# The algorithm of the composed kernels.
inner_algorithm(alg::Algorithm) = alg
inner_algorithm(alg::Split) = alg.inner

@noinline check_split_type(kernel::Symbol, ::Type{T}) where {T} =
    real(T) <: AbstractFloat ||
    throw(ArgumentError("$kernel: Split halves the diagonal of A and needs a " *
                        "floating-point compute type, got $T"))

# The orders m of A and n of C, with U of m × n (left) or n × m and a second
# basis V of the size of U.
function check_congruence_dims(kernel::Symbol, left::Bool, A::AbstractMatrix,
                               U::AbstractMatrix, C::AbstractMatrix, V::AbstractMatrix=U)
    m, n = size(A, 1), size(C, 1)
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m))) ||
        throw_congruence_dims(kernel, size(A), size(U), size(C), left)
    size(V) == size(U) || throw(DimensionMismatch(
        "$kernel: V has size $(size(V)), expected $(size(U)) to match U"))
    return m, n
end
@noinline throw_congruence_dims(kernel::Symbol, sa, su, sc, left::Bool) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), U has size " *
                            "$(su[1]) × $(su[2]), C has size $(sc[1]) × $(sc[2]); A and C " *
                            "must be square and U " * (left ? "m × n" : "n × m") *
                            " for A of order m and C of order n"))

# The algorithms of both composed kernels.
check_congruence_algorithm(kernel::Symbol, alg::ReferenceAlgorithm,
                           arrays::AbstractArray...) = check_reference_elements(alg, arrays...)
check_congruence_algorithm(kernel::Symbol, ::Union{Unpacked,Packed,BySize},
                           arrays::AbstractArray...) = check_vectorized(kernel, arrays...)
check_congruence_algorithm(kernel::Symbol, alg::Algorithm, arrays::AbstractArray...) =
    throw_algorithm(kernel, alg)

default_algorithm(::CongruenceKernel, ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::CongruenceKernel, A::AbstractMatrix{T}, U::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::CongruenceKernel) = (:matrix, :matrix, :matrix)

# A mixed-type Fast call uses reference arithmetic but still promises the
# workspace size of the requested policy. Other calls use the resolved size.
function congruence_algorithms(f, alg::Algorithm, arrays...)
    resolved = reference_precision(alg)
    return resolved, resolved
end
