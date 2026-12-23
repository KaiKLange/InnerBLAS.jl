# TRMM derivatives need the input B; the primal overwrites it with the product.

# The cotangent of B of trmm!, X̄ = conj(α) op(A)ᴴ X̄, the second step of
# trmm_pullback!, for a constant A.
function trmm_cotangent_b!(::Type{T}, s, u, t, d, α, A, X̄, policy...) where {T}
    a = IB.convert_scalar(:trmm!, :α, T, α)
    IB.exact_zero(a) && return fill!(X̄, zero(eltype(X̄)))
    tconj = T <: Complex && (t == 'T' || t == 't')
    tconj && (X̄ .= conj.(X̄))
    IB.trmm!(s, u, tconj || !(t == 'N' || t == 'n') ? 'N' : 'C', d, one(real(T)), A, X̄, policy...)
    tconj && (X̄ .= conj.(X̄))
    IB.exact_one(a) || scale_matrix!(T, conj(a), X̄)
    return X̄
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.trmm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    if B isa Dup
        # dX = α M dB + α dM B + dα M B, with the B before the call.
        # The algorithm of the call, which may widen, and its compute type
        # for the tangent.
        alg = derivative_algorithm(IB.default_algorithm(IB.trmm!, value(A), B.val), rest)
        T = IB.compute_type(alg, value(A), B.val)
        a = IB.convert_scalar(:trmm!, :α, T, value(α))
        da = α isa Dup ? IB.convert_scalar(:trmm!, :α, T, α.dval) : zero(real(T))
        dX = tangent_buffer(alg, T, B.dval, a)
        dX === B.dval || (alg = widened_derivative(alg, T))
        ws = zeros(UInt8, IB.trmm_workspace_size(T, s, size(dX)..., alg))
        IB.trmm!(s, u, t, d, a, value(A), dX, ws, alg)
        # Neither zero term needs to read the original right-hand side.
        if A isa Dup && !IB.exact_zero(a)
            lower = u == 'L' || u == 'l'
            unit = d == 'U' || d == 'u'
            dX .+= IB.trmm!(s, u, t, 'N', a, triangle_copy(A.dval, lower, unit),
                            copyto!(similar(B.val, T), B.val))
        end
        if !IB.exact_zero(da)
            dX .+= IB.trmm!(s, u, t, d, da, value(A), copyto!(similar(B.val, T), B.val))
        end
        store_tangent!(B.dval, dX)
    end
    finish_primal(() -> IB.trmm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...))
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.trmm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    ow = overwritten(config)
    # The B before the call, read by the cotangents of A and α.
    Bold = B isa Dup && (A isa Dup || α isa Active) ? copy(B.val) : nothing
    keepA = ow[7] && B isa Dup ? copy(value(A)) : nothing
    IB.trmm!(side.val, uplo.val, tA.val, diag.val, value(α), value(A), B.val,
             map(value, rest)...)
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Dup ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, Bold))
end

function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.trmm!)}, dret, tape,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, Bold = tape
    dα = α isa Active ? zero(α.val) : nothing
    B isa Dup || return (nothing, nothing, nothing, nothing, dα, nothing, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    X̄ = B.dval
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    T, _ = pullback_algorithm(IB.trmm!, (Av, X̄), rest)
    primal_alg = derivative_algorithm(IB.Reference(), rest)
    m, n = size(X̄)
    if α isa Active
        P = IB.trmm!(s, u, t, d, one(real(T)), Av, copyto!(similar(Bold, T), Bold))
        dα = scalar_cotangent(α.val, inner(P, X̄))
    end
    if A isa Dup
        alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, Bold, X̄), rest)
        if alg isa IB.Widened
            alg = widened_derivative(alg, T)
        elseif alg isa Union{IB.Vectorized,IB.Fast}
            alg = IB.default_algorithm(IB.gemm!, Av, Bold, X̄)
        end
        ws = zeros(UInt8, IB.trmm_pullback_workspace_size(T, s, m, n, alg))
        pull_into!(T, A.dval) do Ā
            IB.trmm_pullback!(s, u, t, d, value(α), Av, Bold, X̄, one(real(T)), Ā, ws, alg)
        end
    elseif primal_alg isa IB.Widened
        p = widened_derivative(primal_alg, T)
        trmm_cotangent_b!(T, s, u, t, d, value(α), Av, X̄,
                          zeros(UInt8, IB.trmm_workspace_size(T, s, m, n, p)), p)
    else
        trmm_cotangent_b!(T, s, u, t, d, value(α), Av, X̄)
    end
    return (nothing, nothing, nothing, nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
end

