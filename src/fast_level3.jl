# Keep the default driver's packing and fallback decisions intact.
function gemm_checked!(fa::OpFlag, fb::OpFlag, alpha::Number, A::AbstractMatrix,
                       B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    m, n, k, T = gemm_entry(fa, fb, alpha, A, B, beta, C, nothing)
    ws === nothing || check_workspace(:gemm!, ws, gemm_workspace_size(T, m, n, k, alg))
    return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws,
                         default_algorithm(gemm!, A, B, C))
end

gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, ::Fast) where {T} =
    gemm_workspace_size(T, m, n, k, default_gemm(T))
gemm_workspace_size(::Type{T}, ::Fast) where {T} =
    gemm_workspace_size(T, default_gemm(T))

# Mixed operands can select Reference even when their promotion is a BLAS type.
function rounding_depth(f::typeof(gemm!), ::Fast, ::Type{T}, m::Integer,
                        n::Integer, k::Integer) where {T<:Number}
    return max(rounding_depth(f, default_gemm(T), T, m, n, k),
               rounding_depth(f, Reference(), T, m, n, k))
end
function underflow_weight(f::typeof(gemm!), ::Fast, ::Type{T}, alpha::Number,
                          m::Integer, n::Integer, k::Integer) where {T<:Number}
    return max(underflow_weight(f, default_gemm(T), T, alpha, m, n, k),
               underflow_weight(f, Reference(), T, alpha, m, n, k))
end
