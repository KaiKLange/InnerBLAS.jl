# QR derivatives follow the reflector representation, including its branch choices.

# The tangent of the factors of geqrf! for the tangent dA of A, in place in
# dA, and that of tau as a new vector: the column steps of geqrf! repeated
# on the state S, a copy of A before the call, with the reflectors of the
# factors F and tau, and their tangents.
function qr_tangent!(dA::AbstractMatrix, S::AbstractMatrix, F::AbstractMatrix,
                     tau::AbstractVector)
    T = eltype(F)
    m, n = size(F)
    k = min(m, n)
    o = one(real(T))
    dτ = zeros(T, k)
    for j in 1:k
        t = tau[j]
        # A zero tau leaves the column, and its tangent, unchanged.
        iszero(t) && continue
        α, dα = S[j, j], dA[j, j]
        β = real(F[j, j])
        dx = view(dA, (j + 1):m, j)
        u = [one(T); F[(j + 1):m, j]]
        # β is the signed column norm. Scale each product before summing its
        # contribution. Differentiating τ = 1 - α/β then needs only α/β.
        dβ = norm_tangent(view(S, j:m, j), view(dA, j:m, j), β)
        # Scale very large direction components before subtracting them. Apply
        # the same factor to the divisor when it has room to scale down.
        limit = floatmax(real(T)) / 4
        # Both the tail subtraction and the primal divisor α - β can overflow.
        large = max(abs(real(dα)), abs(imag(dα)), abs(dβ), abs(β)) > limit ||
                any(x -> max(abs(real(x)), abs(imag(x))) > limit, dx)
        scale = large && abs(β) >= 4 * floatmin(real(T)) ? o / 4 : o
        da, db = scale * dα, scale * dβ
        dt = ((α / β) * db - da) / (scale * β)
        du = [zero(T); (scale .* dx .- u[2:end] .* (da - db)) ./ (scale * α - scale * β)]
        dA[j, j] = dβ
        dx .= du[2:end]
        dτ[j] = dt
        j < n || continue
        # The columns to the right: Anew = Aold - conj(τ) u uᴴ Aold.
        Sv, dSv = view(S, j:m, (j + 1):n), view(dA, j:m, (j + 1):n)
        z = IB.gemv!('C', o, Sv, u, zero(o), zeros(T, n - j))
        p = IB.gemv!('C', o, dSv, u, zero(o), zeros(T, n - j))
        IB.gemv!('C', o, Sv, du, o, p)
        IB.gerc!(-conj(t), u, p, dSv)
        IB.gerc!(-conj(dt), u, z, dSv)
        IB.gerc!(-conj(t), du, z, dSv)
        IB.gerc!(-conj(t), u, z, Sv)
    end
    return dτ
end

# Reverse QR uses the primal schedule, including the workspace choice for Fast.
function qr_pullback_algorithm(::Type{T}, rest::Tuple, m::Integer, n::Integer) where {T}
    alg = derivative_algorithm(IB.plain_algorithm(IB.geqrf!), rest)
    ws = !isempty(rest) && first(rest).val isa IB.Workspace ? first(rest).val : nothing
    if alg isa IB.Fast
        return IB.fast_qr_pullback(T, alg, ws !== nothing, m, n)
    end
    return alg isa Union{IB.Reference,IB.Unblocked,IB.Blocked} ? alg : IB.default_geqrf(T)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.geqrf!)}, ::Type,
                             A::Annotation{<:AbstractMatrix}, tau::Annotation{<:AbstractVector},
                             rest::Annotation...)
    S = A isa Dup ? saved_input(() -> copy(A.val), true) : nothing
    primal_call(() -> IB.geqrf!(A.val, tau.val, map(value, rest)...))
    if A isa Dup
        dτ = qr_tangent!(A.dval, S, A.val, tau.val)
        tau isa Dup && copyto!(tau.dval, dτ)
    elseif tau isa Dup
        fill!(tau.dval, zero(eltype(tau.dval)))
    end
    return pair_return(config, A, tau)
end

function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.geqrf!)}, ::Type,
                                      A::Annotation{<:AbstractMatrix},
                                      tau::Annotation{<:AbstractVector}, rest::Annotation...)
    IB.geqrf!(A.val, tau.val, map(value, rest)...)
    ow = overwritten(config)
    keepF = ow[2] && A isa Dup ? copy(A.val) : nothing
    keepT = ow[3] && A isa Dup ? copy(tau.val) : nothing
    return augmented_pair_return(config, A, tau, (keepF, keepT))
end

function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.geqrf!)}, dret, tape,
                             A::Annotation{<:AbstractMatrix}, tau::Annotation{<:AbstractVector},
                             rest::Annotation...)
    keepF, keepT = tape
    if A isa Dup
        F = keepF === nothing ? A.val : keepF
        t = keepT === nothing ? tau.val : keepT
        T = eltype(F)
        τ̄ = tau isa Dup ? tau.dval : zeros(T, length(t))
        alg = qr_pullback_algorithm(T, rest, size(F, 1), size(F, 2))
        ws = zeros(UInt8, IB.geqrf_pullback_workspace_size(T, size(F, 1), size(F, 2), alg))
        IB.geqrf_pullback!(F, t, A.dval, τ̄, ws, alg)
    end
    # geqrf! writes tau without reading it.
    tau isa Dup && fill!(tau.dval, zero(eltype(tau.dval)))
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

