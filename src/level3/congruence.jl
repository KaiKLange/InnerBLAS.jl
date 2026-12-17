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
    alg = reference_precision(alg)
    left, m, n, T, αT, βT = congruence_entry(kernel, herm, trans, α, A, U, β, C, alg)
    check_congruence_algorithm(kernel, inner_algorithm(alg), A, U, C)
    alg isa Split && check_split_type(kernel, T)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(inner_algorithm(alg), h, uploC, C, βT, n)
        return C
    end
    route = alg isa Split ? :split : congruence_small_route(alg, T, left, m, n)
    if route === :split || route === :composition
        # The composed kernels take the canonical operands, so that every
        # array type of a BLAS element type shares their compiled instances.
        GC.@preserve A U C ws begin
            a, u, c = canonical_matrix(A), canonical_matrix(U), canonical_matrix(C)
            if alg isa Split
                split_congruence!(T, h, left, uploC, uploA, αT, a, u, βT, c, ws, alg.inner,
                                  m, n)
            else
                panel_congruence!(T, h, left, uploC, uploA, αT, a, u, βT, c, ws, alg, m, n,
                                  CONGRUENCE_PANEL)
            end
        end
    else
        # The small routes call no composed kernel; their loops on the arrays
        # themselves are up to 10 ns faster at order 2.
        GC.@preserve ws small_congruence!(route, h, left, uploC, uploA, αT, A, U, βT, C, ws,
                                          m, n)
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
end

# The small route of `congruence_fast_route` that a call with the algorithm
# `alg` takes, or `:composition`. For `trans = 'N'` the small routes compute
# `(U*A)*op(U)`, the association of the composition, and each element of Y
# and of C from zero over all `m` steps of the inner dimension, as the
# reference kernel of `gemm!`. So does the composition when `alg` sums the
# inner dimension in one block: `Unpacked` always, and `Packed` and `BySize`
# for `m <= kc`. The route then gives the bits of the composition without
# the entry checks, workspace queries and packing of the composed kernels.
# `alg` accepts only arrays of one BLAS type `T`.
function congruence_small_route(alg::Union{Unpacked,Packed,BySize}, ::Type{T}, left::Bool,
                                m::Int, n::Int) where {T}
    (left || max(m, n) > CONGRUENCE_FAST_ORDER || m > congruence_inner_block(alg)) &&
        return :composition
    return congruence_fast_route(T, false, m, n)
end
congruence_small_route(::Algorithm, ::Type, ::Bool, ::Int, ::Int) = :composition

# The steps of the inner dimension that `alg` sums in one block.
congruence_inner_block(::Unpacked) = typemax(Int)
congruence_inner_block(alg::Packed) = alg.kc
congruence_inner_block(alg::BySize) = alg.packed.kc

# The composition in panels of `panel` columns of C (rows for U on the
# right), with the part of Y of one panel at the start of the workspace.
function panel_congruence!(::Type{T}, h::Val, left::Bool, uploC::UpLo, uploA::UpLo, αT,
                           A::AbstractMatrix, U::AbstractMatrix, βT, C::AbstractMatrix,
                           ws::Workspace, alg::Algorithm, m::Int, n::Int,
                           panel::Int) where {T}
    b = min(n, panel)
    Y, rest = congruence_buffers(T, ws, m, b, left)
    ua = uploA isa Upper ? 'U' : 'L'
    uc = uploC isa Upper ? 'U' : 'L'
    product = h === Val(true) ? hemm! : symm!
    t = h === Val(true) ? 'C' : 'T'
    # One panel takes views of the same types as several panels, so that a
    # call compiles the composed kernels for one set of array types.
    if b == n
        congruence_panel!(product, t, left, uc, ua, αT, A, U, βT, C, Y, rest, alg, 1, n, n)
        return nothing
    end
    for j in 1:b:n
        l = min(j + b - 1, n)
        # A shorter last panel takes the first elements of the workspace of Y
        # as a matrix of its own size.
        Yp = l - j + 1 == b ? Y : first(congruence_buffers(T, ws, m, l - j + 1, left))
        congruence_panel!(product, t, left, uc, ua, αT, A, U, βT, C, Yp, rest, alg, j, l, n)
    end
    return nothing
end

# The algorithm of the composed kernels.
inner_algorithm(alg::Algorithm) = alg
inner_algorithm(alg::Split) = alg.inner

@noinline check_split_type(kernel::Symbol, ::Type{T}) where {T} =
    real(T) <: AbstractFloat ||
    throw(ArgumentError("$kernel: Split halves the diagonal of A and needs a " *
                        "floating-point compute type, got $T"))

# The split congruence: H, the triangle `uploA` of A with its diagonal halved
# in the compute type, the real part for a Hermitian A, at the first 64-byte
# boundary of the workspace; Y = H*U (U on the left) or X = U*H by `trmm!` on
# a copy of U in the compute type after it; and the triangle of
# α*(op(U)*Y + op(Y)*U) + β*C or α*(X*op(U) + U*op(X)) + β*C by `her2k!` or
# `syr2k!`, which pass the bits of `trmm!` and the rank-2k product. `p` is the
# algorithm of `trmm!`; a Fast policy with a profile passes the profile's
# `BySize`, which gives the bits of the default.
function split_congruence!(::Type{T}, h::Val, left::Bool, uploC::UpLo, uploA::UpLo, αT,
                           A::AbstractMatrix, U::AbstractMatrix, βT, C::AbstractMatrix,
                           ws::Workspace, inner::Algorithm, m::Int, n::Int,
                           p::Algorithm=triangular_product_algorithm(inner, T)) where {T}
    H, Y, rest = split_buffers(T, ws, m, n, left)
    lower = uploA isa Lower
    for j in 1:m
        copy_column!(H, A, j, lower ? ((j + 1):m) : (1:(j - 1)))
        a = convert(T, @inbounds A[j, j])
        @inbounds H[j, j] = (h === Val(true) ? real(a) : a) / 2
    end
    for j in axes(U, 2)
        copy_column!(Y, U, j, axes(U, 1))
    end
    ua = lower ? 'L' : 'U'
    uc = uploC isa Upper ? 'U' : 'L'
    o = one(real(T))
    rank_2k = h === Val(true) ? her2k! : syr2k!
    if left
        trmm!('L', ua, 'N', 'N', o, H, Y, rest, p)
        rank_2k(uc, h === Val(true) ? 'C' : 'T', αT, U, Y, βT, C, rest, inner)
    else
        trmm!('R', ua, 'N', 'N', o, H, Y, rest, p)
        rank_2k(uc, 'N', αT, Y, U, βT, C, rest, inner)
    end
    return nothing
end

# Copy a column range of S into W, converting to W's compute type.
# For bits types, pointer stores expose that W and S do not alias, allowing
# vectorization. The caller must keep the backing workspace alive.
@inline function copy_column!(W::AbstractMatrix{T}, S::AbstractMatrix, j::Int,
                              rows::AbstractUnitRange) where {T}
    if W isa Matrix
        @inbounds for i in rows
            W[i, j] = convert(T, S[i, j])
        end
    else
        p = pointer(W) + (j - 1) * size(W, 1) * sizeof(T) - sizeof(T)
        @inbounds @simd ivdep for i in rows
            unsafe_store!(p + i * sizeof(T), convert(T, S[i, j]))
        end
    end
    return nothing
end

# H of m × m and Y of the size of U in the compute type, each at a 64-byte
# boundary, and the rest of the workspace.
@inline function split_buffers(::Type{T}, ws::Workspace, m::Int, n::Int,
                               left::Bool) where {T}
    H, remaining = workspace_buffer(T, ws, m, m)
    Y, rest = congruence_buffers(T, remaining, m, n, left)
    return (H, Y, rest)
end

# The columns `j:l` of C for U on the left, or its rows for U on the right:
# their part `Y` of the intermediate, `A*U[:, j:l]` or `U[j:l, :]*A`, and
# then the triangle of the diagonal block by `gemmt!` and the rest of the
# columns or rows in the triangle by `gemm!`. Each element of C receives the
# operations of `gemmt!` on the whole of Y, the bits of `gemm!` with the
# same flags and inner dimension. Every view takes two ranges, so that the
# parts of U and of C have one type.
function congruence_panel!(product::F, t::Char, left::Bool, uc::Char, ua::Char, αT, A, U,
                           βT, C, Y, rest, alg::Algorithm, j::Int, l::Int,
                           n::Int) where {F}
    J = j:l
    upper = uc == 'U'
    # The other columns (left) or rows (right) of the panel in the triangle.
    K = upper == left ? (1:(j - 1)) : ((l + 1):n)
    M = 1:size(A, 1)
    # The ranges lie within the checked dimensions of U and C.
    CJ = @inbounds view(C, J, J)
    if left
        congruence_block!(product, t, true, uc, ua, αT, A, (@inbounds view(U, M, J)), βT, CJ,
                          Y, rest, alg)
        isempty(K) ||
            gemm!(t, 'N', αT, (@inbounds view(U, M, K)), Y, βT, (@inbounds view(C, K, J)),
                  rest, alg)
    else
        congruence_block!(product, t, false, uc, ua, αT, A, (@inbounds view(U, J, M)), βT, CJ,
                          Y, rest, alg)
        isempty(K) ||
            gemm!('N', t, αT, Y, (@inbounds view(U, K, M)), βT, (@inbounds view(C, J, K)),
                  rest, alg)
    end
    return nothing
end

# The part `Y = A*U` (left) or `Y = U*A` of the intermediate of the basis
# `U` of a diagonal block of C, and the triangle `uc` of that block by
# `gemmt!`.
function congruence_block!(product::F, t::Char, left::Bool, uc::Char, ua::Char, αT, A, U,
                           βT, C, Y, rest, alg::Algorithm) where {F}
    o, z = one(real(eltype(Y))), zero(real(eltype(Y)))
    if left
        product('L', ua, o, A, U, z, Y, rest, alg)
        gemmt!(uc, t, 'N', αT, U, Y, βT, C, rest, alg)
    else
        product('R', ua, o, A, U, z, Y, rest, alg)
        gemmt!(uc, 'N', t, αT, Y, U, βT, C, rest, alg)
    end
    return nothing
end

"""
    CONGRUENCE_PANEL

The number of columns of `C`, or of its rows for `trans = 'N'`, that
`sycong!` and `hecong!` take per panel: the intermediate holds the panel's
part of `Y`, `m × 256` elements, instead of all of `Y`. The panel changes
neither the inner dimension nor its blocks, so the bits do not depend on it.
"""
const CONGRUENCE_PANEL = 256

# The orders m of A and n of C, with U of m × n (left) or n × m and a second
# basis V of the size of U.
function check_congruence_dims(kernel::Symbol, left::Bool, A::AbstractMatrix,
                               U::AbstractMatrix, C::AbstractMatrix, V::AbstractMatrix=U)
    m, n = size(A, 1), size(C, 1)
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m))) || throw_congruence_dims(kernel, size(A), size(U), size(C), left)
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

# The intermediate Y in the compute type, `m × n` for U on the left and
# `n × m` otherwise, at the first 64-byte boundary of the workspace, and the
# rest of the workspace for the composed kernels after it.
@inline function congruence_buffers(::Type{T}, ws::Workspace, m::Int, n::Int,
                                    left::Bool) where {T}
    return workspace_buffer(T, ws, left ? m : n, left ? n : m)
end

"""
    sycong_workspace_size(T, trans, m, n[, alg]) -> Int

The number of bytes of workspace that `sycong!` and `hecong!` with the
algorithm `alg` need for `A` of order `m` and `C` of order `n` in the
compute type `T`: the part of the intermediate `Y` of one panel, `m b`
elements of `T` for `b = min(n, 256)` (`CONGRUENCE_PANEL`), at a 64-byte
boundary, and after it the largest of the workspaces of the composed
`symm!` (`symm_workspace_size`), `gemmt!` (`gemmt_workspace_size`) and
`gemm!` (`gemm_workspace_size`) on the panel, and for the calls with `'N'`
that take the register tiles, at least the bytes of the tiles. Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the default algorithm for arrays of element type `T`. Negative
dimensions or a byte count above `typemax(Int)` raise an `ArgumentError`, as
does an algorithm that the kernels do not accept.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    alg isa Split && return split_workspace_size(T, trans, m, n, alg)
    bytes = panel_workspace_size(T, trans, m, n, alg, CONGRUENCE_PANEL)
    # The small routes take orders up to 64; larger orders, including those
    # beyond Int, take the composition.
    (is_blas_type(T) && m <= typemax(Int) && n <= typemax(Int)) || return bytes
    route = congruence_small_route(alg, T, !(op_flag(trans, T) isa NoTrans), Int(m), Int(n))
    route === :composition && return bytes
    return max(bytes, small_congruence_bytes(T, route, Int(m), Int(n)))
end

# The composition in panels of `panel` columns or rows of C.
function panel_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::Algorithm, panel::Int) where {T}
    check_congruence_algorithm(:sycong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    b = min(n, panel)
    # A query is monotone in the dimensions, so the largest panel shapes
    # bound every panel.
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : b, left ? b : m, alg),
                gemmt_workspace_size(T, b, m, alg),
                gemm_workspace_size(T, left ? n : b, left ? b : n, m, alg))
    total = intermediate_bytes(T, m, b) + inner
    total <= typemax(Int) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return Int(total)
end

# The split congruence: H of m² and Y of m n elements of the compute type,
# each at a 64-byte boundary, and the larger of the workspaces of `trmm!`
# and of the rank-2k product, with `p` as the algorithm of `trmm!`.
function split_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                              alg::Split,
                              p::Algorithm=triangular_product_algorithm(alg.inner,
                                                                        widened(alg, T))) where {T}
    check_congruence_algorithm(:sycong!, alg.inner, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    S = widened(alg, T)
    inner = max(trmm_workspace_size(S, left ? 'L' : 'R', left ? m : n, left ? n : m, p),
                gemmt_workspace_size(S, n, m, alg.inner))
    total = intermediate_bytes(S, m, m) + intermediate_bytes(S, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:sycong_workspace_size, m, n)
    return Int(total)
end

"""
    sy2cong_workspace_size(T, trans, m, n[, alg]) -> Int

The number of bytes of workspace that `sy2cong!` and `he2cong!` with the
algorithm `alg` need for `A` of order `m` and `C` of order `n` in the
compute type `T`: the intermediate of `m n` elements of `T` at a 64-byte
boundary, and after it the larger of the workspaces of the composed `symm!`
(`symm_workspace_size`) and `syr2k!` (`gemmt_workspace_size`). The rules of
[`sycong_workspace_size`](@ref) apply.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                                alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sy2cong_workspace_size, m, n)
    check_congruence_algorithm(:sy2cong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : n, left ? n : m, alg),
                gemmt_workspace_size(T, n, m, alg))
    total = intermediate_bytes(T, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:sy2cong_workspace_size, m, n)
    return Int(total)
end

default_algorithm(::CongruenceKernel, ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::CongruenceKernel, A::AbstractMatrix{T}, U::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::CongruenceKernel) = (:matrix, :matrix, :matrix)

# The depth of the composition: that of the product Y and that of gemmt! on
# Y with inner dimension m; the error of Y reaches C through |op(U)|, and the
# two bounds compose to γ(D1 + D2).
function rounding_depth(::CongruenceKernel, alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    return checked_depth_sum(rounding_depth(symm!, alg, T, m, n, m),
                             rounding_depth(gemmt!, alg, T, n, m))
end
# The split congruence: that of `trmm!` of order m and that of the rank-2k
# product with inner dimension m; |H| + |H|ᴴ = |A| elementwise, so the bound
# keeps the form of the composition. The halving is exact unless its result
# is subnormal.
function rounding_depth(::CongruenceKernel, alg::Split, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    p = triangular_product_algorithm(alg.inner, T)
    return checked_depth_sum(rounding_depth(trmm!, p, T, m),
                             rounding_depth(syr2k!, alg.inner, T, n, m))
end

"""
    InnerBLAS.pocong!(uploC, uploF, α, F, U, β, C, ws[, alg]) -> C

The inverse congruence of the triangle `uploC` of `C`,
`α*adjoint(U)*inv(A)*U + β*C`, for the Hermitian positive definite `A`
given by its Cholesky factor `F` in the triangle `uploF` of an `m × m`
matrix, as [`potrf!`](@ref) leaves it: `A = F*adjoint(F)` for `'L'` and
`A = adjoint(F)*F` for `'U'`. `U` is `m × n` and `C` is `n × n`; for a
real type the adjoints are transposes. This is the Schur-complement update
`C - Uᴴ A⁻¹ U` with `α = -1`, without forming the inverse.

The update is `Y = F⁻¹ U` (`'L'`) or `Y = F⁻ᴴ U` (`'U'`) by
[`trsm!`](@ref) on a copy of `U` in the compute type in the workspace,
and the triangle of `α*Yᴴ*Y + β*C` by [`herk!`](@ref) with the algorithm
`alg`, so each element has the bits of these calls; `α` and `β` are real,
the diagonal of `C` is real, and only the triangle `uploC` is written.
With `β == 0`, `C` is not read; with `α == 0` or `m == 0`, the triangle is
`β*C` and `F` and `U` are not read. The workspace, of at least
[`pocong_workspace_size`](@ref)`(T, m, n, alg)` bytes, holds `Y` and the
workspaces of the two kernels; it is required and must be exclusive to the
call. `alg` is an algorithm of `herk!` and of `trsm!` with the same
parameters: `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`, `Unpacked`, `Packed`,
`BySize` or `Fast()`, a call without it runs [`Fast`](@ref), and the reproducible default is [`default_algorithm(pocong!, F, U, C)`](@ref
default_algorithm), that of `gemm!`. The depth is that of the solve plus
that of the product ([`rounding_depth`](@ref)`(pocong!, alg, T, m, n)`).

Raises a `DimensionMismatch` unless the sizes fit, and the errors of
`trsm!` and `herk!`, with a workspace of fewer bytes than the query.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function pocong!(uploC::AbstractChar, uploF::AbstractChar, α::Number, F::AbstractMatrix,
                 U::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:pocong!, :α, α, F, U, C)
    b = plain_scalar(:pocong!, :β, β, F, U, C)
    return pocong!(uploC, uploF, a, F, U, b, C, ws, plain_algorithm(pocong!, F, U, C))
end
function pocong!(uploC::AbstractChar, uploF::AbstractChar, α::Number, F::AbstractMatrix,
                 U::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                 alg::Algorithm)
    alg = reference_precision(alg)
    lowerC = uplo_flag(uploC) isa Lower
    lowerF = uplo_flag(uploF) isa Lower
    check_arrays(:pocong!, F, U, C)
    m, n = check_congruence_dims(:pocong!, true, F, U, C)
    check_congruence_algorithm(:pocong!, alg, F, U, C)
    T = compute_type(alg, F, U, C)
    solve_supported(T) || throw_solve_type(:pocong!, T)
    check_result_type(:pocong!, T, C, :C)
    αT = product_scalar(:pocong!, :α, T, α)
    βT = product_scalar(:pocong!, :β, T, β)
    check_workspace(:pocong!, ws, pocong_workspace_size(T, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : Val(true)
    uc = lowerC ? Lower() : Upper()
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uc, C, βT, n)
        return C
    end
    GC.@preserve F U C ws begin
        f, c = canonical_matrix(F), canonical_matrix(C)
        Y, rest = congruence_buffers(T, ws, m, n, true)
        copy_converted!(Y, U, m, n)
        t = T <: Complex ? 'C' : 'T'
        if lowerF
            trsm!('L', 'L', 'N', 'N', one(real(T)), f, Y, rest, solve_algorithm(alg))
        else
            trsm!('L', 'U', t, 'N', one(real(T)), f, Y, rest, solve_algorithm(alg))
        end
        rank_k = T <: Complex ? herk! : syrk!
        rank_k(lowerC ? 'L' : 'U', t, αT, Y, βT, c, rest, alg)
    end
    return C
end

# The algorithm of trsm! with the parameters of a product algorithm: the
# same algorithm for one side.
solve_algorithm(alg::Algorithm) = alg

"""
    pocong_workspace_size(T, m, n[, alg]) -> Int

The bytes of workspace of `pocong!` for a factor of order `m` and `C` of
order `n` in the compute type `T`: the copy `Y` of `U`, `m n` elements of
`T` at a 64-byte boundary, and after it the larger of the workspaces of
`trsm!` for the left side (`trsm_workspace_size`) and of `herk!`
(`syrk_workspace_size`). The rules of `sycong_workspace_size` apply.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function pocong_workspace_size(::Type{T}, m::Integer, n::Integer,
                               alg::Algorithm=plain_algorithm()) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:pocong_workspace_size, m, n)
    check_congruence_algorithm(:pocong!, alg, NoElements{T}())
    inner = max(trsm_workspace_size(T, 'L', m, n, solve_algorithm(alg)),
                syrk_workspace_size(T, n, m, alg))
    total = intermediate_bytes(T, m, n) + inner
    total <= typemax(Int) || throw_workspace_dims(:pocong_workspace_size, m, n)
    return Int(total)
end

default_algorithm(::typeof(pocong!), ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix) =
    Reference()
default_algorithm(::typeof(pocong!), F::AbstractMatrix{T}, U::AbstractMatrix{T},
                  C::AbstractMatrix{T}) where {T<:BlasFloat} = default_gemm(T)
array_kinds(::typeof(pocong!)) = (:matrix, :matrix, :matrix)

function rounding_depth(::typeof(pocong!), alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    return checked_depth_sum(rounding_depth(trsm!, solve_algorithm(alg), T, m),
                             rounding_depth(syrk!, alg, T, n, m))
end

"""
    InnerBLAS.sy2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws[, alg]) -> C
    InnerBLAS.he2cong!(uploC, trans, uploA, α, A, U, V, β, C, ws[, alg]) -> C

The paired congruence update of the triangle `uploC` of `C`, the cross
terms of a congruence, such as its tangent `d(Uᴴ A U) = dUᴴ A U + Uᴴ A dU`
for a fixed `A`: for `trans = 'C'` with `he2cong!`,
`α*adjoint(V)*A*U + conj(α)*adjoint(U)*A*V + β*C`, and for `'N'`,
`α*V*A*adjoint(U) + conj(α)*U*A*adjoint(V) + β*C`, with `A` Hermitian and
real `β`; `sy2cong!` takes transposes, `'T'` and `'N'`, and `α` for both
terms, with `A` symmetric. `A` is `m × m` and given by its triangle
`uploA`; `U` and `V` are `m × n` (`'T'`, `'C'`) or `n × m` (`'N'`), and `C`
is `n × n`.

The update is `Y = A*U` (`'T'`, `'C'`) or `X = V*A` (`'N'`) by
[`symm!`](@ref) or [`hemm!`](@ref) into the workspace, and the triangle of
[`syr2k!`](@ref) or [`her2k!`](@ref) on `(V, Y)` or `(X, U)` with the
algorithm `alg`, with the bits of these calls and the sum of their depths;
`he2cong!` writes a real diagonal. The quick paths are those of
`sycong!`. The workspace, of [`sy2cong_workspace_size`](@ref)`(T, trans,
m, n, alg)` bytes, is required. `alg` is an algorithm of `symm!` and
`syr2k!`; a call without it runs [`Fast`](@ref), and the reproducible default is that of `gemm!`.

Raises the errors of `sycong!`, with a `DimensionMismatch` unless `U` and
`V` have the same size.
"""
function sy2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:sy2cong!, :α, α, A, U, V, C)
    b = plain_scalar(:sy2cong!, :β, β, A, U, V, C)
    return sy2cong!(uploC, trans, uploA, a, A, U, V, b, C, ws,
                    plain_algorithm(sy2cong!, A, U, V, C))
end
function sy2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm)
    return paired_congruence!(:sy2cong!, Val(false), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, V, β, C, ws, alg)
end
function he2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:he2cong!, :α, α, A, U, V, C)
    b = plain_scalar(:he2cong!, :β, β, A, U, V, C)
    return he2cong!(uploC, trans, uploA, a, A, U, V, b, C, ws,
                    plain_algorithm(he2cong!, A, U, V, C))
end
function he2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm)
    return paired_congruence!(:he2cong!, Val(true), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, V, β, C, ws, alg)
end

@doc (@doc sy2cong!) he2cong!

const PairedCongruenceKernel = Union{typeof(sy2cong!),typeof(he2cong!)}

function paired_congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                            V::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                            alg::Algorithm)
    alg = reference_precision(alg)
    check_arrays(kernel, A, U, V, C)
    fu = congruence_flag(kernel, herm, trans, promote_type(eltype(U), eltype(V)))
    left = !(fu isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C, V)
    check_congruence_algorithm(kernel, alg, A, U, V, C)
    T = compute_type(alg, A, U, V, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, α)
    βT = product_scalar(kernel, :β, T, β, herm)
    check_workspace(kernel, ws, sy2cong_workspace_size(T, trans, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uploC, C, βT, n)
        return C
    end
    GC.@preserve A U V C ws begin
        a, u, v, c = canonical_matrix(A), canonical_matrix(U), canonical_matrix(V),
                     canonical_matrix(C)
        Y, rest = congruence_buffers(T, ws, m, n, left)
        ua = uploA isa Upper ? 'U' : 'L'
        uc = uploC isa Upper ? 'U' : 'L'
        product = h === Val(true) ? hemm! : symm!
        rank_2k = h === Val(true) ? her2k! : syr2k!
        o, z = one(real(T)), zero(real(T))
        if left
            product('L', ua, o, a, u, z, Y, rest, alg)
            rank_2k(uc, h === Val(true) ? 'C' : 'T', αT, v, Y, βT, c, rest, alg)
        else
            product('R', ua, o, a, v, z, Y, rest, alg)
            rank_2k(uc, 'N', αT, Y, u, βT, c, rest, alg)
        end
    end
    return C
end

default_algorithm(::PairedCongruenceKernel, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::PairedCongruenceKernel, A::AbstractMatrix{T}, U::AbstractMatrix{T},
                  V::AbstractMatrix{T}, C::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::PairedCongruenceKernel) = (:matrix, :matrix, :matrix, :matrix)

function rounding_depth(::PairedCongruenceKernel, alg::Algorithm, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    return checked_depth_sum(rounding_depth(symm!, alg, T, m, n, m),
                             rounding_depth(syr2k!, alg, T, n, m))
end
