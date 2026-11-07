# LU derivatives hold the recorded pivot permutation fixed within each rule.

# The rows of M interchanged as ipiv records, in order (P M), or in the
# reverse order (Pᵀ M).
function swap_rows!(M::AbstractMatrix, ipiv::AbstractVector, forward::Bool)
    n = length(ipiv)
    for j in (forward ? (1:n) : (n:-1:1))
        p = ipiv[j]
        p == j && continue
        for c in axes(M, 2)
            M[j, c], M[p, c] = M[p, c], M[j, c]
        end
    end
    return M
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.getrf!)}, ::Type,
                             A::Annotation{<:AbstractMatrix}, ipiv::Annotation{<:AbstractVector},
                             rest::Annotation...)
    _, _, info = primal_call(() -> IB.getrf!(A.val, ipiv.val, map(value, rest)...))
    if A isa Duplicated
        # With X = P dA and the leading blocks L₁ and U₁ of order k:
        # Z = L₁⁻¹ X₁ U₁⁻¹, dL₁ = L₁ tril₋(Z) and dU₁ = triu(Z) U₁; the rows
        # of L below, dL₂ = (X₂ - L₂ dU₁) U₁⁻¹, or the columns of U to the
        # right, dU₂ = L₁⁻¹ (X₂ - dL₁ U₂), in the layout of the factors.
        F, p = A.val, ipiv.val
        T = eltype(F)
        o = one(real(T))
        m, n = size(F)
        k = min(m, n)
        F1 = view(F, 1:k, 1:k)
        X = swap_rows!(copy(A.dval), p, true)
        Z = X[1:k, 1:k]
        IB.trsm!('L', 'L', 'N', 'U', o, F1, Z)
        IB.trsm!('R', 'U', 'N', 'N', o, F1, Z)
        dL = [i > j ? Z[i, j] : zero(T) for i in 1:k, j in 1:k]
        dU = [i <= j ? Z[i, j] : zero(T) for i in 1:k, j in 1:k]
        IB.trmm!('L', 'L', 'N', 'U', o, F1, dL)
        IB.trmm!('R', 'U', 'N', 'N', o, F1, dU)
        A.dval[1:k, 1:k] .= ifelse.([i > j for i in 1:k, j in 1:k], dL, dU)
        if m > n
            Y = X[(k + 1):m, :] .- ibmul('N', F[(k + 1):m, 1:k], 'N', dU)
            IB.trsm!('R', 'U', 'N', 'N', o, F1, Y)
            A.dval[(k + 1):m, :] .= Y
        elseif m < n
            Y = X[:, (k + 1):n] .- ibmul('N', dL, 'N', F[1:k, (k + 1):n])
            IB.trsm!('L', 'L', 'N', 'U', o, F1, Y)
            A.dval[:, (k + 1):n] .= Y
        end
    end
    return factor_return(config, A, (ipiv.val, info))
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.getrf!)}, ::Type,
                                      A::Annotation{<:AbstractMatrix},
                                      ipiv::Annotation{<:AbstractVector}, rest::Annotation...)
    _, _, info = IB.getrf!(A.val, ipiv.val, map(value, rest)...)
    ow = overwritten(config)
    keepF = ow[2] && A isa Duplicated ? copy(A.val) : nothing
    keepP = A isa Duplicated ? copy(ipiv.val) : nothing
    return augmented_factor_return(config, A, (ipiv.val, info), (keepF, keepP))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.getrf!)}, dret, tape,
                             A::Annotation{<:AbstractMatrix}, ipiv::Annotation{<:AbstractVector},
                             rest::Annotation...)
    keepF, keepP = tape
    if A isa Duplicated
        F = keepF === nothing ? A.val : keepF
        T = eltype(F)
        alg = IB.default_algorithm(IB.gemm!, T)
        ws = zeros(UInt8, IB.getrf_pullback_workspace_size(T, size(F, 1), size(F, 2), alg))
        IB.getrf_pullback!(F, keepP, A.dval, ws, alg)
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.getrs!)}, ::Type,
                             trans::Const{<:AbstractChar}, F, ipiv::Annotation{<:AbstractVector},
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    t = uppercase(trans.val)
    primal_call(() -> IB.getrs!(t, value(F), ipiv.val, B.val, map(value, rest)...))
    if B isa Duplicated
        # dX = op(M)⁻¹ (dB - op(dM) X) with dM = Pᵀ (dL U + L dU).
        dX, X, p = B.dval, B.val, ipiv.val
        if F isa Duplicated
            Fv = value(F)
            T = eltype(X)
            n = size(Fv, 1)
            Lm = [i > j ? Fv[i, j] : i == j ? one(T) : zero(T) for i in 1:n, j in 1:n]
            Um = [i <= j ? Fv[i, j] : zero(T) for i in 1:n, j in 1:n]
            dL = [i > j ? F.dval[i, j] : zero(T) for i in 1:n, j in 1:n]
            dU = [i <= j ? F.dval[i, j] : zero(T) for i in 1:n, j in 1:n]
            if t == 'N'
                R = ibmul('N', dL, 'N', ibmul('N', Um, 'N', X)) .+
                    ibmul('N', Lm, 'N', ibmul('N', dU, 'N', X))
                swap_rows!(R, p, false)
            else
                Y = swap_rows!(copy(X), p, true)
                R = ibmul(t, Um, 'N', ibmul(t, dL, 'N', Y)) .+
                    ibmul(t, dU, 'N', ibmul(t, Lm, 'N', Y))
            end
            dX .-= R
        end
        IB.getrs!(t, value(F), p, dX)
    end
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.getrs!)}, ::Type,
                                      trans::Const{<:AbstractChar}, F,
                                      ipiv::Annotation{<:AbstractVector},
                                      B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepF = ow[3] && B isa Duplicated ? copy(value(F)) : nothing
    keepP = B isa Duplicated ? copy(ipiv.val) : nothing
    IB.getrs!(trans.val, value(F), ipiv.val, B.val, map(value, rest)...)
    keepX = ow[5] && F isa Duplicated && B isa Duplicated ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepF, keepP, keepX))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.getrs!)}, dret, tape,
                             trans::Const{<:AbstractChar}, F, ipiv::Annotation{<:AbstractVector},
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepF, keepP, keepX = tape
    B isa Duplicated || return (nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
    Fv = keepF === nothing ? value(F) : keepF
    X = keepX === nothing ? B.val : keepX
    T = eltype(Fv)
    t = uppercase(trans.val)
    if F isa Duplicated
        n, r = size(X)
        alg = IB.default_algorithm(IB.gemm!, T)
        ws = zeros(UInt8, IB.getrs_pullback_workspace_size(T, n, r, alg))
        IB.getrs_pullback!(t, Fv, keepP, X, B.dval, one(real(T)), F.dval, ws, alg)
    else
        # The first step of getrs_pullback!: B̄ = op(M)⁻ᴴ X̄.
        X̄ = B.dval
        if T <: Complex && t == 'T'
            X̄ .= conj.(X̄)
            IB.getrs!('N', Fv, keepP, X̄)
            X̄ .= conj.(X̄)
        else
            IB.getrs!(t == 'N' ? 'C' : 'N', Fv, keepP, X̄)
        end
    end
    return (nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

