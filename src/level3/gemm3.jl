"""
    InnerBLAS.gemm3!(order, transV, transU, α, V, A, U, β, C, ws[, alg]) -> C

Compute `C = α*op(V)*A*op(U) + β*C`. The matrix sizes are `m × p` for
`op(V)`, `p × q` for `A`, `q × n` for `op(U)` and `m × n` for `C`. The two
transpose flags follow [`gemm!`](@ref) independently. A transpose or adjoint
of a strided BLAS matrix can be passed as `A` without making a copy.
The first GEMM receives the stored matrix and its transpose flag.

- With `order = 'L'`, form `Y = op(V)*A`, then `C = α*Y*op(U) + β*C`.
- With `order = 'R'`, form `Y = A*op(U)`, then `C = α*op(V)*Y + β*C`.

The two orders can round differently. [`gemm3_order`](@ref)`(m, p, q, n)`
minimizes the number of multiplications and chooses `'L'` on a tie.
The rounding depths of the two products add. If `β == 0`, the call
overwrites `C` without reading it. If `α == 0`, `p == 0` or `q == 0`,
the call scales `C` by `β` without reading `V`, `A` or `U`. For an empty
inner dimension and a nonempty output the depth is that of [`scal!`](@ref).

Read-only inputs may alias each other. For example, use the same matrix
for `V` and `U` with `transV = 'C'` and `transU = 'N'` to form `Uᴴ*A*U`.
Keep `C` and the required workspace separate from every other argument.
Supply at least [`gemm3_workspace_size`](@ref)`(T, order, m, p, q, n, alg)`
bytes. The workspace holds `Y` in compute precision and scratch for the
two GEMM calls. A non-bits compute type such as `BigFloat` requires a
separate allocated matrix for `Y`.

Omitting `alg` selects [`Fast`](@ref). For reproducible arithmetic, use
[`default_algorithm(gemm3!, V, A, U, C)`](@ref default_algorithm).
Other choices include `Reference()`, `Widened{F}(Reference())`,
`Widened{F}(Fast())`, `Unpacked`, `Packed` and `BySize`.

An invalid order or short workspace raises `ArgumentError`. Incompatible
shapes raise `DimensionMismatch`. The checks of `gemm!` also apply.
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
        transA, stored = gemm3_middle(A)
        v, a, u, c = canonical_matrix(V), canonical_matrix(stored), canonical_matrix(U),
                     canonical_matrix(C)
        # Form the intermediate without α or β. Apply both scalars only in
        # the final product, keeping the chosen association explicit.
        o, z = one(real(T)), zero(real(T))
        if left
            Y, rest = workspace_buffer(T, ws, m, q)
            gemm!(transV, transA, o, v, a, z, Y, rest, alg)
            gemm!('N', transU, αT, Y, u, βT, c, rest, alg)
        else
            Y, rest = workspace_buffer(T, ws, p, n)
            gemm!(transA, transU, o, a, u, z, Y, rest, alg)
            gemm!(transV, 'N', αT, v, Y, βT, c, rest, alg)
        end
    end
    return C
end

# A wrapper passed with an explicit N flag would force generic matrix
# access. Only strip a single wrapper on scalar BLAS storage. A row
# vector or a nested conjugation still needs its indexing semantics.
@inline gemm3_middle(A::AbstractMatrix) = ('N', A)
@inline gemm3_middle(A::Adjoint{T,<:StridedMatrix{T}}) where {T<:BlasFloat} = ('C', parent(A))
@inline gemm3_middle(A::Transpose{T,<:StridedMatrix{T}}) where {T<:BlasFloat} = ('T', parent(A))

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
the two calls of `gemm!` (`gemm_workspace_size`). Pass the algorithm you
will use for the product. Omitting `alg` sizes a [`Fast`](@ref) call.
Negative dimensions, a byte count above `typemax(Int)`, an invalid order
or an unsupported algorithm raise `ArgumentError`.
For a non-bits compute type such as `BigFloat`, typed intermediates use
separate arrays and contribute zero bytes to this query.
"""
function gemm3_workspace_size(::Type{T}, order::AbstractChar, m::Integer, p::Integer,
                              q::Integer, n::Integer, alg::Algorithm=plain_algorithm()) where {T}
    left = order_flag(order)
    (m >= 0 && p >= 0 && q >= 0 && n >= 0) ||
        throw_named_workspace_dims(:gemm3_workspace_size, :m => m, :p => p, :q => q,
                                   :n => n)
    check_congruence_algorithm(:gemm3!, alg, NoElements{T}())
    if left
        bytes = intermediate_bytes(T, m, q)
        inner = max(gemm_workspace_size(T, m, q, p, alg), gemm_workspace_size(T, m, n, q, alg))
    else
        bytes = intermediate_bytes(T, p, n)
        inner = max(gemm_workspace_size(T, p, n, q, alg), gemm_workspace_size(T, m, n, p, alg))
    end
    total = bytes + inner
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
    check_dims(m, p, q, n)
    (m == 0 || n == 0) && return 0
    (p == 0 || q == 0) && return rounding_depth(scal!, Reference(), T, m)
    if left
        intermediate = rounding_depth(gemm!, alg, T, m, q, p)
        output = rounding_depth(gemm!, alg, T, m, n, q)
    else
        intermediate = rounding_depth(gemm!, alg, T, p, n, q)
        output = rounding_depth(gemm!, alg, T, m, n, p)
    end
    return checked_depth(Int128(intermediate) + output)
end
