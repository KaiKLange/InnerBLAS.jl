# Resolve after flag parsing so wrapper and character forms share selection.
function gemv_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                       x::AbstractVector, beta::Number, y::AbstractVector,
                       ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:gemv!, A, x, y)
    m, n = check_gemv_dims(flag, A, x, y)
    T = promote_type(eltype(A), eltype(x), eltype(y))
    ws === nothing || check_workspace(:gemv!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_checked!(flag, alpha, A, x, beta, y, ws, default_algorithm(gemv!, A, x, y))
end

function symv_checked!(kernel::Symbol, herm::Val, uplo::UpLo, alpha::Number,
                       A::AbstractMatrix, x::AbstractVector, beta::Number,
                       y::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(kernel, A, x, y)
    n = check_symv_dims(kernel, A, x, y)
    T = promote_type(eltype(A), eltype(x), eltype(y))
    ws === nothing || check_workspace(kernel, ws, symv_workspace_size(T, n, alg))
    f = herm === Val(true) ? hemv! : symv!
    return symv_checked!(kernel, herm, uplo, alpha, A, x, beta, y, ws,
                         default_algorithm(f, A, x, y))
end

function triangular_checked!(f::Union{typeof(trsv!),typeof(trmv!)}, upper::Bool,
                             flag::OpFlag, unit::Bool, A::AbstractMatrix,
                             x::AbstractVector, ws::Union{Workspace,Nothing}, alg::Fast)
    kernel = f === trsv! ? :trsv! : :trmv!
    check_arrays(kernel, A, x)
    n = vector_length(x)
    size(A) == (n, n) || throw_triangular_dims(kernel, size(A), n)
    T = promote_type(eltype(A), eltype(x))
    ws === nothing || check_workspace(kernel, ws, trsv_workspace_size(T, n, alg))
    return triangular_checked!(f, upper, flag, unit, A, x, ws, default_algorithm(f, A, x))
end

for f in (:ger!, :geru!, :gerc!)
    @eval $f(alpha::Number, x::AbstractVector, y::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(alpha, x, y, A, default_algorithm($f, x, y, A))
end
for f in (:syr!, :her!)
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, A::AbstractMatrix,
             ::Fast) = $f(uplo, alpha, x, A, default_algorithm($f, x, A))
end
for f in (:syr2!, :her2!)
    @eval $f(uplo::AbstractChar, alpha::Number, x::AbstractVector, y::AbstractVector,
             A::AbstractMatrix, ::Fast) = $f(uplo, alpha, x, y, A,
                                           default_algorithm($f, x, y, A))
end

# Queries cover the homogeneous default and the mixed-type reference fallback.
# The reference needs no scratch, so the homogeneous query bounds both paths.
gemv_workspace_size(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
    gemv_workspace_size(T, m, n, default_algorithm(gemv!, T))
symv_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    symv_workspace_size(T, n, default_algorithm(symv!, T))
trsv_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    trsv_workspace_size(T, n, default_algorithm(trsv!, T))

function rounding_depth(f::Union{typeof(gemv!),GerKernel}, ::Fast, ::Type{T},
                        m::Integer, n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_algorithm(f, T), T, m, n),
               rounding_depth(f, Reference(), T, m, n))
end
function underflow_weight(f::Union{typeof(gemv!),GerKernel}, ::Fast, ::Type{T},
                          alpha::Number, m::Integer, n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, alpha, m, n),
               underflow_weight(f, Reference(), T, alpha, m, n))
end
function rounding_depth(f::Union{typeof(trsv!),typeof(trmv!)}, ::Fast, ::Type{T},
                        n::Integer) where {T<:Number}
    return max(rounding_depth(f, default_algorithm(f, T), T, n),
               rounding_depth(f, Reference(), T, n))
end
function underflow_weight(f::Union{typeof(trsv!),typeof(trmv!)}, ::Fast, ::Type{T},
                          n::Integer) where {T<:Number}
    return max(underflow_weight(f, default_algorithm(f, T), T, n),
               underflow_weight(f, Reference(), T, n))
end
# SYMV/HEMV already use a common reference bound for every algorithm. The
# rank-1/2 bounds delegate to GER, whose Fast methods cover both selections.

# Resolve once for the whole batch, including the output type of batched norms.
for f in (:ger_batch!, :gerc_batch!)
    @eval $f(alpha::Number, X::AbstractMatrix, Y::AbstractMatrix,
             A::AbstractArray{<:Any,3}, ::Fast) =
        $f(alpha, X, Y, A, default_algorithm($f, X, Y, A))
end
trsv_batch!(uplo::AbstractChar, trans::AbstractChar, diag::AbstractChar,
            A::AbstractArray{<:Any,3}, X::AbstractMatrix, ::Fast) =
    trsv_batch!(uplo, trans, diag, A, X, default_algorithm(trsv_batch!, A, X))
nrm2_batch!(r::AbstractVector, X::AbstractMatrix, ::Fast) =
    nrm2_batch!(r, X, default_algorithm(nrm2_batch!, r, X))

function gemv_batch_checked!(flag::OpFlag, alpha::Number, A::AbstractMatrix,
                             X::AbstractMatrix, beta::Number, Y::AbstractMatrix,
                             ws::Union{Workspace,Nothing}, alg::Fast)
    check_arrays(:gemv_batch!, A, X, Y)
    m, n = op_size(flag, A)
    b = size(X, 2)
    (size(X, 1) == n && size(Y) == (m, b)) ||
        throw_batch_dims(:gemv_batch!, "op(A) has size $m × $n, X has size $(size(X, 1)) " *
                                       "× $b, Y has size $(size(Y, 1)) × $(size(Y, 2))")
    T = promote_type(eltype(A), eltype(X), eltype(Y))
    ws === nothing || check_workspace(:gemv_batch!, ws, gemv_workspace_size(T, m, n, alg))
    return gemv_batch_checked!(flag, alpha, A, X, beta, Y, ws,
                               default_algorithm(gemv_batch!, A, X, Y))
end
