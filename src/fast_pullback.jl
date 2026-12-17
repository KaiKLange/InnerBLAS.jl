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

# The pullbacks of the factorizations, inverses and factor solves run Fast
# steps on arrays of one BLAS type and the reference steps otherwise.
check_pullback_algorithm(kernel::Symbol, ::Fast, arrays::AbstractArray...) =
    check_vectorized(kernel, arrays...)
# The algorithm of the steps of a factorization pullback with `Fast`: `Fast`
# without its profile where the default is a tiled algorithm, for arrays of
# one BLAS type, and the default, the reference, otherwise. Profiles do not
# change direct pullbacks.
fast_factor_pullback(alg::Fast, default::Algorithm) =
    default isa BySize ? with_policy_profile(alg, nothing) : default
potrf_pullback!(uplo::AbstractChar, F::AbstractMatrix, Fbar::AbstractMatrix,
                ws::Workspace, alg::Fast) =
    potrf_pullback_checked!(uplo, F, Fbar, ws,
                            fast_factor_pullback(alg, default_algorithm(potrf_pullback!, F, Fbar)))
getrf_pullback!(F::AbstractMatrix, ipiv::AbstractVector, Fbar::AbstractMatrix,
                ws::Workspace, alg::Fast) =
    getrf_pullback_checked!(F, ipiv, Fbar, ws,
                            fast_factor_pullback(alg, default_algorithm(getrf_pullback!, F, ipiv,
                                                                        Fbar)))
potrs_pullback!(uplo::AbstractChar, F::AbstractMatrix, X::AbstractMatrix,
                Xbar::AbstractMatrix, beta::Number, Fbar::AbstractMatrix,
                ws::Workspace, alg::Fast) =
    potrs_pullback_checked!(uplo, F, X, Xbar, beta, Fbar, ws,
                            fast_factor_pullback(alg, default_algorithm(potrs_pullback!, F, X,
                                                                        Xbar, Fbar)))
getrs_pullback!(trans::AbstractChar, F::AbstractMatrix, ipiv::AbstractVector,
                X::AbstractMatrix, Xbar::AbstractMatrix, beta::Number,
                Fbar::AbstractMatrix, ws::Workspace, alg::Fast) =
    getrs_pullback_checked!(trans, F, ipiv, X, Xbar, beta, Fbar, ws,
                            fast_factor_pullback(alg, default_algorithm(getrs_pullback!, F, ipiv,
                                                                        X, Xbar, Fbar)))
potrf_pullback_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T} =
    potrf_pullback_bytes(T, n, fast_factor_pullback(alg, default_gemm(T)))
getrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast) where {T} =
    getrf_pullback_bytes(T, m, n, fast_factor_pullback(alg, default_gemm(T)))
potrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer, alg::Fast) where {T} =
    potrs_pullback_bytes(T, n, r, fast_factor_pullback(alg, default_gemm(T)))
getrs_pullback_workspace_size(::Type{T}, n::Integer, r::Integer, alg::Fast) where {T} =
    getrs_pullback_bytes(T, n, r, fast_factor_pullback(alg, default_gemm(T)))

trtri_pullback!(uplo::AbstractChar, diag::AbstractChar, X::AbstractMatrix,
                Xbar::AbstractMatrix, ws::Workspace, alg::Fast) =
    trtri_pullback_checked!(uplo, diag, X, Xbar, ws,
                            fast_factor_pullback(alg, default_algorithm(trtri_pullback!, X, Xbar)))
potri_pullback!(uplo::AbstractChar, F::AbstractMatrix, Cbar::AbstractMatrix,
                ws::Workspace, alg::Fast) =
    potri_pullback_checked!(uplo, F, Cbar, ws,
                            fast_factor_pullback(alg, default_algorithm(potri_pullback!, F, Cbar)))
trtri_pullback_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T} =
    trtri_pullback_bytes(T, n, fast_factor_pullback(alg, default_gemm(T)))
potri_pullback_workspace_size(::Type{T}, n::Integer, alg::Fast) where {T} =
    potri_pullback_bytes(T, n, fast_factor_pullback(alg, default_gemm(T)))

function fast_qr_pullback(::Type{T}, alg::Fast, primal_workspace::Union{Bool,Nothing},
                          m::Integer, n::Integer) where {T}
    primal_workspace === nothing && throw(ArgumentError(
        "Fast QR pullback: specify primal_workspace=true or false to match the primal call"))
    blocked = primal_workspace || takes_task_workspace(geqrf!, alg, T, (m, n))
    return blocked ? fast_qr_blocked(T, alg, m, n) : default_geqrf(T)
end
function geqrf_pullback!(F::AbstractMatrix, tau::AbstractVector, Fbar::AbstractMatrix,
                         taubar::AbstractVector, ws::Workspace, alg::Fast;
                         primal_workspace::Union{Bool,Nothing}=nothing)
    T = eltype(F)
    (eltype(tau) === T && eltype(Fbar) === T && eltype(taubar) === T) ||
        throw(ArgumentError("Fast QR pullback: factors and cotangents must have the same element type"))
    inner = fast_qr_pullback(T, alg, primal_workspace, size(F, 1), size(F, 2))
    return geqrf_pullback!(F, tau, Fbar, taubar, ws, inner)
end
geqrf_pullback_workspace_size(::Type{T}, m::Integer, n::Integer, alg::Fast;
                               primal_workspace::Union{Bool,Nothing}=nothing) where {T} =
    geqrf_pullback_workspace_size(T, m, n, fast_qr_pullback(T, alg, primal_workspace, m, n))
