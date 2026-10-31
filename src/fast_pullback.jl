# Resolve the derivative composition using its operands, independently of the primal.
function gemm_pullback!(kernel::Symbol, cot_a::Bool, ta::Char, tb::Char, alpha::Number,
                        M::AbstractMatrix, Cbar::AbstractMatrix, beta::Number,
                        out::AbstractMatrix, m::Int, n::Int, k::Int, ws::Workspace, ::Fast)
    f = cot_a ? gemm_pullback_a! : gemm_pullback_b!
    return gemm_pullback!(kernel, cot_a, ta, tb, alpha, M, Cbar, beta, out, m, n, k, ws,
                          default_algorithm(f, M, Cbar, out))
end
function symm_pullback_a_checked!(kernel::Symbol, herm::Bool, side::AbstractChar,
                                  uplo::AbstractChar, alpha::Number, B::AbstractMatrix,
                                  Cbar::AbstractMatrix, beta::Number, out::AbstractMatrix,
                                  ws::Workspace, ::Fast)
    f = herm ? hemm_pullback_a! : symm_pullback_a!
    return symm_pullback_a_checked!(kernel, herm, side, uplo, alpha, B, Cbar, beta, out, ws,
                                    default_algorithm(f, B, Cbar, out))
end
function symm_pullback_b_checked!(kernel::Symbol, herm::Bool, side::AbstractChar,
                                  uplo::AbstractChar, alpha::Number, A::AbstractMatrix,
                                  Cbar::AbstractMatrix, beta::Number, out::AbstractMatrix,
                                  ws::Workspace, ::Fast)
    f = herm ? hemm_pullback_b! : symm_pullback_b!
    return symm_pullback_b_checked!(kernel, herm, side, uplo, alpha, A, Cbar, beta, out, ws,
                                    default_algorithm(f, A, Cbar, out))
end
function rank_k_pullback!(kernel::Symbol, herm::Val, uplo::AbstractChar, trans::AbstractChar,
                          alpha::Number, A::AbstractMatrix, Cbar::AbstractMatrix, beta::Number,
                          out::AbstractMatrix, ws::Workspace, ::Fast)
    f = herm === Val(true) ? herk_pullback! : syrk_pullback!
    return rank_k_pullback!(kernel, herm, uplo, trans, alpha, A, Cbar, beta, out, ws,
                            default_algorithm(f, A, Cbar, out))
end

gemm_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, k::Integer, ::Fast) where {T} =
    gemm_pullback_workspace_size(T, m, n, k, default_gemm(T))
symm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              ::Fast) where {T} =
    symm_pullback_workspace_size(T, side, m, n, default_gemm(T))
syrk_pullback_workspace_size(::Type{T}, n::Integer, k::Integer, ::Fast) where {T} =
    syrk_pullback_workspace_size(T, n, k, default_gemm(T))

for f in (:trsm_pullback!, :trmm_pullback!)
    @eval function $f(side::AbstractChar, uplo::AbstractChar, trans::AbstractChar,
                     diag::AbstractChar, alpha::Number, A::AbstractMatrix,
                     B::AbstractMatrix, Xbar::AbstractMatrix, beta::Number,
                     Abar::AbstractMatrix, ws::Workspace, ::Fast)
        return $f(side, uplo, trans, diag, alpha, A, B, Xbar, beta, Abar, ws,
                  default_algorithm($f, A, B, Xbar, Abar))
    end
end
trsm_cotangent_b!(side::AbstractChar, uplo::AbstractChar, trans::AbstractChar,
                  diag::AbstractChar, alpha::Number, A::AbstractMatrix, Xbar::AbstractMatrix,
                  ws::Workspace, ::Fast) =
    trsm_cotangent_b!(side, uplo, trans, diag, alpha, A, Xbar, ws,
                      default_algorithm(trsm_pullback!, A, Xbar, Xbar, A))
trsm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              ::Fast) where {T} =
    trsm_pullback_workspace_size(T, side, m, n, default_gemm(T))
trmm_pullback_workspace_size(::Type{T}, side::AbstractChar, m::Integer, n::Integer,
                              ::Fast) where {T} =
    trmm_pullback_workspace_size(T, side, m, n, default_gemm(T))

potrf_pullback!(uplo::AbstractChar, F::AbstractMatrix, Fbar::AbstractMatrix,
                ws::Workspace, ::Fast) =
    potrf_pullback!(uplo, F, Fbar, ws, default_algorithm(potrf_pullback!, F, Fbar))
getrf_pullback!(F::AbstractMatrix, ipiv::AbstractVector, Fbar::AbstractMatrix,
                ws::Workspace, ::Fast) =
    getrf_pullback!(F, ipiv, Fbar, ws, default_algorithm(getrf_pullback!, F, ipiv, Fbar))
potrs_pullback!(uplo::AbstractChar, F::AbstractMatrix, X::AbstractMatrix,
                Xbar::AbstractMatrix, beta::Number, Fbar::AbstractMatrix,
                ws::Workspace, ::Fast) =
    potrs_pullback!(uplo, F, X, Xbar, beta, Fbar, ws,
                    default_algorithm(potrs_pullback!, F, X, Xbar, Fbar))
getrs_pullback!(trans::AbstractChar, F::AbstractMatrix, ipiv::AbstractVector,
                X::AbstractMatrix, Xbar::AbstractMatrix, beta::Number,
                Fbar::AbstractMatrix, ws::Workspace, ::Fast) =
    getrs_pullback!(trans, F, ipiv, X, Xbar, beta, Fbar, ws,
                    default_algorithm(getrs_pullback!, F, ipiv, X, Xbar, Fbar))
potrf_pullback_workspace_size(::Type{T}, n::Integer, ::Fast) where {T} =
    potrf_pullback_workspace_size(T, n, default_gemm(T))
for query in (:getrf_pullback_workspace_size, :potrs_pullback_workspace_size,
              :getrs_pullback_workspace_size)
    @eval $query(::Type{T}, m::Integer, n::Integer, ::Fast) where {T} =
        $query(T, m, n, default_gemm(T))
end

trtri_pullback!(uplo::AbstractChar, diag::AbstractChar, X::AbstractMatrix,
                Xbar::AbstractMatrix, ws::Workspace, ::Fast) =
    trtri_pullback!(uplo, diag, X, Xbar, ws, default_algorithm(trtri_pullback!, X, Xbar))
potri_pullback!(uplo::AbstractChar, F::AbstractMatrix, Cbar::AbstractMatrix,
                ws::Workspace, ::Fast) =
    potri_pullback!(uplo, F, Cbar, ws, default_algorithm(potri_pullback!, F, Cbar))
for query in (:trtri_pullback_workspace_size, :potri_pullback_workspace_size)
    @eval $query(::Type{T}, n::Integer, ::Fast) where {T} = $query(T, n, default_gemm(T))
end

function fast_qr_pullback(::Type{T}, alg::Fast, primal_workspace::Union{Bool,Nothing}) where {T}
    primal_workspace === nothing && throw(ArgumentError(
        "Fast QR pullback: specify primal_workspace=true or false to match the primal call"))
    return primal_workspace ? fast_qr_blocked(T, alg) : fast_qr(T, nothing, alg)
end
function geqrf_pullback!(F::AbstractMatrix, tau::AbstractVector, Fbar::AbstractMatrix,
                         taubar::AbstractVector, ws::Workspace, alg::Fast;
                         primal_workspace::Union{Bool,Nothing}=nothing)
    T = eltype(F)
    (eltype(tau) === T && eltype(Fbar) === T && eltype(taubar) === T) ||
        throw(ArgumentError("Fast QR pullback: factors and cotangents must have the same element type"))
    return geqrf_pullback!(F, tau, Fbar, taubar, ws,
                           fast_qr_pullback(T, alg, primal_workspace))
end
geqrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast;
                               primal_workspace::Union{Bool,Nothing}=nothing) where {T} =
    geqrf_pullback_workspace_size(T, m, n, fast_qr_pullback(T, alg, primal_workspace))
