# Cholesky derivatives use triangular factors and a real Hermitian diagonal.

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.potrf!)}, ::Type,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    u = uplo.val
    lower = is_lower(u)
    _, info = primal_call(() -> IB.potrf!(u, A.val, map(value, rest)...))
    if A isa Duplicated
        # dL = L Φ(L⁻¹ dA L⁻ᴴ), Φ the strictly lower triangle and half the
        # diagonal; dU = Φ(U⁻ᴴ dA U⁻¹)ᵀ-wise for 'U': dU = Φᵤ(U⁻ᴴ dA U⁻¹) U.
        F = A.val
        T = eltype(F)
        W = hermitian_of(T, A.dval, lower)
        if lower
            IB.trsm!('L', 'L', 'N', 'N', one(real(T)), F, W)
            IB.trsm!('R', 'L', 'C', 'N', one(real(T)), F, W)
        else
            IB.trsm!('L', 'U', 'C', 'N', one(real(T)), F, W)
            IB.trsm!('R', 'U', 'N', 'N', one(real(T)), F, W)
        end
        n = size(W, 1)
        Φ = [i == j ? T(real(W[i, i]) / 2) : (lower ? i > j : i < j) ? W[i, j] : zero(T)
             for i in 1:n, j in 1:n]
        lower ? IB.trmm!('L', 'L', 'N', 'N', one(real(T)), F, Φ) :
        IB.trmm!('R', 'U', 'N', 'N', one(real(T)), F, Φ)
        store_triangle!(A.dval, Φ, lower)
    end
    return factor_return(config, A, (info,))
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.potrf!)}, ::Type,
                                      uplo::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    _, info = IB.potrf!(uplo.val, A.val, map(value, rest)...)
    keepF = overwritten(config)[3] && A isa Duplicated ? copy(A.val) : nothing
    return augmented_factor_return(config, A, (info,), keepF)
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.potrf!)}, dret, keepF,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    if A isa Duplicated
        F = keepF === nothing ? A.val : keepF
        T = eltype(F)
        n = size(F, 1)
        alg = IB.default_algorithm(IB.gemm!, T)
        ws = zeros(UInt8, IB.potrf_pullback_workspace_size(T, n, alg))
        IB.potrf_pullback!(uplo.val, F, A.dval, ws, alg)
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.potrs!)}, ::Type,
                             uplo::Const{<:AbstractChar}, F, B::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    u = uplo.val
    lower = is_lower(u)
    primal_call(() -> IB.potrs!(u, value(F), B.val, map(value, rest)...))
    if B isa Duplicated
        # dX = A⁻¹ (dB - dA X) with dA = dF Fᴴ + F dFᴴ ('L') or dFᴴ F + Fᴴ dF ('U').
        dX, X = B.dval, B.val
        if F isa Duplicated
            T = eltype(X)
            Ft = triangle_copy(value(F), lower, false)
            dF = triangle_copy(F.dval, lower, false)
            if lower
                dX .-= ibmul('N', dF, 'N', ibmul('C', Ft, 'N', X))
                dX .-= ibmul('N', Ft, 'N', ibmul('C', dF, 'N', X))
            else
                dX .-= ibmul('C', dF, 'N', ibmul('N', Ft, 'N', X))
                dX .-= ibmul('C', Ft, 'N', ibmul('N', dF, 'N', X))
            end
        end
        IB.potrs!(u, value(F), dX)
    end
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.potrs!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, F,
                                      B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepF = ow[3] && B isa Duplicated ? copy(value(F)) : nothing
    IB.potrs!(uplo.val, value(F), B.val, map(value, rest)...)
    keepX = ow[4] && F isa Duplicated && B isa Duplicated ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepF, keepX))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.potrs!)}, dret, tape,
                             uplo::Const{<:AbstractChar}, F, B::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    keepF, keepX = tape
    B isa Duplicated || return (nothing, nothing, nothing, map(_ -> nothing, rest)...)
    Fv = keepF === nothing ? value(F) : keepF
    X = keepX === nothing ? B.val : keepX
    if F isa Duplicated
        T = eltype(Fv)
        n, r = size(X)
        alg = IB.default_algorithm(IB.gemm!, T)
        ws = zeros(UInt8, IB.potrs_pullback_workspace_size(T, n, r, alg))
        IB.potrs_pullback!(uplo.val, Fv, X, B.dval, one(real(T)), F.dval, ws, alg)
    else
        IB.potrs!(uplo.val, Fv, B.dval)
    end
    return (nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.trtri!)}, ::Type,
                             uplo::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                             A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    u, d = uplo.val, diag.val
    lower, unit = is_lower(u), d == 'U' || d == 'u'
    _, info = primal_call(() -> IB.trtri!(u, d, A.val, map(value, rest)...))
    if A isa Duplicated
        # dX = -X dA X on the triangle, strict for a unit diagonal.
        X = A.val
        T = eltype(X)
        W = triangle_copy(A.dval, lower, unit)
        IB.trmm!('L', u, 'N', d, one(real(T)), X, W)
        IB.trmm!('R', u, 'N', d, -one(real(T)), X, W)
        store_triangle!(A.dval, W, lower, unit)
    end
    return factor_return(config, A, (info,))
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.trtri!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    _, info = IB.trtri!(uplo.val, diag.val, A.val, map(value, rest)...)
    keepX = overwritten(config)[4] && A isa Duplicated ? copy(A.val) : nothing
    return augmented_factor_return(config, A, (info,), keepX)
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.trtri!)}, dret, keepX,
                             uplo::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                             A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    if A isa Duplicated
        X = keepX === nothing ? A.val : keepX
        n = size(X, 1)
        ws = zeros(UInt8, IB.trtri_pullback_workspace_size(eltype(X), n))
        IB.trtri_pullback!(uplo.val, diag.val, X, A.dval, ws)
    end
    return (nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.potri!)}, ::Type,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    u = uplo.val
    lower = is_lower(u)
    F = A isa Duplicated ? triangle_copy(A.val, lower, false) : nothing
    _, info = primal_call(() -> IB.potri!(u, A.val, map(value, rest)...))
    if A isa Duplicated
        # dC = -C dA C with dA = dF Fᴴ + F dFᴴ ('L') or dFᴴ F + Fᴴ dF ('U').
        T = eltype(F)
        C = hermitian_of(T, A.val, lower)
        dF = triangle_copy(A.dval, lower, false)
        dA = lower ? ibmul('N', dF, 'C', F) .+ ibmul('N', F, 'C', dF) :
             ibmul('C', dF, 'N', F) .+ ibmul('C', F, 'N', dF)
        dC = -ibmul('N', ibmul('N', C, 'N', dA), 'N', C)
        n = size(dC, 1)
        for i in 1:n
            dC[i, i] = real(dC[i, i])
        end
        store_triangle!(A.dval, dC, lower)
    end
    return factor_return(config, A, (info,))
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.potri!)}, ::Type,
                                      uplo::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    # The factor before the call, which potri! overwrites with the inverse.
    keepF = A isa Duplicated ? copy(A.val) : nothing
    _, info = IB.potri!(uplo.val, A.val, map(value, rest)...)
    return augmented_factor_return(config, A, (info,), keepF)
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.potri!)}, dret, keepF,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    if A isa Duplicated
        n = size(keepF, 1)
        ws = zeros(UInt8, IB.potri_pullback_workspace_size(eltype(keepF), n))
        IB.potri_pullback!(uplo.val, keepF, A.dval, ws)
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

