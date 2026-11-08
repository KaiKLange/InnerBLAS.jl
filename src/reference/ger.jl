# Reference kernel of `ger!`, `geru!` and `gerc!`.
#
# Evaluation: for j = 1, ..., n and i = 1, ..., m, with `t = op(y[j])`
# widened to the real type of the compute type and conjugated for `gerc!`,
# `A[i, j] = fma_axpy(α, scale(t, x[i]), A[i, j])`: the product of the two
# elements with one rounding for real data and two per complex component:
# `t*x[i]` for a real type and
# `(fma(-ti, xi, tr*xr), fma(ti, xr, tr*xi))` for a complex one, then one
# `fma` per component with `α`, or two for a complex `α` (`fma_axpy`).
#
# Rounding depth: `D = 2` for a real type, the product and the `fma`; for a
# complex type the product has two roundings per component and `fma_axpy`
# one or two, so `D = 4`. Underflow: the product roundings are later
# multiplied by `α` and the `fma` rounding by nothing, so `μ = |α| + 1` for
# a real type and `√2 (2 (|αr| + |αi|) + 2)` for a complex type, as for the
# store of `gemv!` with one product per element.

function ger_kernel!(alg::ReferenceAlgorithm, ::Layout, conj_y::Val, α::Number,
                     x::AbstractVector, y::AbstractVector, A::AbstractMatrix, m::Int, n::Int)
    R = real(compute_type(alg, x, y, A))
    @inbounds for j in 1:n
        t = widen_to(R, y[j])
        conj_y === Val(true) && (t = conj(t))
        for i in 1:m
            v = fma_axpy(α, scale(t, widen_to(R, x[i])), A[i, j])
            A[i, j] = store_value(eltype(A), v)
        end
    end
    return nothing
end

const GerKernel = Union{typeof(ger!),typeof(geru!),typeof(gerc!)}

function rounding_depth(::GerKernel, ::Reference, ::Type{T}, m::Integer,
                        n::Integer) where {T<:Number}
    check_dims(m, n)
    (m == 0 || n == 0) && return 0
    return T <: Complex ? 4 : 2
end

function underflow_weight(::GerKernel, ::Reference, ::Type{T}, α::Number, m::Integer,
                          n::Integer) where {T<:Number}
    check_dims(m, n)
    αT = convert_scalar(:ger!, :α, T, α)
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        return mul_up(SQRT2_UP, add_up(mul_up(2.0, a), 2.0))
    end
    return add_up(up(abs(αT)), 1.0)
end
