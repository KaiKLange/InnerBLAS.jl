# GEMM derivatives share product-tape ownership and compute-type scalar reductions.

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.gemm!)}, ::Type,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(B), C.val), rest)
    a, b = tA.val, tB.val
    if C isa Dup
        m, n = size(C.dval)
        k = size(value(A), a == 'N' || a == 'n' ? 2 : 1)
        T = IB.compute_type(alg, value(A), value(B), C.val)
        db, Cold = output_tangent_term(:gemm!, T, β, C)
        dC = tangent_buffer(alg, T, C.dval, value(β))
        dC === C.dval || (alg = widened_derivative(alg, T))
        ws = tangent_workspace(alg, () -> IB.gemm_workspace_size(T, m, n, k, alg))
        # dC = β dC + α (op(dA) op(B) + op(A) op(dB)) + dα op(A) op(B) + dβ C.
        s = value(β)
        if A isa Dup
            IB.gemm!(a, b, value(α), A.dval, value(B), s, dC, ws..., alg)
            s = one(s)
        end
        if B isa Dup
            IB.gemm!(a, b, value(α), value(A), B.dval, s, dC, ws..., alg)
            s = one(s)
        end
        if α isa Dup
            IB.gemm!(a, b, α.dval, value(A), value(B), s, dC, ws..., alg)
            s = one(s)
        end
        # Nothing added yet: β dC, without reading the operands.
        !(A isa Dup) && !(B isa Dup) && !(α isa Dup) &&
            IB.gemm!(a, b, zero(value(α)), value(A), value(B), s, dC, ws..., alg)
        if Cold !== nothing
            scalar_tangent!(IB.gemm!, (value(A), value(B), C.val), rest,
                            db, Cold, dC)
        end
        store_tangent!(C.dval, dC)
    end
    finish_primal() do
        IB.gemm!(a, b, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    end
    return forward_return(config, C)
end

function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.gemm!)}, ::Type,
                                      tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar},
                                      α, A, B, β, C::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    ow = overwritten(config)
    tape = product_tape((ow[5], ow[6]), α, A, B, β, C)
    IB.gemm!(tA.val, tB.val, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    return augmented_array_return(config, C, tape)
end

function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.gemm!)}, dret, tape,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepB, Cold = tape
    Av = saved_value(A, keepA)
    Bv = saved_value(B, keepB)
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Dup || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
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
    # All operand and scalar cotangents need the incoming C̄. Scale it only
    # after those contributions have been accumulated.
    dβ = beta_cotangent(β, Cold, C̄, T, rest)
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    A isa Dup &&
        pull_into!(Ā -> IB.gemm_pullback_a!(a, b, value(α), Bv, C̄, one(real(T)), Ā, ws, alg),
                   T, A.dval)
    B isa Dup &&
        pull_into!(B̄ -> IB.gemm_pullback_b!(a, b, value(α), Av, C̄, one(real(T)), B̄, ws, alg),
                   T, B.dval)
    # The cotangent of the C before the call.
    scale_matrix!(T, reverse_beta(T, β), C̄)
    return (nothing, nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

