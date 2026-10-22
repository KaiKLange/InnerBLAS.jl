# Reference kernel of `gemv!`.
#
# Evaluation: for each output element, the sum `s` over the inner index in
# increasing order, accumulated from zero with explicit `fma` on real
# components as in the reference `dot_kernel` (`fma_dot`), and then stored. The
# accumulator has the precision of the compute type, the promotion of the
# element types of `A`, `x` and `y` (`accumulator_type`), and each element is
# converted to its real type before it is conjugated or negated. For
# a real type the store is `y[i] = fma(α, s, β*y[i])`, or `y[i] = α*s` when
# `β == 0`, without reading `y[i]`. For a complex type the store is the
# corresponding real operations, written out (`scale` and `fma_axpy`):
# `tr = fma(-βi, yi, βr*yr)` and `ti = fma(βi, yr, βr*yi)`, then
# `yr = fma(αr, sr, fma(-αi, si, tr))` and `yi = fma(αr, si, fma(αi, sr, ti))`;
# with a real `α` or `β` the products with its imaginary part are omitted. With
# `β == 0` the store adds `-0.0` in place of `β*y[i]`, which is exact, and does
# not read `y[i]`. When `α` and the accumulator are real and `y` is complex, no
# product reaches the imaginary part, which is then set to `+0.0`, as the
# conversion of the real result to the complex type gives. The element of
# `op(A)` is conjugated for `ConjTrans()`.
#
# Rounding depth, with k the number of columns of op(A): for k >= 1, the
# product terms have depth `k + 1` for a real type and `2k + 2` for a complex
# type, and the term `β*y[i]` has depth 2 and 4, so `D = k + 1` and
# `D = 2k + 2`. For k = 0 the quick path computes `β*y[i]`, with depth 1 and 2.
#
# Underflow: a real element has k accumulation roundings, each later
# multiplied by `α`, and two store roundings: `μ = |α| k + 2`. A complex
# component has 2k accumulation roundings, multiplied by `|αr|` or `|αi|`, and
# at most four store roundings: `μ = √2 (2k (|αr| + |αi|) + 4)`.

function gemv_kernel!(alg::ReferenceAlgorithm, ::Layout, flag::OpFlag, α::Number,
                      A::AbstractMatrix, x::AbstractVector, β::Number, y::AbstractVector,
                      m::Int, n::Int)
    S = widened(alg, accumulator_type(eltype(A), eltype(x), eltype(y)))
    R = real(S)
    negzero = beta_zero_term(α, S, typeof(scale(β, zero(eltype(y)))))
    @inbounds for i in 1:m
        s = zero(S)
        for j in 1:n
            a = widen_to(R, flag isa NoTrans ? A[i, j] : A[j, i])
            s = fma_dot(s, op_conj(flag, a), widen_to(R, x[j]))
        end
        t = exact_zero(β) ? negzero : scale(β, y[i])
        y[i] = fma_axpy(α, s, t)
    end
    return y
end

# The term added in place of `β*y[i]` when `β == 0`, of type `Ty`: `-0.0`
# in every component that receives a product, so that the sum is the product
# itself, including the sign of a zero, and `+0.0` in the imaginary part of a
# complex `Ty` when `α` and the accumulator type `S` are real.
beta_zero_term(α::Number, ::Type{S}, ::Type{Ty}) where {S,Ty} = -zero(Ty)
beta_zero_term(α::Real, ::Type{S}, ::Type{Ty}) where {S<:Real,Ty<:Complex} =
    Ty(-zero(real(Ty)), zero(real(Ty)))

function rounding_depth(::typeof(gemv!), ::Reference, ::Type{T}, m::Integer,
                        k::Integer) where {T<:Number}
    check_dims(m, k)
    m == 0 && return 0
    if T <: Complex
        return k == 0 ? 2 : 2 * Int(k) + 2
    end
    return k == 0 ? 1 : Int(k) + 1
end

function underflow_weight(::typeof(gemv!), ::Reference, ::Type{T}, α::Number, m::Integer,
                          k::Integer) where {T<:Number}
    check_dims(m, k)
    αT = convert_scalar(:gemv!, :α, T, α)
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        return mul_up(SQRT2_UP, add_up(mul_up(up(2k), a), 4.0))
    end
    return add_up(mul_up(up(abs(αT)), up(k)), 2.0)
end

# Machine integers with `trans = 'N'`: wrapping arithmetic is exact modulo
# 2^n, so every order of the terms gives the bits of the order above, and y
# takes `β y` and then the columns of A scaled by `α x[j]`, which reads A
# along its columns, as the integer `gemm!` does.
function gemv_kernel!(::Reference, ::Layout, ::NoTrans, α::Number,
                      A::AbstractMatrix{<:Base.BitInteger}, x::AbstractVector{<:Base.BitInteger},
                      β::Number, y::AbstractVector{<:Base.BitInteger}, m::Int, n::Int)
    S = accumulator_type(eltype(A), eltype(x), eltype(y))
    a, b = convert(S, α), convert(S, β)
    @inbounds for i in 1:m
        y[i] = exact_zero(b) ? zero(S) : b * convert(S, y[i])
    end
    @inbounds for j in 1:n
        t = a * convert(S, x[j])
        for i in 1:m
            y[i] = convert(S, y[i]) + convert(S, A[i, j]) * t
        end
    end
    return y
end
