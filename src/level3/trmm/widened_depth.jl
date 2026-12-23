# The widened vectorized product: the vectorized product in the compute type
# `S` on copies of the triangle of `A` and of `B` in the workspace, converted
# exactly, with columns with unit stride for every layout of `A` and `B`; the
# copy of `B` is then stored into `B`, each element rounded once. The bits
# are those of `Vectorized` in `S` on arrays with unit stride of the converted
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
# plus the scaling by α, a product and an FMA for a complex scalar,
# or one product for a real scalar.
# `Packed` has the bits, and so the bounds, of `Reference`.
rounding_depth(::typeof(trmm!), ::Packed, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, Reference(), T, k)
underflow_weight(::typeof(trmm!), ::Packed, ::Type{T}, α::Number, k::Integer) where {T<:Number} =
    underflow_weight(trmm!, Reference(), T, α, k)
rounding_depth(::typeof(trmm!), ::BySize, ::Type{T}, k::Integer) where {T<:Number} =
    rounding_depth(trmm!, default_triangular(T), T, k)
underflow_weight(::typeof(trmm!), ::BySize, ::Type{T}, α::Number,
                 k::Integer) where {T<:Number} =
    underflow_weight(trmm!, default_triangular(T), T, α, k)
function rounding_depth(::typeof(trmm!), alg::Union{Reference,Vectorized}, ::Type{T},
                        k::Integer) where {T<:Number}
    check_dims(k)
    k == 0 && return 0
    return rounding_depth(trmv!, alg, T, k) + rounding_depth(scal!, Reference(), T, k)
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
