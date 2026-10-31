"""
    InnerBLAS.sycong!(uploC, trans, uploA, α, A, U, β, C, ws[, alg]) -> C
    InnerBLAS.hecong!(uploC, trans, uploA, α, A, U, β, C, ws[, alg]) -> C

The congruence update of the triangle `uploC` of `C`, `'U'` or `'L'`:
`α*U*A*transpose(U) + β*C` for `trans = 'N'` and
`α*transpose(U)*A*U + β*C` for `trans = 'T'` with `sycong!`, where `A` is
symmetric, also a complex symmetric `A`, and `α*U*A*adjoint(U) + β*C` for
`'N'` and `α*adjoint(U)*A*U + β*C` for `trans = 'C'` with `hecong!`, where
`A` is Hermitian. `A` is given by its triangle `uploA`, the other triangle
not read and the imaginary part of the diagonal of a Hermitian `A` not
read. `A` is `m × m`, `C` is `n × n`, and `U` is `n × m` for `'N'` and
`m × n` otherwise; a real element type accepts `'T'` and `'C'` for both
kernels, which are then one.

Only the triangle `uploC` of `C` is computed and written, so the result is
exactly symmetric or Hermitian as that triangle states it; `hecong!` takes
a real `α` and `β`, and writes a real diagonal, ignoring the imaginary part
of the diagonal of `C`. With `β == 0`, `C` is not read; with `α == 0` or
`m == 0`, the triangle is `β*C` and `A` and `U` are not read.

The update is the composition of two kernels with the algorithm `alg`: `Y
= A*op(U)` (`'T'`/`'C'`) or `Y = U*A` (`'N'`) by [`symm!`](@ref) or
[`hemm!`](@ref) into an `m × n` or `n × m` matrix `Y` of the compute type,
and the triangle of `α*op(U)*Y + β*C` or `α*Y*op(U) + β*C` by
[`gemmt!`](@ref), so each element has the bits of these two calls and the
error bound of their depths added
([`rounding_depth`](@ref)`(sycong!, alg, T, m, n)`). The products cost
`2m²n + mn²` flops. The workspace `ws`, of at least
[`sycong_workspace_size`](@ref)`(T, trans, m, n, alg)` bytes, holds the
part of `Y` of up to 256 columns of `C` (rows for `'N'`) at a time, which
the call computes and applies panel by panel with [`gemm!`](@ref) beside
the triangle of the panel, with the same bits, and the workspace of the
kernels; it is required, must be exclusive to the
call and must not alias `A`, `U` or `C`. `alg` is an algorithm of `symm!`
and `gemmt!`: `Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`, `Unpacked`,
`Packed`, `BySize`, `Fast()` or [`Tuned`](@ref)`()`, which stands for the
`BySize` of the profile and gives the bits of the default (on a Xeon W-2145
at `m = n` from 64 to 1024, 0.76 to 0.78 times the time of the default for
`Float64`, 0.75 to 0.89 for `Float32` and 0.47 to 0.54 for `hecong!` on
`ComplexF64`); it defaults to
[`default_algorithm(sycong!, A, U, C)`](@ref default_algorithm), that of
`gemm!`.

With `Fast()`, arrays of one BLAS element type and orders `m` and `n` of at
most 64 take routes without the entry checks of the composed kernels. Two
give the bits of the default: for both orders at most 2, the loops of the
reference kernels of the composition on the triangle of `A`, and for a
complex type with `n >= a` and `m >= b`, or `n >= c` and `m >= d`, the
composition, with `(a, b, c, d)` of `(31, 44, 47, 24)` for `ComplexF32`
with `trans = 'N'`, `(36, 40, 47, 31)` with `'T'` or `'C'`,
`(47, 44, 64, 24)` for `ComplexF64` with `'N'` and `(31, 52, 47, 31)` with
`'T'` or `'C'`. The other orders take tiles with other bits: the triangle of
[`gemm3!`](@ref) with the order `'L'`, `(op(U)*A)*U` for `'T'` and `'C'`
and `(U*A)*op(U)` for `'N'`, on the dense matrix of `A` with the default
algorithm, bit for bit, with a real diagonal for `hecong!`. The tiles, of
the vectors and columns of the unpacked default `gemm!`, read `A` from its
triangle as the broadcast operand of the first product, from a dense copy for an `A` without
unit-stride columns, and compute only the triangle of `C`. For a real type
with `n` at most 3 and `m` at least 16, a column form of the tiles computes
the transpose of the first product with `A` as the vector operand, read by
its columns in the stored triangle and by blocks transposed in registers in
the other, and then each element of the triangle of `C`, with the same
operations and bits. The
depth that [`rounding_depth`](@ref) returns for `Fast()` covers both
products, and copies of operands without unit-stride columns exchange
values only, so the bits do not depend on the layouts. Larger orders take
the routes stated in [`Fast`](@ref), and other arrays the composition of the
default algorithm. The workspace of the tiles holds, each at a 64-byte
boundary, the product `op(U)*A` or `U*A` of `n × max(m, 6)` elements of the
compute type, a copy of `op(U)` or `U` of `n × m`, the dense matrix of `A`
of `m × max(m, 6)` and the triangle of a `C` without strided storage,
`n × n`; that of the loops holds the intermediate, `m n` elements. On a
Xeon W-2145 at 312 shapes with orders up to 64, these routes took 0.2 to
1.0 times the time of the default algorithm and 0.4 to 1.1 times that of
`gemm3!` on the dense matrix of `A`, more than `gemm3!` at 17 of them, by
at most 1.11 times: complex types at orders 6 to 8, with `C` of order 1 to
4 and `A` of order 32 to 64, and `ComplexF32` with `'C'` at `m = 64` and
`n = 24`, and `Float32` with `'T'` and `A` of order 2 to 5 against `C` of
order 16 to 64.

Raises a `DimensionMismatch` unless the sizes fit, and an `ArgumentError`
for an invalid flag, for arrays with offset axes or with element types that
are not concrete, for a complex scalar with a nonzero imaginary part where
the scalar is real, for a `C` that cannot hold values of the compute type,
for an algorithm that the kernels do not accept, and for a workspace of
fewer bytes than the query.

`alg = Split(inner)` ([`Split`](@ref)) is the explicit split form with
other bits: `A = H + Hᴴ`, `H` the triangle `uploA` with its diagonal
halved, `Y = H*U` (`X = U*H` for `'N'`) by [`trmm!`](@ref) on copies of
`H` and `U` in the compute type in the workspace, and the triangle of
`α*(op(U)*Y + op(Y)*U) + β*C` (`α*(X*op(U) + U*op(X)) + β*C`) by
[`her2k!`](@ref) or [`syr2k!`](@ref) with `inner`, at `m²n + 2mn²` flops
against `2m²n + mn²`. The halving is exact unless the half of a diagonal
element is subnormal, where it rounds in the compute type: a widened
`inner` halves in the wider type. An integer compute type, whose odd
diagonal elements have no half, raises an `ArgumentError`. The depth is
that of `trmm!` of order `m` and the rank-2k product with inner dimension
`m`, in the bound of the composition, since `|H| + |H|ᴴ = |A|`; its
workspace holds `H` and `Y`, `m² + mn` elements, and the packed blocks of
`trmm!` and of the rank-2k product. On a Xeon W-2145 with the default of
`gemm!` as `inner`, it takes 1.08 to 1.35 times as long as the composition
for `Float64` and 1.05 to 1.33 times for `ComplexF64` at `m = n` from 128
to 1024: the flops of `trmm!` take longer than those of the packed
`symm!`. For a tall `U` it takes less time, and [`Fast`](@ref) selects it
there.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function sycong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm=default_algorithm(sycong!, A, U, C))
    return congruence_update!(:sycong!, Val(false), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, β, C, ws, alg)
end
function hecong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm=default_algorithm(hecong!, A, U, C))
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
the two orientations can require different workspace sizes. `alg` defaults
to the default of the flag form. Another wrapper of `U` is an ordinary matrix
of the flag form, read through its own indexing. Raises an `ArgumentError`
when a complex `C` is of the other kind than `A`, and the errors of the flag
form.
"""
function congruence!(α::Number, A::SymmetricWrapper, U::AbstractMatrix, β::Number,
                     C::SymmetricWrapper, ws::Workspace,
                     alg::Algorithm=default_algorithm(sycong!, parent(A), unwrap_basis(U),
                                                      parent(C)))
    herm = eltype(A) <: Real ? C isa LinearAlgebra.Hermitian : A isa LinearAlgebra.Hermitian
    eltype(C) <: Complex && herm != (C isa LinearAlgebra.Hermitian) &&
        throw_congruence_kind(herm)
    V, trans = congruence_basis(U, Val(herm))
    f = herm ? hecong! : sycong!
    f(C.uplo, trans, A.uplo, α, parent(A), V, β, parent(C), ws, alg)
    return C
end

# The basis of a congruence wrapper and its flag: `transpose(V)` of a
# symmetric update and `adjoint(V)` of a Hermitian one, or either of a real
# `V`, take `'N'` on `V`; another `U` takes `'T'` or `'C'` on itself.
congruence_basis(U::AbstractMatrix, ::Val{herm}) where {herm} = (U, herm ? 'C' : 'T')
congruence_basis(U::Transpose, ::Val{false}) = (parent(U), 'N')
congruence_basis(U::Adjoint, ::Val{true}) = (parent(U), 'N')
congruence_basis(U::Transpose{<:Real}, ::Val{true}) = (parent(U), 'N')
congruence_basis(U::Adjoint{<:Real}, ::Val{false}) = (parent(U), 'N')
unwrap_basis(U::AbstractMatrix) = U
unwrap_basis(U::Union{Transpose,Adjoint}) = parent(U)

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

function congruence_update!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                            uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                            β::Number, C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    alg = reference_precision(alg)
    check_arrays(kernel, A, U, C)
    fu = congruence_flag(kernel, herm, trans, eltype(U))
    left = !(fu isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C)
    check_congruence_algorithm(kernel, inner_algorithm(alg), A, U, C)
    T = compute_type(alg, A, U, C)
    alg isa Split && check_split_type(kernel, T)
    check_result_type(kernel, T, C, :C)
    S = herm === Val(true) ? real(T) : T
    αT = convert_scalar(kernel, :α, S, α)
    βT = convert_scalar(kernel, :β, S, β)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(inner_algorithm(alg), h, uploC, C, βT, n)
        return C
    end
    if alg isa Split
        GC.@preserve ws split_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws,
                                          alg.inner, m, n)
        h === Val(true) && real_diagonal!(C, n)
        return C
    end
    GC.@preserve ws panel_congruence!(T, h, left, uploC, uploA, αT, A, U, βT, C, ws, alg, m,
                                      n, CONGRUENCE_PANEL)
    h === Val(true) && real_diagonal!(C, n)
    return C
end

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
    if b == n
        # One panel takes the arrays themselves: a view costs each composed
        # kernel some entry time.
        congruence_block!(product, t, left, uc, ua, αT, A, U, βT, C, Y, rest, alg)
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

# The rows `rows` of column `j` of `S` into the matrix `W` of
# `workspace_matrix`, converted to its element type. For a bits type the
# stores go through the pointer of `W`, which does not alias `S`, so that the
# loop is vectorized: on a Xeon W-2145 this copies the triangle of order 256
# in 0.3 of the time of indexing with the diagonal in the loop. The caller
# preserves the workspace.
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
    base = UInt(pointer(ws, firstindex(ws)))
    oh = aligned_offset(base, 64)
    H = workspace_matrix(T, ws, oh, m, m)
    oy = oh + m * m * sizeof(T)
    oy += aligned_offset(base + oy, 64)
    Y = workspace_matrix(T, ws, oy, left ? m : n, left ? n : m)
    rest = view(ws, (oy + m * n * sizeof(T) + 1):lastindex(ws))
    return (H, Y, rest)
end

# The columns `j:l` of C for U on the left, or its rows for U on the right:
# their part `Y` of the intermediate, `A*U[:, j:l]` or `U[j:l, :]*A`, and
# then the triangle of the diagonal block by `gemmt!` and the rest of the
# columns or rows in the triangle by `gemm!`. Each element of C receives the
# operations of `gemmt!` on the whole of Y, the bits of `gemm!` with the
# same flags and inner dimension.
function congruence_panel!(product::F, t::Char, left::Bool, uc::Char, ua::Char, αT, A, U,
                           βT, C, Y, rest, alg::Algorithm, j::Int, l::Int,
                           n::Int) where {F}
    J = j:l
    upper = uc == 'U'
    # The other columns (left) or rows (right) of the panel in the triangle.
    K = upper == left ? (1:(j - 1)) : ((l + 1):n)
    if left
        congruence_block!(product, t, true, uc, ua, αT, A, view(U, :, J), βT, view(C, J, J),
                          Y, rest, alg)
        isempty(K) || gemm!(t, 'N', αT, view(U, :, K), Y, βT, view(C, K, J), rest, alg)
    else
        congruence_block!(product, t, false, uc, ua, αT, A, view(U, J, :), βT, view(C, J, J),
                          Y, rest, alg)
        isempty(K) || gemm!('N', t, αT, Y, view(U, K, :), βT, view(C, J, K), rest, alg)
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
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m)) &&
     size(V) == size(U)) || throw_congruence_dims(kernel, size(A), size(U), size(C), left)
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
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    bytes = m * n * sizeof(T)
    Y = workspace_matrix(T, ws, offset, left ? m : n, left ? n : m)
    rest = view(ws, (offset + bytes + 1):lastindex(ws))
    return (Y, rest)
end

"""
    sycong_workspace_size(T, trans, m, n[, alg]) -> Int

The number of bytes of workspace that `sycong!` and `hecong!` with the
algorithm `alg` need for `A` of order `m` and `C` of order `n` in the
compute type `T`: the part of the intermediate `Y` of one panel, `m b`
elements of `T` for `b = min(n, 256)` (`CONGRUENCE_PANEL`), at a 64-byte
boundary, and after it the largest of the workspaces of the composed
`symm!` (`symm_workspace_size`), `gemmt!` (`gemmt_workspace_size`) and
`gemm!` (`gemm_workspace_size`) on the panel. `alg` defaults to the default
algorithm for arrays of element type `T`. Negative dimensions or a byte
count above `typemax(Int)` raise an `ArgumentError`, as does an algorithm
that the kernels do not accept.
"""
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    alg isa Split && return split_workspace_size(T, trans, m, n, alg)
    return panel_workspace_size(T, trans, m, n, alg, CONGRUENCE_PANEL)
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
    total = bytes_product(m, b, sizeof(T)) + 63 + inner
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
    total = (bytes_product(m, m, sizeof(S)) + bytes_product(m, n, sizeof(S))) + 126 + inner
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
"""
function sy2cong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                                alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sy2cong_workspace_size, m, n)
    check_congruence_algorithm(:sy2cong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : n, left ? n : m, alg),
                gemmt_workspace_size(T, n, m, alg))
    total = bytes_product(m, n, sizeof(T)) + 63 + inner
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
    return rounding_depth(symm!, alg, T, m, n, m) + rounding_depth(gemmt!, alg, T, n, m)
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
    return rounding_depth(trmm!, p, T, m) + rounding_depth(syr2k!, alg.inner, T, n, m)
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
`BySize` or `Fast()`, and defaults to [`default_algorithm(pocong!, F, U, C)`](@ref
default_algorithm), that of `gemm!`. The depth is that of the solve plus
that of the product ([`rounding_depth`](@ref)`(pocong!, alg, T, m, n)`).

Raises a `DimensionMismatch` unless the sizes fit, and the errors of
`trsm!` and `herk!`, with a workspace of fewer bytes than the query.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function pocong!(uploC::AbstractChar, uploF::AbstractChar, α::Number, F::AbstractMatrix,
                 U::AbstractMatrix, β::Number, C::AbstractMatrix, ws::Workspace,
                 alg::Algorithm=default_algorithm(pocong!, F, U, C))
    alg = reference_precision(alg)
    lowerC = uplo_flag(uploC) isa Lower
    lowerF = uplo_flag(uploF) isa Lower
    check_arrays(:pocong!, F, U, C)
    m, n = check_congruence_dims(:pocong!, true, F, U, C)
    check_congruence_algorithm(:pocong!, alg, F, U, C)
    T = compute_type(alg, F, U, C)
    solve_supported(T) || throw_solve_type(:pocong!, T)
    check_result_type(:pocong!, T, C, :C)
    αT = convert_scalar(:pocong!, :α, real(T), α)
    βT = convert_scalar(:pocong!, :β, real(T), β)
    check_workspace(:pocong!, ws, pocong_workspace_size(T, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : Val(true)
    uc = lowerC ? Lower() : Upper()
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uc, C, βT, n)
        return C
    end
    GC.@preserve ws begin
        Y, rest = congruence_buffers(T, ws, m, n, true)
        copy_converted!(Y, U, m, n)
        t = T <: Complex ? 'C' : 'T'
        if lowerF
            trsm!('L', 'L', 'N', 'N', one(real(T)), F, Y, rest, solve_algorithm(alg))
        else
            trsm!('L', 'U', t, 'N', one(real(T)), F, Y, rest, solve_algorithm(alg))
        end
        rank_k = T <: Complex ? herk! : syrk!
        rank_k(lowerC ? 'L' : 'U', t, αT, Y, βT, C, rest, alg)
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
"""
function pocong_workspace_size(::Type{T}, m::Integer, n::Integer,
                               alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:pocong_workspace_size, m, n)
    check_congruence_algorithm(:pocong!, alg, NoElements{T}())
    inner = max(trsm_workspace_size(T, 'L', m, n, solve_algorithm(alg)),
                syrk_workspace_size(T, n, m, alg))
    total = bytes_product(m, n, sizeof(T)) + 63 + inner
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
    return rounding_depth(trsm!, solve_algorithm(alg), T, m) + rounding_depth(syrk!, alg, T, n, m)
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
`syr2k!` and defaults to that of `gemm!`.

Raises the errors of `sycong!`, with a `DimensionMismatch` unless `U` and
`V` have the same size.
"""
function sy2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm=default_algorithm(sy2cong!, A, U, V, C))
    return paired_congruence!(:sy2cong!, Val(false), uplo_flag(uploC), trans,
                              uplo_flag(uploA), α, A, U, V, β, C, ws, alg)
end
function he2cong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                  A::AbstractMatrix, U::AbstractMatrix, V::AbstractMatrix, β::Number,
                  C::AbstractMatrix, ws::Workspace,
                  alg::Algorithm=default_algorithm(he2cong!, A, U, V, C))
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
    fu = congruence_flag(kernel, herm, trans, eltype(U))
    left = !(fu isa NoTrans)
    m, n = check_congruence_dims(kernel, left, A, U, C, V)
    check_congruence_algorithm(kernel, alg, A, U, V, C)
    T = compute_type(alg, A, U, V, C)
    check_result_type(kernel, T, C, :C)
    αT = convert_scalar(kernel, :α, T, α)
    βT = convert_scalar(kernel, :β, herm === Val(true) ? real(T) : T, β)
    check_workspace(kernel, ws, sy2cong_workspace_size(T, trans, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uploC, C, βT, n)
        return C
    end
    GC.@preserve ws begin
        Y, rest = congruence_buffers(T, ws, m, n, left)
        ua = uploA isa Upper ? 'U' : 'L'
        uc = uploC isa Upper ? 'U' : 'L'
        product = h === Val(true) ? hemm! : symm!
        rank_2k = h === Val(true) ? her2k! : syr2k!
        o, z = one(real(T)), zero(real(T))
        if left
            product('L', ua, o, A, U, z, Y, rest, alg)
            rank_2k(uc, h === Val(true) ? 'C' : 'T', αT, V, Y, βT, C, rest, alg)
        else
            product('R', ua, o, A, V, z, Y, rest, alg)
            rank_2k(uc, 'N', αT, Y, U, βT, C, rest, alg)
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
    return rounding_depth(symm!, alg, T, m, n, m) + rounding_depth(syr2k!, alg, T, n, m)
end
