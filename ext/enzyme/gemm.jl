# ---- gemm! ----

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.gemm!)}, ::Type,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(B), C.val), rest)
    a, b = tA.val, tB.val
    if C isa Duplicated
        dC = C.dval
        Cold = β isa Duplicated ? copy(C.val) : nothing
        m, n = size(dC)
        k = size(value(A), a == 'N' || a == 'n' ? 2 : 1)
        T = IB.compute_type(alg, value(A), value(B), C.val)
        ws = tangent_workspace(alg, () -> IB.gemm_workspace_size(T, m, n, k, alg))
        # dC = β dC + α (op(dA) op(B) + op(A) op(dB)) + dα op(A) op(B) + dβ C.
        s = value(β)
        if A isa Duplicated
            IB.gemm!(a, b, value(α), A.dval, value(B), s, dC, ws..., alg)
            s = one(s)
        end
        if B isa Duplicated
            IB.gemm!(a, b, value(α), value(A), B.dval, s, dC, ws..., alg)
            s = one(s)
        end
        if α isa Duplicated
            IB.gemm!(a, b, α.dval, value(A), value(B), s, dC, ws..., alg)
            s = one(s)
        end
        # Nothing added yet: β dC, without reading the operands.
        s === value(β) && IB.gemm!(a, b, zero(value(α)), value(A), value(B), s, dC, ws..., alg)
        if β isa Duplicated
            scalar_tangent!(IB.gemm!, (value(A), value(B), C.val), rest,
                            β.dval, Cold, dC)
        end
    end
    primal_call() do
        IB.gemm!(a, b, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    end
    return forward_return(config, C)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.gemm!)}, ::Type,
                                      tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar},
                                      α, A, B, β, C::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    ow = overwritten(config)
    active_α, active_β = α isa Active, β isa Active
    # A is read by the cotangents of B and α, B by those of A and α, and the
    # C before the call by that of β.
    keepA = ow[5] && (active_array(B) || active_α) ? copy(value(A)) : nothing
    keepB = ow[6] && (active_array(A) || active_α) ? copy(value(B)) : nothing
    Cold = active_β && C isa Duplicated ? copy(C.val) : nothing
    IB.gemm!(tA.val, tB.val, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    primal = needs_primal(config) ? C.val : nothing
    shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.gemm!)}, dret, tape,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepB, Cold = tape
    Av = keepA === nothing ? value(A) : keepA
    Bv = keepB === nothing ? value(B) : keepB
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Duplicated || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    a, b = tA.val, tB.val
    C̄ = C.dval
    alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, Bv, C.val), rest)
    T = IB.compute_type(alg, Av, Bv, C.val)
    # The pullbacks of a widened tiled algorithm take operands of one storage
    # type, while the primal also takes a storage type mixed with the compute
    # type: a widened primal resolves its derivative algorithm in T by the
    # operands, as `widened_derivative` states.
    if alg isa IB.Widened
        alg = widened_derivative(alg, T)
    elseif alg isa IB.Fast
        alg = IB.default_algorithm(IB.gemm!, Av, Bv, C.val)
    end
    m, n = size(C̄)
    k = size(Av, a == 'N' || a == 'n' ? 2 : 1)
    if α isa Active
        # The product in the compute type, with the workspace that a packed
        # algorithm requires.
        wsP = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        P = IB.gemm!(a, b, one(real(T)), Av, Bv, zero(real(T)), zeros(T, m, n), wsP, alg)
        dα = scalar_cotangent(α.val, inner(P, C̄))
    end
    if β isa Active
        beta_inner = IB.dotc(vec(Cold), vec(C̄), compute_policy(T, rest, Cold, C̄)...)
        dβ = scalar_cotangent(β.val, beta_inner)
    end
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    A isa Duplicated &&
        pull_into!(Ā -> IB.gemm_pullback_a!(a, b, value(α), Bv, C̄, one(real(T)), Ā, ws, alg),
                   T, A.dval)
    B isa Duplicated &&
        pull_into!(B̄ -> IB.gemm_pullback_b!(a, b, value(α), Av, C̄, one(real(T)), B̄, ws, alg),
                   T, B.dval)
    # The cotangent of the C before the call.
    scale_matrix!(T, conj(convert(T, value(β))), C̄)
    return (nothing, nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

