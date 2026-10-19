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
[`hemm!`](@ref) into an `m × n` or `n × m` matrix `Y` of the compute type
in the workspace, and the triangle of `α*op(U)*Y + β*C` or `α*Y*op(U) +
β*C` by [`gemmt!`](@ref), so each element has the bits of these two calls
and the error bound of their depths added
([`rounding_depth`](@ref)`(sycong!, alg, T, m, n)`). The products cost
`2m²n + mn²` flops. The workspace `ws`, of at least
[`sycong_workspace_size`](@ref)`(T, trans, m, n, alg)` bytes, holds `Y` and
the workspace of the two kernels; it is required, must be exclusive to the
call and must not alias `A`, `U` or `C`. `alg` is an algorithm of `symm!`
and `gemmt!`: `Reference()`, `Widened{F}(Reference())`, `Unpacked`,
`Packed` or `BySize`; it defaults to
[`default_algorithm(sycong!, A, U, C)`](@ref default_algorithm), that of
`gemm!`.

Raises a `DimensionMismatch` unless the sizes fit, and an `ArgumentError`
for an invalid flag, for arrays with offset axes or with element types that
are not concrete, for a complex scalar with a nonzero imaginary part where
the scalar is real, for a `C` that cannot hold values of the compute type,
for an algorithm that the kernels do not accept, and for a workspace of
fewer bytes than the query.
"""
function sycong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm=default_algorithm(sycong!, A, U, C))
    return congruence!(:sycong!, Val(false), uplo_flag(uploC), trans, uplo_flag(uploA), α, A,
                       U, β, C, ws, alg)
end
function hecong!(uploC::AbstractChar, trans::AbstractChar, uploA::AbstractChar, α::Number,
                 A::AbstractMatrix, U::AbstractMatrix, β::Number, C::AbstractMatrix,
                 ws::Workspace, alg::Algorithm=default_algorithm(hecong!, A, U, C))
    return congruence!(:hecong!, Val(true), uplo_flag(uploC), trans, uplo_flag(uploA), α, A,
                       U, β, C, ws, alg)
end

@doc (@doc sycong!) hecong!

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

function congruence!(kernel::Symbol, herm::Val, uploC::UpLo, trans::AbstractChar,
                     uploA::UpLo, α::Number, A::AbstractMatrix, U::AbstractMatrix,
                     β::Number, C::AbstractMatrix, ws::Workspace, alg::Algorithm)
    check_arrays(kernel, A, U, C)
    m = size(A, 1)
    n = size(C, 1)
    fu = congruence_flag(kernel, herm, trans, eltype(U))
    left = !(fu isa NoTrans)
    (size(A) == (m, m) && size(C) == (n, n) && size(U) == (left ? (m, n) : (n, m))) ||
        throw_congruence_dims(kernel, size(A), size(U), size(C), left)
    check_congruence_algorithm(kernel, alg, A, U, C)
    T = compute_type(alg, A, U, C)
    check_result_type(kernel, T, C, :C)
    S = herm === Val(true) ? real(T) : T
    αT = convert_scalar(kernel, :α, S, α)
    βT = convert_scalar(kernel, :β, S, β)
    check_workspace(kernel, ws, sycong_workspace_size(T, trans, m, n, alg))
    n == 0 && return C
    h = T <: Real ? Val(false) : herm
    if m == 0 || exact_zero(αT)
        scale_triangle!(alg, h, uploC, C, βT, n)
        return C
    end
    GC.@preserve ws begin
        Y, rest = congruence_buffers(T, ws, m, n, left)
        side = left ? 'L' : 'R'
        ua = uploA isa Upper ? 'U' : 'L'
        uc = uploC isa Upper ? 'U' : 'L'
        product = h === Val(true) ? hemm! : symm!
        o, z = one(real(T)), zero(real(T))
        # Y = A op(U)... as A U with U of the flag 'N', or U A.
        product(side, ua, o, A, U, z, Y, rest, alg)
        t = h === Val(true) ? 'C' : 'T'
        if left
            gemmt!(uc, t, 'N', αT, U, Y, βT, C, rest, alg)
        else
            gemmt!(uc, 'N', t, αT, Y, U, βT, C, rest, alg)
        end
    end
    h === Val(true) && real_diagonal!(C, n)
    return C
end

@noinline throw_congruence_dims(kernel::Symbol, sa, su, sc, left::Bool) =
    throw(DimensionMismatch("$kernel: A has size $(sa[1]) × $(sa[2]), U has size " *
                            "$(su[1]) × $(su[2]), C has size $(sc[1]) × $(sc[2]); A and C " *
                            "must be square and U " * (left ? "m × n" : "n × m") *
                            " for A of order m and C of order n"))

# The algorithms of both composed kernels.
check_congruence_algorithm(kernel::Symbol, alg::ReferenceAlgorithm,
                           arrays::AbstractArray...) = nothing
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
compute type `T`: the intermediate `Y` of `m n` elements of `T` at a
64-byte boundary, and after it the larger of the workspaces of the composed
`symm!` (`symm_workspace_size`) and `gemmt!` (`gemmt_workspace_size`). `alg`
defaults to the default algorithm for arrays of element type `T`. Negative
dimensions or a byte count above `typemax(Int)` raise an `ArgumentError`,
as does an algorithm that the kernels do not accept.
"""
function sycong_workspace_size(::Type{T}, trans::AbstractChar, m::Integer, n::Integer,
                               alg::Algorithm=default_gemm(T)) where {T}
    (m >= 0 && n >= 0) || throw_workspace_dims(:sycong_workspace_size, m, n)
    check_congruence_algorithm(:sycong!, alg, NoElements{T}())
    left = !(op_flag(trans, T) isa NoTrans)
    inner = max(symm_workspace_size(T, left ? 'L' : 'R', left ? m : n, left ? n : m, alg),
                gemmt_workspace_size(T, n, m, alg))
    total = Int128(m) * n * sizeof(T) + 63 + inner
    total <= typemax(Int) || throw_workspace_dims(:sycong_workspace_size, m, n)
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
