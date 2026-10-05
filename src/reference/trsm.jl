# Reference kernel of `trsm!`.
#
# Evaluation: for each element of `X`, in the order of the substitution, the
# start `t = α*B[i, j]` (`scale`; `B[i, j]` itself for `α == 1`), then for each
# earlier unknown `p` in the order of the substitution `t = fma_dot(t, -f, g)`,
# where `f*g` is the term `op(A)[i, p]*X[p, j]` (side 'L') or
# `X[i, p]*op(A)[p, j]` (side 'R'), and then `X[i, j] = divide(t, op(A)[i, i])`
# for side 'L' and `divide(t, op(A)[j, j])` for side 'R', or `t` for a unit
# diagonal. The substitution runs forward, from the first row or column, when
# `op(A)` is lower triangular for side 'L' or upper triangular for side 'R',
# and backward otherwise. `X[p, j]` is read from `B`, where it was stored;
# each element is widened to the real type of the compute type before it is
# conjugated or negated.
#
# The row form above and the column form, which subtracts each solved unknown
# from all later elements of its column, give each element the same
# operations in the same order (theory, section on triangular kernels).
#
# Rounding depth: the start, one rounding per term for a real type and two
# per component for a complex one, and the division: `D = k + 1` for a real
# type and `2k + 4` for a complex one, with `k` the order of `A`, the depth of
# the last element; Smith's division counts 4 (`divide`). The underflow weight
# counts the start and the terms, `k` for a real type and `√2 2k` for a
# complex one: each of their roundings adds at most `η/2` to the residual of
# its element. The rounding of a real division adds at most `η/2` to the
# solution, and so `|op(A)[i, i]| η/2` to the residual, which depends on the
# data; the tests add it. The tests check the residual `α*B - op(A)*X`
# against `K γ(D) (|op(A)| |X| + |α B|) + (1 + γ(D))/2 μ η`, with complex data
# whose divisions do not underflow.

function trsm_kernel!(::Reference, ::Layout, side::Side, uplo::UpLo, fa::OpFlag, diag::Diag,
                      α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int)
    T = compute_type(A, B)
    R = real(T)
    forward = op_lower(uplo, fa) == (side isa LeftSide)
    if side isa LeftSide
        @inbounds for j in 1:n, s in 1:m
            i = forward ? s : m - s + 1
            t = trsm_start(T, α, B[i, j])
            for q in 1:(s - 1)
                p = forward ? q : m - q + 1
                a = widen_to(R, op_getindex(fa, A, i, p))
                t = fma_dot(t, -a, widen_to(R, B[p, j]))
            end
            B[i, j] = trsm_divide(diag, t, widen_to(R, op_getindex(fa, A, i, i)))
        end
    else
        @inbounds for i in 1:m, s in 1:n
            j = forward ? s : n - s + 1
            t = trsm_start(T, α, B[i, j])
            for q in 1:(s - 1)
                p = forward ? q : n - q + 1
                x = widen_to(R, B[i, p])
                t = fma_dot(t, -x, widen_to(R, op_getindex(fa, A, p, j)))
            end
            B[i, j] = trsm_divide(diag, t, widen_to(R, op_getindex(fa, A, j, j)))
        end
    end
    return B
end

# The start of an element: α*b in the compute type, b itself for α == 1.
@inline trsm_start(::Type{T}, α::Number, b) where {T} =
    isone(α) ? convert(T, b) : scale(α, convert(T, b))

# The division by the diagonal element, none for a unit diagonal, which is
# not read.
@inline trsm_divide(::UnitDiag, t, a) = t
@inline trsm_divide(::NonUnitDiag, t, a) = divide(t, a)

default_algorithm(::typeof(trsm!), A::AbstractMatrix, B::AbstractMatrix) = Reference()

function rounding_depth(::typeof(trsm!), alg::Reference, ::Type{T}, k::Integer) where {T<:Number}
    check_dims(k)
    k == 0 && return 0
    return T <: Complex ? 2 * Int(k) + 4 : Int(k) + 1
end

function underflow_weight(::typeof(trsm!), alg::Reference, ::Type{T}, α::Number,
                          k::Integer) where {T<:Number}
    check_dims(k)
    convert_scalar(:trsm!, :α, T, α)
    T <: Complex && return mul_up(SQRT2_UP, up(2 * Int(k)))
    return Int(k)
end
