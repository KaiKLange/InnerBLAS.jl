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

function fast_widened_gemv(alg::Widened{F,Fast}, arrays::AbstractArray...) where {F}
    S = compute_type(alg, arrays...)
    inner = vectorized_supported(S, arrays...) ? default_gemv(S) : Reference()
    return Widened{F}(inner)
end
function gemv_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                       x::AbstractVector, beta::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    T = compute_type(alg, A, x, y)
    ws === nothing || check_workspace(:gemv!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_checked!(flag, alpha, A, x, beta, y, ws, fast_widened_gemv(alg, A, x, y))
end
function gemv_workspace_size(::Type{T}, m::Integer, n::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemv_workspace_size(S, m, n, default_gemv(S))
end
rounding_depth(f::typeof(gemv!), alg::Widened{F,Fast}, ::Type{T},
               m::Integer, n::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), m, n)
underflow_weight(f::typeof(gemv!), alg::Widened{F,Fast}, ::Type{T}, alpha::Number,
                 m::Integer, n::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, m, n)

function gemv_batch_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                             X::AbstractMatrix, beta::Number, Y::AbstractMatrix,
                             ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    check_arrays(:gemv_batch!, A, X, Y)
    m, n = op_size(flag, A)
    b = size(X, 2)
    (size(X, 1) == n && size(Y) == (m, b)) ||
        throw_batch_dims(:gemv_batch!, "op(A) has size $m × $n, X has size $(size(X, 1)) " *
                                       "× $b, Y has size $(size(Y, 1)) × $(size(Y, 2))")
    T = compute_type(alg, A, X, Y)
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_batch_checked!(flag, alpha, A, X, beta, Y, ws,
                               fast_widened_gemv(alg, A, X, Y))
end

function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool,
                             flag::OpFlag, unit::Bool, A::AbstractMatrix,
                             x::AbstractVector, ws::Union{Workspace,Nothing},
                             alg::Widened{F,Fast}) where {F}
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = vector_length(x)
    size(A) == (n, n) || throw_triangular_dims(kernel, size(A), n)
    T = compute_type(alg, A, x)
    ws === nothing || check_workspace(kernel, ws, trsv_workspace_size(T, n, alg))
    inner = ws !== nothing && vectorized_supported(T, A, x) ?
            default_triangular(T) : Reference()
    return triangular_checked!(f, upper, flag, unit, A, x, ws, Widened{F}(inner))
end
function trsv_workspace_size(::Type{T}, n::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return trsv_workspace_size(S, n, Widened{F}(default_triangular(S)))
end
for f in (:trsv!, :trmv!)
    @eval begin
        rounding_depth(f::typeof($f), alg::Widened{F,Fast}, ::Type{T},
                       n::Integer) where {F<:AbstractFloat,T<:Number} =
            rounding_depth(f, alg.inner, widened(alg, T), n)
        underflow_weight(f::typeof($f), alg::Widened{F,Fast}, ::Type{T},
                         n::Integer) where {F<:AbstractFloat,T<:Number} =
            underflow_weight(f, alg.inner, widened(alg, T), n)
    end
end

function fast_widened_gemm(alg::Widened{F,Fast}, arrays::AbstractArray...) where {F}
    S = compute_type(alg, arrays...)
    inner = vectorized_supported(S, arrays...) ? default_gemm(S) : Reference()
    return Widened{F}(inner)
end
function gemm_checked!(fa::OpFlag, fb::OpFlag, alpha::Number, A::AbstractMatrix,
                       B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    check_arrays(:gemm!, A, B, C)
    m, n, k = check_gemm_dims(fa, fb, A, B, C)
    T = compute_type(alg, A, B, C)
    ws === nothing || check_workspace(:gemm!, ws, gemm_workspace_size(T, m, n, k, alg))
    return gemm_checked!(fa, fb, alpha, A, B, beta, C, ws, fast_widened_gemm(alg, A, B, C))
end
function gemm_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemm_workspace_size(S, m, n, k, default_gemm(S))
end
function gemm_workspace_size(::Type{T}, alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return gemm_workspace_size(S, default_gemm(S))
end
rounding_depth(f::typeof(gemm!), alg::Widened{F,Fast}, ::Type{T}, m::Integer,
               n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), m, n, k)
underflow_weight(f::typeof(gemm!), alg::Widened{F,Fast}, ::Type{T}, alpha::Number,
                 m::Integer, n::Integer, k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, m, n, k)
function storage_roundings(::typeof(gemm!), ::Widened{F,Fast}, m::Integer,
                            n::Integer, k::Integer) where {F<:AbstractFloat}
    check_dims(m, n, k)
    # This query has no element type: bound every native default and Reference.
    return max(1, map(T -> storage_blocks(default_gemm(T), k),
                      (Float32, Float64, ComplexF32, ComplexF64))...)
end

# The batch interface has no workspace, matching standalone workspace-free solves.
trsv_batch!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
            A::AbstractArray{<:Any,3}, X::AbstractMatrix,
            ::Widened{F,Fast}) where {F} =
    trsv_batch!(uplo, trans, diag, A, X, Widened{F}(Reference()))

function trmm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    left = side isa Bool ? side : side === Val(true)
    check_arrays(:trmm!, A, B)
    m, n = size(B)
    k = left ? m : n
    size(A) == (k, k) || throw_trmm_dims(left, size(A), size(B))
    T = compute_type(alg, A, B)
    ws === nothing || check_workspace(:trmm!, ws,
        trmm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = ws !== nothing && vectorized_supported(T, A, B) ?
            default_triangular(T) : Reference()
    return trmm_checked!(side, upper, fa, unit, alpha, A, B, ws, Widened{F}(inner))
end
function trmm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return trmm_workspace_size(S, side, m, n, Widened{F}(default_triangular(S)))
end
rounding_depth(f::typeof(trmm!), alg::Widened{F,Fast}, ::Type{T},
               k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), k)
underflow_weight(f::typeof(trmm!), alg::Widened{F,Fast}, ::Type{T}, alpha::Number,
                 k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, k)

function trsm_checked!(side::Union{Bool,Val{true},Val{false}}, upper::Bool, fa::OpFlag,
                       unit::Bool, alpha::Number, A::AbstractMatrix, B::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    left = side isa Bool ? side : side === Val(true)
    reference = Widened{F}(Reference())
    m, n, T, _ = trsm_entry(left, alpha, A, B, reference)
    ws === nothing || check_workspace(:trsm!, ws,
        trsm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    inner = vectorized_supported(T, A, B) ? default_trsm(T) : Reference()
    return trsm_checked!(side, upper, fa, unit, alpha, A, B, ws, Widened{F}(inner))
end
function trsm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    inner = default_trsm(S)
    if inner isa Sided
        # Keep the two query calls separate: merging the algorithms can box
        # the result when the side is known only at run time.
        if side_flag(side)
            return trsm_workspace_size(S, side, m, n, Widened{F}(inner.left))
        else
            return trsm_workspace_size(S, side, m, n, Widened{F}(inner.right))
        end
    end
    return trsm_workspace_size(S, side, m, n, Widened{F}(inner))
end
function trsm_side_bound(::Type{T}, side::Char,
                          alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return trsm_side_bound(S, side, Widened{F}(default_trsm(S)))
end
rounding_depth(f::typeof(trsm!), alg::Widened{F,Fast}, ::Type{T},
               k::Integer) where {F<:AbstractFloat,T<:Number} =
    rounding_depth(f, alg.inner, widened(alg, T), k)
underflow_weight(f::typeof(trsm!), alg::Widened{F,Fast}, ::Type{T}, alpha::Number,
                 k::Integer) where {F<:AbstractFloat,T<:Number} =
    underflow_weight(f, alg.inner, widened(alg, T), alpha, k)

function symm_checked!(kernel::Symbol, herm::Val, left::Bool, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, B::AbstractMatrix, beta::Number, C::AbstractMatrix,
                       ws::Union{Workspace,Nothing}, alg::Widened{F,Fast}) where {F}
    check_arrays(kernel, A, B, C)
    m, n = size(C)
    k = left ? m : n
    (size(A) == (k, k) && size(B) == (m, n)) ||
        throw_symm_dims(kernel, left, size(A), size(B), size(C))
    T = compute_type(alg, A, B, C)
    ws === nothing || check_workspace(kernel, ws,
        symm_workspace_size(T, left ? 'L' : 'R', m, n, alg))
    return symm_checked!(kernel, herm, left, uplo, alpha, A, B, beta, C, ws,
                         fast_widened_gemm(alg, A, B, C))
end
function symm_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return symm_workspace_size(S, side, m, n, default_gemm(S))
end
function symm_workspace_size(::Type{T}, alg::Widened{F,Fast}) where {T,F<:AbstractFloat}
    S = widened(alg, T)
    return symm_workspace_size(S, default_gemm(S))
end
