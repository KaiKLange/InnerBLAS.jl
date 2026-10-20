"""
    InnerBLAS.trmm!(side, uplo, transA, diag, α, A, B[, ws][, alg]) -> B

Overwrite `B` with `α*op(A)*B` for `side == 'L'` or `α*B*op(A)` for
`side == 'R'`, the triangular matrix product of the BLAS `trmm`, where
`op(A)` is `A`, its transpose or its conjugate transpose for `transA` in
`'N'`, `'T'` and `'C'`, `A` is triangular of the order of the rows (`'L'`)
or the columns (`'R'`) of `B` with its stored triangle given by `uplo`,
`'U'` or `'L'`, and `diag == 'U'` gives it an implicit unit diagonal, which
is not read. The other triangle is not read. `A` must not alias `B`.

The kernel computes in `T`, the promotion of the element types of `A` and
`B`, with `α` converted as in [`gemv!`](@ref). Each column of `B` for
`side == 'L'` takes the product of [`trmv!`](@ref)`(uplo, transA, diag, A,
column, alg)`: the bits of the reference order for `transA == 'N'`, the
inner products from the diagonal outward, and for the transposed flags
those of the algorithm's inner products in lanes, as `trmv!` states them.
For `side == 'R'`, each element `B[i, j]` is the inner product of row `i`
of `B` with column `j` of `op(A)` from the diagonal outward, the element of
`op(A)` first, accumulated from zero with `fma_dot` in the order of the
reference `trmv!` on the row with the transposed flag, for every
algorithm: the vectorized algorithms take the columns of `B` in the order
that keeps the inputs of each column unread, so the product runs in place
without a workspace. For `'C'` the element of `op(A)` is conjugated after
its conversion, in every algorithm. Each sum is then scaled by `α` with
`scale` in `T` and stored once into `B`, so that `α` is not converted again
and an output narrower than `T` takes one rounding. An explicit
[`Reference`](@ref) gives the reference order for every side and flag.

[`Widened{F}`](@ref Widened)`(Reference())` computes the reference order
in `promote_type(F, T)` and stores each element once.
`Widened{F}(Vectorized{W,U}())`, for arrays of one element type among the
BLAS types, `Float16` and `ComplexF16` and a BLAS compute type
`promote_type(F, T)`, requires a workspace `ws` of
[`trmm_workspace_size`](@ref) bytes: it copies the triangle of `A` and all
of `B` into it in the compute type, runs `Vectorized{W,U}` on the copies,
whose columns have unit stride, and stores each element of the copy of `B`
into `B` once, so that `W` counts lanes of the compute type. Its bits are
those of `Vectorized{W,U}` on unit-stride arrays of the converted values,
rounded to the element type of `B`. A workspace given with another
algorithm is not used. It must not alias `A` or `B` and must be exclusive
to the call.

With `α == 0` after conversion, `B` is overwritten with zeros without
reading `A` or `B`. An empty `B` returns `B`. Raises a `DimensionMismatch`
if `A` is not square of the order of the rows or columns of `B`, and an
`ArgumentError` for an invalid flag, for arrays with offset axes or with
element types that are not concrete, for a complex `α` with a nonzero
imaginary part when `T` is real, for a `B` that cannot hold values of `T`,
for an algorithm that `trmv!` does not accept other than the widened
vectorized one, and for a missing or short workspace of that algorithm,
before `B` is written. `alg` defaults to
[`default_algorithm(trmm!, A, B)`](@ref default_algorithm), that of
`trmv!`.
"""
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               alg::Algorithm=default_algorithm(trmm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, nothing, alg)
end
function trmm!(side::AbstractChar, uplo::AbstractChar, transA::AbstractChar,
               diag::AbstractChar, α::Number, A::AbstractMatrix, B::AbstractMatrix,
               ws::Workspace, alg::Algorithm=default_algorithm(trmm!, A, B))
    upper = uplo_flag(uplo) isa Upper
    return trmm_checked!(side_flag(side), upper, op_flag(transA, eltype(A)), diag_flag(diag),
                         α, A, B, ws, alg)
end

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Algorithm)
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    check_trmm_algorithm(alg, A, B)
    T = compute_type(alg, A, B)
    check_result_type(:trmm!, T, B, :B)
    αT = convert_scalar(:trmm!, :α, T, α)
    alg isa WidenedTrmm && ws === nothing && throw_trmm_workspace(alg)
    ws === nothing ||
        check_workspace(:trmm!, ws, trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    (m == 0 || n == 0) && return B
    if exact_zero(αT)
        scale_columns!(alg, B, αT, m, n)
        return B
    end
    if alg isa WidenedTrmm
        trmm_widened!(alg, left, upper, fa, unit, αT, A, B, m, n, ws)
    elseif left
        trmm_left!(alg, upper, fa, unit, αT, A, B, m, n)
    else
        trmm_right!(alg, upper, fa, unit, αT, A, B, m, n)
    end
    return B
end

# The algorithms of `trmm!`: those of `check_algorithm`, and `Widened{F}`
# over `Vectorized`, which requires a workspace.
const WidenedTrmm = Widened{<:AbstractFloat,<:Vectorized}
check_trmm_algorithm(alg::Algorithm, arrays::AbstractArray...) =
    check_algorithm(:trmm!, alg, arrays...)
check_trmm_algorithm(alg::WidenedTrmm, arrays::AbstractArray...) =
    check_vectorized(:trmm!, compute_type(alg, arrays...), arrays...)

@noinline throw_trmm_workspace(alg::Algorithm) =
    throw(ArgumentError("trmm!: $(nameof(typeof(alg))) needs a workspace of " *
                        "trmm_workspace_size bytes"))

"""
    trmm_workspace_size(T, side, m, n[, alg]) -> Int

The number of bytes of workspace that `trmm!` with the algorithm `alg`
needs for `B` of size `m × n` and element type `T`, with `A` of order `m`
for `side = 'L'` and `n` for `side = 'R'`: for
[`Widened{F}`](@ref Widened)`(Vectorized{W,U}())`, the copies of `A` and of
`B` in the compute type `promote_type(F, T)`, each at a 64-byte boundary,
and 0 for the other algorithms, which need none. `alg` defaults to the
default algorithm for arrays of element type `T`. Negative dimensions, an
invalid side, or a byte count that does not fit `Int` raise an
`ArgumentError`, and an algorithm that `trmm!` rejects for arrays of
element type `T` raises the `ArgumentError` of `trmm!`.
"""
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                             alg::Algorithm=default_triangular(T)) where {T}
    k = side_flag(side) ? m : n
    (m >= 0 && n >= 0) || throw_trmm_workspace_dims(side, m, n)
    check_trmm_algorithm(alg, NoElements{T}())
    alg isa WidenedTrmm || return 0
    S = widened(alg, T)
    total = 63 + cld(Int128(k) * k * sizeof(S), 64) * 64 + Int128(m) * n * sizeof(S)
    total <= typemax(Int) || throw_trmm_workspace_dims(side, m, n)
    return Int(total)
end

@noinline throw_trmm_workspace_dims(side, m, n) =
    throw(ArgumentError("trmm_workspace_size: dimensions must be nonnegative and the byte " *
                        "count must fit Int; got side=$side, m=$m, n=$n"))

@noinline throw_trmm_dims(left::Bool, sa, sb) =
    throw(DimensionMismatch("trmm!: A has size $(sa[1]) × $(sa[2]), B has size " *
                            "$(sb[1]) × $(sb[2]); A must be square with the " *
                            (left ? "rows" : "columns") * " of B"))

# Side 'L' with a vectorized algorithm: the vectorized trmv! on each column
# of B, then the scaling by α with the kernel of scal!. The arrays have the
# compute type, so the store of trmv! is exact and each element receives the
# operations of the reference followed by the scaling. The reference
# kernels of both sides are in src/reference/trmm.jl.
@noinline function trmm_left!(alg::Vectorized, upper::Bool, fa::OpFlag, unit::Bool, α::Number,
                              A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int)
    lower = op_lower(upper, fa)
    @inbounds for j in 1:n
        x = view(B, :, j)
        trmv_kernel!(alg, layout(A, x), lower, unit, fa, A, x, m)
        exact_one(α) || scal_kernel!(alg, layout(x), α, x, m)
    end
    return nothing
end

# Side 'R' with a vectorized algorithm: the column form of the same order.
# Column j of the product accumulates `op(A)[p, j]` times column p of B for
# p from the diagonal outward, each element from positive zero with
# `fma_dot`, the operations of the reference trmv! on the rows; the
# columns run from the last for an upper op(A) and from the first for a
# lower one, so that every input column is still unread, and the diagonal
# term is accumulated first, in place. A real type takes the kernel of
# axpy! for the off-diagonal terms, whose element is the same `fma`; the
# kernel, unlike the entry point, has no quick return for a zero element of
# A, so that a zero times an infinity of B gives NaN, as in the reference.
@noinline function trmm_right!(alg::Vectorized, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int)
    T = eltype(B)
    R = real(T)
    opupper = !op_lower(upper, fa)
    @inbounds for j in (opupper ? (n:-1:1) : (1:n))
        d = unit ? one(R) : op_widened(fa, R, A, j, j)
        y = view(B, :, j)
        @simd for i in 1:m
            y[i] = fma_dot(zero(T), d, y[i])
        end
        for p in (opupper ? ((j - 1):-1:1) : ((j + 1):n))
            a = op_widened(fa, R, A, p, j)
            x = view(B, :, p)
            if T <: Real
                axpy_kernel!(alg, layout(x, y), a, x, y, m)
            else
                @simd for i in 1:m
                    y[i] = fma_dot(y[i], a, x[i])
                end
            end
        end
        exact_one(α) || scal_kernel!(alg, layout(y), α, y, m)
    end
    return nothing
end

# The widened vectorized product: the vectorized product in the compute type
# `S` on copies of the triangle of `A` and of `B` in the workspace, converted
# exactly, with unit-stride columns for every layout of `A` and `B`; the
# copy of `B` is then stored into `B`, each element rounded once. The bits
# are those of `Vectorized` in `S` on unit-stride arrays of the converted
# values, rounded to the element type of `B`.
@noinline function trmm_widened!(alg::Widened{F,<:Vectorized}, left::Bool, upper::Bool,
                                 fa::OpFlag, unit::Bool, α::Number, A::AbstractMatrix,
                                 B::AbstractMatrix, m::Int, n::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B)
    k = left ? m : n
    GC.@preserve ws begin
        base = UInt(pointer(ws, firstindex(ws)))
        offset_a = aligned_offset(base, 64)
        offset_b = offset_a + cld(k * k * sizeof(S), 64) * 64
        Ac = workspace_matrix(S, ws, offset_a, k, k)
        Bc = workspace_matrix(S, ws, offset_b, m, n)
        copy_triangle_converted!(Ac, A, !upper, unit, k)
        copy_converted!(Bc, B, m, n)
        if left
            trmm_left!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        else
            trmm_right!(alg.inner, upper, fa, unit, α, Ac, Bc, m, n)
        end
        copy_converted!(B, Bc, m, n)
    end
    return nothing
end

default_algorithm(::typeof(trmm!), ::AbstractMatrix, ::AbstractMatrix) = Reference()
default_algorithm(::typeof(trmm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_triangular(T)

# The depth and the underflow weight: those of trmv! for the order of A,
# plus the scaling by α, one rounding, which multiplies the earlier ones.
function rounding_depth(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                        k::Integer) where {T<:Number}
    check_dims(k)
    k == 0 && return 0
    return rounding_depth(trmv!, alg, T, k) + 1
end
function underflow_weight(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                          α::Number, k::Integer) where {T<:Number}
    check_dims(k)
    αT = convert_scalar(:trmm!, :α, T, α)
    k == 0 && return 0
    w = Float64(underflow_weight(trmv!, alg, T, k))
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        return add_up(mul_up(mul_up(SQRT2_UP, a), w), mul_up(2.0, SQRT2_UP))
    end
    return add_up(mul_up(up(abs(αT)), w), 1.0)
end
