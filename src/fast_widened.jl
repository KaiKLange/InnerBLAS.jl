# SIMD widths count compute lanes. Unsupported storage combinations retain
# the widened reference path, including dual and mixed element types.
function fast_widened_dot(f::DotKernel, alg::Widened{F,Fast}, x::AbstractVector,
                          y::AbstractVector) where {F}
    check_arrays(nameof(f), x, y)
    S = dot_result_type(alg, x, y)
    inner = vectorized_supported(S, x, y) ? default_algorithm(f, S) : Reference()
    return Widened{F}(inner)
end
for f in (:dot, :dotc, :dotu)
    @eval begin
        $f(x::AbstractVector, y::AbstractVector, alg::Widened{F,Fast}) where {F} =
            $f(x, y, fast_widened_dot($f, alg, x, y))
        rounding_depth(f::typeof($f), alg::Widened{F,Fast}, ::Type{T},
                       n::Integer) where {F<:AbstractFloat,T<:Number} =
            rounding_depth(f, alg.inner, widened(alg, T), n)
        underflow_weight(f::typeof($f), alg::Widened{F,Fast}, ::Type{T},
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
            underflow_weight(f, alg.inner, widened(alg, T), n)
    end
end
