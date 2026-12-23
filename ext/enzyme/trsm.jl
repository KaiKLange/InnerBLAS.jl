# TRSM derivatives use the solved output and preserve the primal compute type.

# Match execution before resolving derivative precision or product schedules.
function trsm_derivative_algorithm(alg::IB.Algorithm, side::AbstractChar)
    return IB.side_flag(side) ? IB.trsm_side_algorithm(alg, Val(true)) :
                               IB.trsm_side_algorithm(alg, Val(false))
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.trsm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    if B isa Dup
        alg = trsm_derivative_algorithm(
            derivative_algorithm(IB.default_algorithm(IB.trsm!, value(A), B.val), rest), s)
        T = IB.compute_type(alg, value(A), B.val)
        # The scale and its tangent as the primal converts the scale: a real
        # factor stays real. Complex multiplication would form 0 * Inf in
        # the other component of a nonfinite B or dB.
        a = IB.convert_scalar(:trsm!, :α, T, value(α))
        dα = α isa Dup ? IB.convert_scalar(:trsm!, :α, T, α.dval) : zero(real(T))
        # A later direction can need the original B even when the first
        # scale tangent is zero. Check the converted tangents before reading B.
        rec = PRIMAL[]
        if !IB.exact_zero(dα)
            Bold = saved_input(() -> copy(B.val))
        else
            if rec !== nothing && rec.first &&
               any(x -> !IB.exact_zero(IB.convert_scalar(:trsm!, :α, T, x)), rec.scale_tangents)
                saved_input(() -> copy(B.val))
            end
            Bold = nothing
        end
    end
    primal_call(() -> IB.trsm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...))
    if B isa Dup
        # dX = M⁻¹ (α dB + dα B - dM X) (left) or (α dB + dα B - X dM) M⁻¹
        # (right), with X the solution now in B.
        X, dX = B.val, B.dval
        # A zero α gives the solution zero without reading A or B. With a
        # zero or constant dα the tangent is then zero also for a singular
        # or nonfinite A and for nonfinite dA, B and dB, without a solve.
        if IB.exact_zero(a) && Bold === nothing
            fill!(dX, zero(eltype(dX)))
            return forward_return(config, B)
        end
        # The tiled widened algorithms take arrays of one storage type, and
        # the right-hand side below has the compute type: a widened primal
        # other than the widened reference solves with `Widened{F}(Fast())`,
        # as the reverse rule does.
        alg isa IB.Widened && (alg = widened_derivative(alg, T))
        # The right-hand side and the solve in the compute type, stored into
        # the shadow once: a narrower shadow would round, overflow or
        # underflow the terms before the solve.
        R = convert(Matrix{T}, dX)
        R === dX && (R = copy(R))
        # The primal does not multiply by an α of one.
        IB.exact_one(a) || scale_matrix!(T, a, R)
        Bold === nothing || (R .+= dα .* Bold)
        # A zero α gives the solution zero without reading A, so the term of
        # dA is zero also for a nonfinite dA.
        if A isa Dup && !IB.exact_zero(a)
            lower = uplo.val == 'L' || uplo.val == 'l'
            unit = d == 'U' || d == 'u'
            W = IB.trmm!(s, u, t, 'N', one(real(T)), triangle_copy(A.dval, lower, unit),
                         copyto!(similar(X, T), X))
            R .-= W
        end
        # Copy A into the primal compute type before solving. Matching the
        # right-hand side's storage type lets Widened(Fast()) use the tiled
        # solve, while the conversion preserves A's values exactly.
        Av = value(A)
        if alg isa IB.Widened{<:AbstractFloat,<:IB.Fast} && eltype(Av) !== T &&
           IB.vectorized_supported(T, R)
            Av = convert(Matrix{T}, Av)
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, s, size(R)..., alg))
        IB.trsm!(s, u, t, d, one(real(T)), Av, R, ws, alg)
        copyto!(dX, R)
    end
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.trsm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    Bold = α isa Active && B isa Dup ? copy(B.val) : nothing
    keepA = ow[7] && B isa Dup ? copy(value(A)) : nothing
    IB.trsm!(side.val, uplo.val, tA.val, diag.val, value(α), value(A), B.val, map(value, rest)...)
    # The solution, read by the cotangent of A.
    keepX = ow[8] && active_array(A) && B isa Dup ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Dup ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepX, Bold))
end

function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.trsm!)}, dret, tape,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepX, Bold = tape
    dα = α isa Active ? zero(α.val) : nothing
    B isa Dup || return (nothing, nothing, nothing, nothing, dα, nothing, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    X = keepX === nothing ? B.val : keepX
    X̄ = B.dval
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    primal_alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, X, X̄), rest)
    alg = trsm_derivative_algorithm(primal_alg, s)
    T = IB.compute_type(alg, Av, X, X̄)
    # The pullback composes trsm! and gemmt! with one algorithm: a widened
    # primal other than the widened reference resolves its widened tiled
    # algorithm by the operands (`Widened{F}(Fast())`).
    if alg isa IB.Widened
        alg = widened_derivative(alg, T)
    elseif primal_alg isa Union{IB.Sided,IB.Fast}
        alg = IB.default_algorithm(IB.gemm!, Av, X, X̄)
    end
    m, n = size(X̄)
    if α isa Active
        # The solution with α = 1, from the B before the call.
        Z = IB.trsm!(s, u, t, d, one(real(T)), Av, copyto!(similar(Bold, T), Bold))
        dα = scalar_cotangent(α.val, inner(Z, X̄))
    end
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, s, m, n, alg))
    if A isa Dup
        pull_into!(G -> IB.trsm_pullback!(s, u, t, d, value(α), Av, X, X̄, one(real(T)), G, ws,
                                          alg), T, A.dval)
    else
        # A constant A takes the cotangent of B alone, with the bits that the
        # pullback gives it.
        IB.trsm_cotangent_b!(s, u, t, d, value(α), Av, X̄, ws, alg)
    end
    return (nothing, nothing, nothing, nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
end
