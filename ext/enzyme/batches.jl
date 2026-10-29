# ---- the batches ----

# gemv_batch!: Y = α op(A) X + β Y column by column, whose cotangents are
# those of gemm!.
function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.gemv_batch!)}, ::Type,
                             trans::Const{<:AbstractChar}, α, A, X, β,
                             Y::Annotation{<:AbstractMatrix}, rest::Annotation...)
    t = trans.val
    _, tangent_alg = pullback_algorithm(IB.gemv_batch!, (value(A), value(X), Y.val), rest)
    policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
    if Y isa Duplicated
        dY = Y.dval
        Yold = β isa Duplicated ? copy(Y.val) : nothing
        s = value(β)
        if A isa Duplicated
            IB.gemv_batch!(t, value(α), A.dval, value(X), s, dY, policy...)
            s = one(s)
        end
        if X isa Duplicated
            IB.gemv_batch!(t, value(α), value(A), X.dval, s, dY, policy...)
            s = one(s)
        end
        if α isa Duplicated
            IB.gemv_batch!(t, α.dval, value(A), value(X), s, dY, policy...)
            s = one(s)
        end
        s === value(β) && IB.gemv_batch!(t, zero(value(α)), value(A), value(X), s, dY, policy...)
        if β isa Duplicated
            scalar_tangent!(IB.gemv_batch!, (value(A), value(X), Y.val), rest,
                            β.dval, Yold, dY)
        end
    end
    primal_call() do
        IB.gemv_batch!(t, value(α), value(A), value(X), value(β), Y.val, map(value, rest)...)
    end
    return forward_return(config, Y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.gemv_batch!)},
                                      ::Type, trans::Const{<:AbstractChar}, α, A, X, β,
                                      Y::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[4] && (active_array(X) || α isa Active) ? copy(value(A)) : nothing
    keepX = ow[5] && (active_array(A) || α isa Active) ? copy(value(X)) : nothing
    Yold = β isa Active && Y isa Duplicated ? copy(Y.val) : nothing
    IB.gemv_batch!(trans.val, value(α), value(A), value(X), value(β), Y.val,
                   map(value, rest)...)
    primal = needs_primal(config) ? Y.val : nothing
    shadow = needs_shadow(config) && Y isa Duplicated ? Y.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepX, Yold))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.gemv_batch!)}, dret, tape,
                             trans::Const{<:AbstractChar}, α, A, X, β,
                             Y::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepX, Yold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    Y isa Duplicated || return (nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    Xv = keepX === nothing ? value(X) : keepX
    t = uppercase(trans.val)
    Ȳ = Y.dval
    T, alg = pullback_algorithm(IB.gemv_batch!, (Av, Xv, Y.val), rest)
    m, b = size(Ȳ)
    n = size(Xv, 1)
    if α isa Active
        P = IB.gemv_batch!(t, one(real(T)), Av, Xv, zero(real(T)), zeros(T, m, b))
        dα = scalar_cotangent(α.val, inner(P, Ȳ))
    end
    if β isa Active
        beta_inner = IB.dotc(vec(Yold), vec(Ȳ), compute_policy(T, rest, Yold, Ȳ)...)
        dβ = scalar_cotangent(β.val, beta_inner)
    end
    if A isa Duplicated || X isa Duplicated
        ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, b, n, alg))
        A isa Duplicated && pull_into!(T, A.dval) do Ā
            IB.gemm_pullback_a!(t, 'N', value(α), Xv, Ȳ, one(real(T)), Ā, ws, alg)
        end
        X isa Duplicated && pull_into!(T, X.dval) do X̄
            IB.gemm_pullback_b!(t, 'N', value(α), Av, Ȳ, one(real(T)), X̄, ws, alg)
        end
    end
    scale_matrix!(T, conj(convert(T, value(β))), Ȳ)
    return (nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

# ger_batch! and gerc_batch!: the rules of ger! and gerc! for each slice.
for (f, conj_y) in ((:ger_batch!, false), (:gerc_batch!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type, α, X,
                                     Y, A::Annotation{<:AbstractArray{<:Any,3}},
                                     rest::Annotation...)
            if A isa Duplicated
                X isa Duplicated && IB.$f(value(α), X.dval, value(Y), A.dval, precision_policy(rest)...)
                Y isa Duplicated && IB.$f(value(α), value(X), Y.dval, A.dval, precision_policy(rest)...)
                α isa Duplicated && IB.$f(α.dval, value(X), value(Y), A.dval, precision_policy(rest)...)
            end
            primal_call() do
                IB.$f(value(α), value(X), value(Y), A.val, map(value, rest)...)
            end
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, α, X, Y,
                                              A::Annotation{<:AbstractArray{<:Any,3}},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepX = ow[3] && (active_array(Y) || α isa Active) ? copy(value(X)) : nothing
            keepY = ow[4] && (active_array(X) || α isa Active) ? copy(value(Y)) : nothing
            IB.$f(value(α), value(X), value(Y), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Duplicated ? A.dval : nothing
            return AugmentedReturn(primal, shadow, (keepX, keepY))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape, α,
                                     X, Y, A::Annotation{<:AbstractArray{<:Any,3}},
                                     rest::Annotation...)
            keepX, keepY = tape
            dα = α isa Active ? zero(α.val) : nothing
            A isa Duplicated || return (dα, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            Xv = keepX === nothing ? value(X) : keepX
            Yv = keepY === nothing ? value(Y) : keepY
            g = zero(IB.compute_type(precision_algorithm(rest), Xv, Yv, A.dval))
            arrays = (value(X), value(Y), A.val)
            αp = primal_scalar(IB.$f, value(α), arrays, arrays, rest)
            for i in axes(A.dval, 3)
                x̄ = X isa Duplicated ? view(X.dval, :, i) : nothing
                ȳ = Y isa Duplicated ? view(Y.dval, :, i) : nothing
                g += rank_one_cotangents!($conj_y, αp, view(Xv, :, i), view(Yv, :, i),
                                          view(A.dval, :, :, i), x̄, ȳ, precision_algorithm(rest))
            end
            α isa Active && (dα = scalar_cotangent(α.val, g))
            return (dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# trsv_batch!: the rules of trsv! for each slice.
function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.trsv_batch!)}, ::Type,
                             uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                             diag::Const{<:AbstractChar}, A,
                             X::Annotation{<:AbstractMatrix}, rest::Annotation...)
    u, t, d = uplo.val, trans.val, diag.val
    primal_call(() -> IB.trsv_batch!(u, t, d, value(A), X.val, map(value, rest)...))
    if X isa Duplicated
        T, tangent_alg = pullback_algorithm(IB.trsv_batch!, (value(A), X.val), rest)
        policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
        lower, unit = is_lower(u), d == 'U' || d == 'u'
        for i in axes(X.val, 2)
            dx = view(X.dval, :, i)
            # dx = op(A)⁻¹ (dx - op(dA) x).
            A isa Duplicated &&
                (dx .-= IB.trmv!(u, t, 'N', triangle_copy(view(A.dval, :, :, i), lower, unit),
                                 convert(Vector{T}, X.val[:, i]), policy...))
            IB.trsv!(u, t, d, view(value(A), :, :, i), dx, policy...)
        end
    end
    return forward_return(config, X)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.trsv_batch!)},
                                      ::Type, uplo::Const{<:AbstractChar},
                                      trans::Const{<:AbstractChar},
                                      diag::Const{<:AbstractChar}, A,
                                      X::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[5] && X isa Duplicated ? copy(value(A)) : nothing
    IB.trsv_batch!(uplo.val, trans.val, diag.val, value(A), X.val, map(value, rest)...)
    Xsol = ow[6] && A isa Duplicated && X isa Duplicated ? copy(X.val) : nothing
    primal = needs_primal(config) ? X.val : nothing
    shadow = needs_shadow(config) && X isa Duplicated ? X.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, Xsol))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.trsv_batch!)}, dret, tape,
                             uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                             diag::Const{<:AbstractChar}, A,
                             X::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, Xsol = tape
    X isa Duplicated || return (nothing, nothing, nothing, nothing, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    Xv = Xsol === nothing ? X.val : Xsol
    T, alg = pullback_algorithm(IB.trsv_batch!, (Av, X.dval), rest)
    n = size(X.dval, 1)
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, 'L', n, 1, alg))
    for i in axes(X.dval, 2)
        x̄ = view(X.dval, :, i:i)
        if A isa Duplicated
            pull_into!(T, view(A.dval, :, :, i)) do G
                IB.trsm_pullback!('L', uplo.val, trans.val, diag.val, one(real(T)),
                                  view(Av, :, :, i), view(Xv, :, i:i), x̄, one(real(T)), G,
                                  ws, alg)
            end
        else
            # A constant A takes the cotangent of x alone.
            IB.trsm_cotangent_b!('L', uplo.val, trans.val, diag.val, one(real(T)),
                                 view(Av, :, :, i), x̄, ws, alg)
        end
    end
    return (nothing, nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

# nrm2_batch!: the rule of nrm2 for each column; r is written without being
# read, so its cotangent before the call is zero.
function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.nrm2_batch!)}, ::Type,
                             r::Annotation{<:AbstractVector}, X, rest::Annotation...)
    primal_call(() -> IB.nrm2_batch!(r.val, value(X), map(value, rest)...))
    if r isa Duplicated
        for j in eachindex(r.val)
            rj = precision_algorithm(rest) isa IB.Widened ?
                 IB.nrm2(view(value(X), :, j), precision_algorithm(rest)) : r.val[j]
            r.dval[j] = X isa Duplicated && !iszero(rj) ?
                        norm_tangent(view(value(X), :, j), view(X.dval, :, j), rj) : zero(rj)
        end
    end
    return forward_return(config, r)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.nrm2_batch!)},
                                      ::Type, r::Annotation{<:AbstractVector}, X,
                                      rest::Annotation...)
    IB.nrm2_batch!(r.val, value(X), map(value, rest)...)
    active = r isa Duplicated && X isa Duplicated
    keepX = overwritten(config)[3] && active ? copy(value(X)) : nothing
    keepr = active ? (precision_algorithm(rest) isa IB.Widened ?
            [IB.nrm2(view(value(X), :, j), precision_algorithm(rest)) for j in eachindex(r.val)] :
            copy(r.val)) : nothing
    primal = needs_primal(config) ? r.val : nothing
    shadow = needs_shadow(config) && r isa Duplicated ? r.dval : nothing
    return AugmentedReturn(primal, shadow, (keepX, keepr))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.nrm2_batch!)}, dret, tape,
                             r::Annotation{<:AbstractVector}, X, rest::Annotation...)
    keepX, keepr = tape
    if r isa Duplicated
        if X isa Duplicated
            Xv = keepX === nothing ? value(X) : keepX
            # X̄[:, j] += r̄[j] X[:, j] / r[j], nothing where the norm is zero.
            for j in eachindex(keepr)
                iszero(keepr[j]) && continue
                norm_cotangent!(view(X.dval, :, j), view(Xv, :, j), keepr[j], r.dval[j])
            end
        end
        fill!(r.dval, zero(eltype(r.dval)))
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

# A scalar result that is not active passes no cotangent back.
for f in (:dot, :dotc, :dotu, :nrm2)
    @eval EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret::Type, tape,
                              args::Annotation...) = map(_ -> nothing, args)
end

