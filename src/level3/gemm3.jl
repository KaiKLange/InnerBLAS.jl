"""
    InnerBLAS.gemm3!(order, transV, transU, α, V, A, U, β, C, ws[, alg]) -> C

The cross-basis product `C = α*op(V)*A*op(U) + β*C`, where `op(V)` is
`m × p`, `A` is `p × q`, `op(U)` is `q × n` and `C` is `m × n`, as two
calls of [`gemm!`](@ref) with the association `order`: for `'L'` the
intermediate `Y = op(V)*A`, `m × q`, then `α*Y*op(U) + β*C`; for `'R'`
the intermediate `Y = A*op(U)`, `p × n`, then `α*op(V)*Y + β*C`. The two
orders round differently, so the order is an argument;
[`gemm3_order`](@ref)`(m, p, q, n)` returns the order with fewer
multiplications, which depends only on the dimensions.

`Y` is held in the compute type in the workspace, and each element of `C`
has the bits of the two calls of `gemm!` with the algorithm `alg` and the
sum of their depths ([`rounding_depth`](@ref)`(gemm3!, alg, T, order, m,
p, q, n)`). The contract of `gemm!` holds otherwise: `β == 0` does not
read `C`, and `α == 0`, `p == 0` or `q == 0` reads neither `V`, `A` nor
`U`. `V`, `A` and `U` are only read and may alias each other: the same
array for `V` and `U` gives the congruence `op(U)*A*op(U)` of a general
`A`, with the bits of separate copies for an algorithm other than `Fast`.
`C` must not alias them. The workspace `ws`, of at least
[`gemm3_workspace_size`](@ref)`(T, order, m, p, q, n, alg)` bytes, holds
`Y` and the workspace of `gemm!`; it is required, must be exclusive to the
call and must not alias the arrays. `alg` is an algorithm of `gemm!`:
`Reference()`, `Widened{F}(Reference())`, `Widened{F}(Fast())`,
`Unpacked`, `Packed`, `BySize` or [`Fast`](@ref), a call without it runs [`Fast`](@ref), and the reproducible default is
[`default_algorithm(gemm3!, V, A, U, C)`](@ref default_algorithm).

Raises an `ArgumentError` for an order other than `'L'` or `'R'`, a
`DimensionMismatch` unless the sizes fit, and the errors of `gemm!`, with
a workspace of fewer bytes than the query.

A compute type that is not a bits type, such as `BigFloat`, whose
arithmetic allocates on every operation, keeps the intermediate in an array
that the call allocates, since the byte workspace holds bits types only.
"""
function gemm3!(order::AbstractChar, transV::AbstractChar, transU::AbstractChar, α::Number,
                V::AbstractMatrix, A::AbstractMatrix, U::AbstractMatrix, β::Number,
                C::AbstractMatrix, ws::Workspace)
    a = plain_scalar(:gemm3!, :α, α, V, A, U, C)
    b = plain_scalar(:gemm3!, :β, β, V, A, U, C)
    return gemm3!(order, transV, transU, a, V, A, U, b, C, ws,
                  plain_algorithm(gemm3!, V, A, U, C))
end
function gemm3!(order::AbstractChar, transV::AbstractChar, transU::AbstractChar, α::Number,
                V::AbstractMatrix, A::AbstractMatrix, U::AbstractMatrix, β::Number,
                C::AbstractMatrix, ws::Workspace,
                alg::Algorithm)
    alg = reference_precision(alg)
    left = order_flag(order)
    check_arrays(:gemm3!, V, A, U, C)
    fv = op_flag(transV, eltype(V))
    fu = op_flag(transU, eltype(U))
    m, p, q, n = check_gemm3_dims(fv, fu, V, A, U, C)
    check_congruence_algorithm(:gemm3!, alg, V, A, U, C)
    T = compute_type(alg, V, A, U, C)
    check_result_type(:gemm3!, T, C, :C)
    αT = convert_scalar(:gemm3!, :α, T, α)
    βT = convert_scalar(:gemm3!, :β, T, β)
    check_workspace(:gemm3!, ws, gemm3_workspace_size(T, order, m, p, q, n, alg))
    (m == 0 || n == 0) && return C
    if p == 0 || q == 0 || exact_zero(αT)
        scale_columns!(alg, C, βT, m, n)
        return C
    end
    # The products take the canonical operands, so that every array type of
    # a BLAS element type shares their compiled instances.
    GC.@preserve V A U C ws begin
        v, a, u, c = canonical_matrix(V), canonical_matrix(A), canonical_matrix(U),
                     canonical_matrix(C)
        # Form the intermediate without α or β. Apply both scalars only in
        # the final product, keeping the chosen association explicit.
        o, z = one(real(T)), zero(real(T))
        if left
            Y, rest = gemm3_buffers(T, ws, m, q)
            gemm!(transV, 'N', o, v, a, z, Y, rest, alg)
            gemm!('N', transU, αT, Y, u, βT, c, rest, alg)
        else
            Y, rest = gemm3_buffers(T, ws, p, n)
            gemm!('N', transU, o, a, u, z, Y, rest, alg)
            gemm!(transV, 'N', αT, v, Y, βT, c, rest, alg)
        end
    end
    return C
end

# `true` for `'L'`, the left product first, and `false` for `'R'`;
# lowercase letters are accepted.
function order_flag(c::AbstractChar)
    (c == 'L' || c == 'l') && return true
    (c == 'R' || c == 'r') && return false
    throw_order_flag(c)
end

@noinline throw_order_flag(c::AbstractChar) =
    throw(ArgumentError("gemm3!: the order must be 'L' or 'R', got $(repr(c))"))
# The dimensions m × p of op(V), p × q of A and q × n of op(U), checked.
# Keep view arguments and the dimension tuple unboxed in both entry paths.
@inline function check_gemm3_dims(fv::OpFlag, fu::OpFlag, V::AbstractMatrix, A::AbstractMatrix,
                          U::AbstractMatrix, C::AbstractMatrix)
    m, p = op_size(fv, V)
    q, n = op_size(fu, U)
    (size(A) == (p, q) && size(C) == (m, n)) ||
        throw_gemm3_dims(op_size(fv, V), size(A), op_size(fu, U), size(C))
    return m, p, q, n
end
@noinline throw_gemm3_dims(sv, sa, su, sc) =
    throw(DimensionMismatch("gemm3!: op(V) has size $(sv[1]) × $(sv[2]), A has size " *
                            "$(sa[1]) × $(sa[2]), op(U) has size $(su[1]) × $(su[2]), C " *
                            "has size $(sc[1]) × $(sc[2])"))

# The intermediate Y, `r × c` in the compute type at the first 64-byte
# boundary of the workspace, and the rest of the workspace after it.
@inline function gemm3_buffers(::Type{T}, ws::Workspace, r::Int, c::Int) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64)
    Y = workspace_matrix(T, ws, offset, r, c)
    return (Y, view(ws, (offset + r * c * sizeof(T) + 1):lastindex(ws)))
end

"""
    gemm3_order(m, p, q, n) -> Char

The order of [`gemm3!`](@ref) with fewer multiplications for `op(V)` of
size `m × p`, `A` of size `p × q` and `op(U)` of size `q × n`: `'L'` when
`m q (p + n) <= p n (q + m)` and `'R'` otherwise. The choice depends only
on the dimensions. Cross-machine bitwise reproducibility also requires a
reproducible algorithm; Fast retains its explicit exception.
Negative dimensions raise an `ArgumentError`.
"""
function gemm3_order(m::Integer, p::Integer, q::Integer, n::Integer)
    (m >= 0 && p >= 0 && q >= 0 && n >= 0) ||
        throw_negative_dims(:gemm3_order, :m => m, :p => p, :q => q, :n => n)
    # With each dimension below 2^42, both sums of two triple products fit in Int128.
    if max(m, p, q, n) < (Int64(1) << 42)
        return product_order(Int128(m), Int128(p), Int128(q), Int128(n))
    end
    return product_order(big(m), big(p), big(q), big(n))
end

function product_order(m, p, q, n)
    left = m * q * (p + n)
    right = p * n * (q + m)
    return left <= right ? 'L' : 'R'
end

"""
    gemm3_workspace_size(T, order, m, p, q, n[, alg]) -> Int

The bytes of workspace of `gemm3!` with the order `order` in the compute
type `T`: the intermediate, `m q` elements of `T` for `'L'` and `p n` for
`'R'`, at a 64-byte boundary, and after it the larger of the workspaces of
the two calls of `gemm!` (`gemm_workspace_size`). Without `alg` the query sizes a call without an algorithm, which runs [`Fast`](@ref). The reproducible default is the
default algorithm for arrays of element type `T`. Negative dimensions, a
byte count above `typemax(Int)`, an invalid order and an algorithm that the
kernel rejects raise an `ArgumentError`.
"""
function gemm3_workspace_size(::Type{T}, order::AbstractChar, m::Integer, p::Integer,
                              q::Integer, n::Integer, alg::Algorithm=plain_algorithm()) where {T}
    left = order_flag(order)
    (m >= 0 && p >= 0 && q >= 0 && n >= 0) ||
        throw_named_workspace_dims(:gemm3_workspace_size, :m => m, :p => p, :q => q,
                                   :n => n)
    check_congruence_algorithm(:gemm3!, alg, NoElements{T}())
    if left
        elements = bytes_product(m, q)
        inner = max(gemm_workspace_size(T, m, q, p, alg), gemm_workspace_size(T, m, n, q, alg))
    else
        elements = bytes_product(p, n)
        inner = max(gemm_workspace_size(T, p, n, q, alg), gemm_workspace_size(T, m, n, p, alg))
    end
    total = elements * sizeof(T) + 63 + inner
    total <= typemax(Int) ||
        throw_named_workspace_dims(:gemm3_workspace_size, :m => m, :p => p, :q => q,
                                   :n => n)
    return Int(total)
end

default_algorithm(::typeof(gemm3!), ::AbstractMatrix, ::AbstractMatrix, ::AbstractMatrix,
                  ::AbstractMatrix) = Reference()
default_algorithm(::typeof(gemm3!), V::AbstractMatrix{T}, A::AbstractMatrix{T},
                  U::AbstractMatrix{T}, C::AbstractMatrix{T}) where {T<:BlasFloat} =
    default_gemm(T)
array_kinds(::typeof(gemm3!)) = (:matrix, :matrix, :matrix, :matrix)

# The depth of the composition: that of the intermediate and that of the
# second product, whose inner dimension carries the error of Y.
function rounding_depth(::typeof(gemm3!), alg::Algorithm, ::Type{T}, order::AbstractChar,
                        m::Integer, p::Integer, q::Integer, n::Integer) where {T<:Number}
    left = order_flag(order)
    (m >= 0 && p >= 0 && q >= 0 && n >= 0) ||
        throw_negative_dims(:rounding_depth, :m => m, :p => p, :q => q, :n => n)
    (m == 0 || n == 0 || p == 0 || q == 0) && return 0
    if left
        intermediate = rounding_depth(gemm!, alg, T, m, q, p)
        output = rounding_depth(gemm!, alg, T, m, n, q)
    else
        intermediate = rounding_depth(gemm!, alg, T, p, n, q)
        output = rounding_depth(gemm!, alg, T, m, n, p)
    end
    return checked_depth(Int128(intermediate) + output)
end
