# Enzyme rules for the vector, matrix-vector and matrix kernels, the batches,
# the triple products, the Cholesky, LU and QR factorizations, their solves
# and the triangular inverses (guide, "Derivatives"): the
# forward rules compute the tangents with the kernels, and the reverse rules
# the cotangents with the pullback kernels or, for the triple products, the
# product rule, so Enzyme never differentiates the vectorized code. The
# rules take the flag forms, and the wrapper forms of gemm!, gemv!, trsv!,
# trmv!, trsm! and trmm!, with the scalars Const, Active (reverse) or
# Duplicated (forward) and the arrays Const or Duplicated, for a width of
# one; a width above one calls the kernel once and runs them per direction
# for the tangents or the cotangents (see the end of the file). They allocate their workspaces and the
# copies of the inputs that the call overwrites or that a later write may
# overwrite before the reverse pass; that memory belongs to the rules, above
# the kernels.

module InnerBLASEnzymeCoreExt

using InnerBLAS
using EnzymeCore
using EnzymeCore: Annotation, Const, Active, Duplicated
using EnzymeCore: BatchDuplicated, BatchDuplicatedNoNeed, DuplicatedNoNeed
using EnzymeCore.EnzymeRules: EnzymeRules, FwdConfig, RevConfig, FwdConfigWidth,
                              RevConfigWidth, AugmentedReturn, needs_primal, needs_shadow,
                              overwritten, width

const IB = InnerBLAS

# The algorithm of a call: the last argument when it is one, and the
# default otherwise; the derivative kernels run with it.
derivative_algorithm(default, rest::Tuple{}) = default
derivative_algorithm(default, rest::Tuple) =
    last(rest).val isa IB.Algorithm ? last(rest).val : default

# Derivative compositions need the primal compute precision, but may use a
# reference schedule with mixed storage and compute-type temporaries.
precision_algorithm(rest::Tuple) = precision_algorithm_value(derivative_algorithm(IB.Reference(), rest))
precision_algorithm_value(alg::IB.Widened{F}) where {F} = IB.Widened{F}(IB.Reference())
precision_algorithm_value(alg::IB.Split) = precision_algorithm_value(alg.inner)
precision_algorithm_value(::IB.Algorithm) = IB.Reference()
precision_policy(rest::Tuple) = precision_algorithm(rest) isa IB.Widened ?
                               (precision_algorithm(rest),) : ()
# The policy of a derivative kernel on `arrays` that computes in the primal
# compute type T: that of `precision_policy`, or the reference widened to T
# when the arrays alone give a narrower type, as the shadow of a narrow
# output does for a wider operand.
function compute_policy(::Type{T}, rest::Tuple, arrays::AbstractArray...) where {T}
    p = precision_policy(rest)
    IB.compute_type(isempty(p) ? IB.Reference() : only(p), arrays...) === T && return p
    return (IB.Widened{real(T)}(IB.Reference()),)
end
# The compute type of the primal call of `f` on `arrays`.
primal_type(f, arrays::Tuple, rest::Tuple) =
    IB.compute_type(derivative_algorithm(IB.default_algorithm(f, arrays...), rest), arrays...)
# The algorithm of the derivative products of a widened primal in the compute
# type T: the widened reference for a widened reference primal, and otherwise
# `Widened{real(T)}(Fast())`, which takes the tiled or vectorized kernels of
# the compute type for operands of one storage type.
widened_derivative(::IB.Widened{<:AbstractFloat,IB.Reference}, ::Type{T}) where {T} =
    IB.Widened{real(T)}(IB.Reference())
widened_derivative(::IB.Widened, ::Type{T}) where {T} = IB.Widened{real(T)}(IB.Fast())

@noinline throw_no_rule(f) =
    throw(ArgumentError("InnerBLAS: $f has no Enzyme rule for this form of the call; " *
                        "the calls on packed operands have none"))

value(x::Annotation) = x.val
value(x) = x
active_array(x) = x isa Duplicated

# The forward return value for the output array `out`.
function forward_return(config, out::Annotation)
    if out isa Duplicated
        needs_primal(config) && needs_shadow(config) && return Duplicated(out.val, out.dval)
        needs_shadow(config) && return out.dval
    end
    needs_primal(config) && return out.val
    return nothing
end

# X = s X with each element in the compute type T, rounded once.
function scale_matrix!(::Type{T}, s::Number, X::AbstractMatrix) where {T}
    if IB.exact_zero(s)
        X .= zero(eltype(X))
    else
        for j in axes(X, 2), i in axes(X, 1)
            X[i, j] = IB.scale(s, convert(T, X[i, j]))
        end
    end
    return X
end
# Run the pullback kernel `f!`, which accumulates the cotangent of the shadow
# S in the compute type T: into S itself, or, for a real S of a complex
# computation, into a complex zero array whose real part S then takes, the
# projection of the cotangent onto the real input space.
function pull_into!(f!, ::Type{T}, S::AbstractArray) where {T}
    if eltype(S) <: Real && T <: Complex
        G = zeros(T, size(S))
        f!(G)
        S .+= real.(G)
    else
        f!(S)
    end
    return S
end
# x projected onto the space of an element of type S: its real part for a
# real S.
project(::Type{S}, x::Number) where {S<:Real} = convert(S, real(x))
project(::Type{S}, x::Number) where {S} = convert(S, x)

# The cotangent of a scalar of the type of `x`: the real part for a real one.
scalar_cotangent(x::Real, g::Number) = oftype(x, real(g))
scalar_cotangent(x::Complex, g::Number) = oftype(x, g)
inner(P::AbstractArray, Q::AbstractArray) = IB.dotc(vec(collect(P)), vec(collect(Q)))

# ---- gemm! ----

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.gemm!)}, ::Type,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(B), C.val), rest)
    a, b = tA.val, tB.val
    if C isa Duplicated
        dC = C.dval
        Cold = β isa Duplicated ? copy(C.val) : nothing
        # dC = β dC + α (op(dA) op(B) + op(A) op(dB)) + dα op(A) op(B) + dβ C.
        s = value(β)
        if A isa Duplicated
            IB.gemm!(a, b, value(α), A.dval, value(B), s, dC, alg)
            s = one(s)
        end
        if B isa Duplicated
            IB.gemm!(a, b, value(α), value(A), B.dval, s, dC, alg)
            s = one(s)
        end
        if α isa Duplicated
            IB.gemm!(a, b, α.dval, value(A), value(B), s, dC, alg)
            s = one(s)
        end
        # Nothing added yet: β dC, without reading the operands.
        s === value(β) && IB.gemm!(a, b, zero(value(α)), value(A), value(B), s, dC, alg)
        if β isa Duplicated
            if alg isa IB.Widened
                _, update_alg = pullback_algorithm(IB.gemm!, (value(A), value(B), C.val), rest)
                for j in axes(dC, 2)
                    IB.axpy!(β.dval, view(Cold, :, j), view(dC, :, j), update_alg)
                end
            else
                dC .+= β.dval .* Cold
            end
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

# ---- trsm! ----

# The strict or full triangle `uplo` of M, zeros elsewhere.
function triangle_copy(M::AbstractMatrix, lower::Bool, unit::Bool)
    k = size(M, 1)
    return [((lower ? i >= j : i <= j) && !(unit && i == j)) ? M[i, j] : zero(eltype(M))
            for i in 1:k, j in 1:k]
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.trsm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    Bold = B isa Duplicated && α isa Duplicated ? copy(B.val) : nothing
    primal_call(() -> IB.trsm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...))
    if B isa Duplicated
        # dX = M⁻¹ (α dB + dα B - dM X) (left) or (α dB + dα B - X dM) M⁻¹
        # (right), with X the solution now in B.
        X, dX = B.val, B.dval
        # The algorithm of the call, which may widen, and its compute type
        # for the tangent.
        alg = derivative_algorithm(IB.default_algorithm(IB.trsm!, value(A), X), rest)
        T = IB.compute_type(alg, value(A), X)
        # The right-hand side and the solve in the compute type, stored into
        # the shadow once: a narrower shadow would round, overflow or
        # underflow the terms before the solve.
        R = convert(Matrix{T}, dX)
        R === dX && (R = copy(R))
        scale_matrix!(T, convert(T, value(α)), R)
        α isa Duplicated && (R .+= convert(T, α.dval) .* Bold)
        if A isa Duplicated
            lower = uplo.val == 'L' || uplo.val == 'l'
            unit = d == 'U' || d == 'u'
            W = IB.trmm!(s, u, t, 'N', one(real(T)), triangle_copy(A.dval, lower, unit),
                         copyto!(similar(X, T), X))
            R .-= W
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, s, size(R)..., alg))
        IB.trsm!(s, u, t, d, one(real(T)), value(A), R, ws, alg)
        copyto!(dX, R)
    end
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.trsm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    Bold = α isa Active && B isa Duplicated ? copy(B.val) : nothing
    keepA = ow[7] && B isa Duplicated ? copy(value(A)) : nothing
    IB.trsm!(side.val, uplo.val, tA.val, diag.val, value(α), value(A), B.val, map(value, rest)...)
    # The solution, read by the cotangent of A.
    keepX = ow[8] && active_array(A) && B isa Duplicated ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepX, Bold))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.trsm!)}, dret, tape,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepX, Bold = tape
    dα = α isa Active ? zero(α.val) : nothing
    B isa Duplicated || return (nothing, nothing, nothing, nothing, dα, nothing, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    X = keepX === nothing ? B.val : keepX
    X̄ = B.dval
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, X, X̄), rest)
    T = IB.compute_type(alg, Av, X, X̄)
    # The pullback composes trsm! and gemmt! with one algorithm: a widened
    # primal other than the widened reference resolves its widened tiled
    # algorithm by the operands (`Widened{F}(Fast())`).
    if alg isa IB.Widened
        alg = widened_derivative(alg, T)
    elseif alg isa Union{IB.Sided,IB.Fast}
        alg = IB.default_algorithm(IB.gemm!, Av, X, X̄)
    end
    m, n = size(X̄)
    if α isa Active
        # The solution with α = 1, from the B before the call.
        Z = IB.trsm!(s, u, t, d, one(real(T)), Av, copyto!(similar(Bold, T), Bold))
        dα = scalar_cotangent(α.val, inner(Z, X̄))
    end
    k = s == 'L' || s == 'l' ? m : n
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, s, m, n, alg))
    # The cotangent of a constant A is discarded; the storage type of X̄ keeps
    # the operands of one type for the tiled algorithms.
    Ā = A isa Duplicated ? A.dval : zeros(eltype(Av) === eltype(X̄) ? eltype(X̄) : T, k, k)
    pull_into!(G -> IB.trsm_pullback!(s, u, t, d, value(α), Av, X, X̄, one(real(T)), G, ws, alg),
               T, Ā)
    return (nothing, nothing, nothing, nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
end

# ---- trmm! ----

# The cotangent of B of trmm!, X̄ = conj(α) op(A)ᴴ X̄, the second step of
# trmm_pullback!, for a constant A.
function trmm_cotangent_b!(::Type{T}, s, u, t, d, α, A, X̄, policy...) where {T}
    tconj = T <: Complex && (t == 'T' || t == 't')
    tconj && (X̄ .= conj.(X̄))
    IB.trmm!(s, u, tconj || !(t == 'N' || t == 'n') ? 'N' : 'C', d, one(real(T)), A, X̄, policy...)
    tconj && (X̄ .= conj.(X̄))
    IB.exact_one(α) || scale_matrix!(T, conj(convert(T, α)), X̄)
    return X̄
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.trmm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    Bold = B isa Duplicated && (A isa Duplicated || α isa Duplicated) ? copy(B.val) : nothing
    if B isa Duplicated
        # dX = α M dB + α dM B + dα M B, with the B before the call.
        dX = B.dval
        # The algorithm of the call, which may widen, and its compute type
        # for the tangent.
        alg = derivative_algorithm(IB.default_algorithm(IB.trmm!, value(A), B.val), rest)
        T = IB.compute_type(alg, value(A), B.val)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, s, size(dX)..., alg))
        IB.trmm!(s, u, t, d, value(α), value(A), dX, ws, alg)
        if A isa Duplicated
            lower = u == 'L' || u == 'l'
            unit = d == 'U' || d == 'u'
            dX .+= IB.trmm!(s, u, t, 'N', value(α), triangle_copy(A.dval, lower, unit),
                            copyto!(similar(Bold, T), Bold))
        end
        α isa Duplicated &&
            (dX .+= IB.trmm!(s, u, t, d, α.dval, value(A), copyto!(similar(Bold, T), Bold)))
    end
    primal_call(() -> IB.trmm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...))
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.trmm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    ow = overwritten(config)
    # The B before the call, read by the cotangents of A and α.
    Bold = B isa Duplicated && (A isa Duplicated || α isa Active) ? copy(B.val) : nothing
    keepA = ow[7] && B isa Duplicated ? copy(value(A)) : nothing
    IB.trmm!(side.val, uplo.val, tA.val, diag.val, value(α), value(A), B.val,
             map(value, rest)...)
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, Bold))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.trmm!)}, dret, tape,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, Bold = tape
    dα = α isa Active ? zero(α.val) : nothing
    B isa Duplicated || return (nothing, nothing, nothing, nothing, dα, nothing, nothing,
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
    if A isa Duplicated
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

# ---- symm! and hemm! ----

for (f, fa, fb) in ((:symm!, :symm_pullback_a!, :symm_pullback_b!),
                    (:hemm!, :hemm_pullback_a!, :hemm_pullback_b!))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(B),
                                                            C.val), rest)
            sd, u = side.val, uplo.val
            if C isa Duplicated
                dC = C.dval
                Cold = β isa Duplicated ? copy(C.val) : nothing
                # dC = β dC + α (dM B + M dB) + dα M B + dβ C, dM the matrix of the
                # triangle of dA.
                s = value(β)
                if A isa Duplicated
                    IB.$f(sd, u, value(α), A.dval, value(B), s, dC, alg)
                    s = one(s)
                end
                if B isa Duplicated
                    IB.$f(sd, u, value(α), value(A), B.dval, s, dC, alg)
                    s = one(s)
                end
                if α isa Duplicated
                    IB.$f(sd, u, α.dval, value(A), value(B), s, dC, alg)
                    s = one(s)
                end
                s === value(β) && IB.$f(sd, u, zero(value(α)), value(A), value(B), s, dC, alg)
                if β isa Duplicated
                    if alg isa IB.Widened
                        _, update_alg = pullback_algorithm(IB.$f,
                            (value(A), value(B), C.val), rest)
                        for j in axes(dC, 2)
                            IB.axpy!(β.dval, view(Cold, :, j), view(dC, :, j), update_alg)
                        end
                    else
                        dC .+= β.dval .* Cold
                    end
                end
            end
            primal_call() do
                IB.$f(sd, u, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, side::Const{<:AbstractChar},
                                              uplo::Const{<:AbstractChar}, α, A, B, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] && (active_array(B) || α isa Active) ? copy(value(A)) : nothing
            keepB = ow[6] && (active_array(A) || α isa Active) ? copy(value(B)) : nothing
            Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
            IB.$f(side.val, uplo.val, value(α), value(A), value(B), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
        end

        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, keepB, Cold = tape
            Av = keepA === nothing ? value(A) : keepA
            Bv = keepB === nothing ? value(B) : keepB
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Duplicated || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                                        map(_ -> nothing, rest)...)
            sd, u = side.val, uplo.val
            C̄ = C.dval
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, Bv, C.val), rest)
            T = IB.compute_type(alg, Av, Bv, C.val)
            if alg isa IB.Widened
                alg = widened_derivative(alg, T)
            elseif alg isa IB.Fast
                alg = IB.default_algorithm(IB.$f, Av, Bv, C.val)
            end
            m, n = size(C̄)
            if α isa Active
                wsP = zeros(UInt8, IB.symm_workspace_size(T, sd, m, n, alg))
                P = IB.$f(sd, u, one(real(T)), Av, Bv, zero(real(T)), zeros(T, m, n), wsP, alg)
                dα = scalar_cotangent(α.val, inner(P, C̄))
            end
            if β isa Active
                beta_inner = IB.dotc(vec(Cold), vec(C̄), compute_policy(T, rest, Cold, C̄)...)
                dβ = scalar_cotangent(β.val, beta_inner)
            end
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, sd, m, n, alg))
            A isa Duplicated &&
                pull_into!(Ā -> IB.$fa(sd, u, value(α), Bv, C̄, one(real(T)), Ā, ws, alg), T,
                           A.dval)
            B isa Duplicated &&
                pull_into!(B̄ -> IB.$fb(sd, u, value(α), Av, C̄, one(real(T)), B̄, ws, alg), T,
                           B.dval)
            scale_matrix!(T, conj(convert(T, value(β))), C̄)
            return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                    map(_ -> nothing, rest)...)
        end
    end
end

# ---- syrk! and herk! ----

# The rows of the triangle of column j of an n × n matrix.
triangle_rows(lower::Bool, j::Int, n::Int) = lower ? (j:n) : (1:j)
# Σ conj(P[i, j]) Q[i, j] over the triangle, with the real parts of a
# Hermitian diagonal, which herk! reads and writes as real.
function triangle_inner(P, Q, lower::Bool, herm::Bool,
                        ::Type{T}=promote_type(eltype(P), eltype(Q))) where {T}
    n = size(Q, 1)
    t = zero(T)
    for j in 1:n, i in triangle_rows(lower, j, n)
        t += herm && i == j ? real(convert(T, P[i, i])) * real(convert(T, Q[i, i])) :
             conj(convert(T, P[i, j])) * convert(T, Q[i, j])
    end
    return t
end

for (f, f2, fp, herm) in ((:syrk!, :syr2k!, :syrk_pullback!, false),
                          (:herk!, :her2k!, :herk_pullback!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(A),
                                                            C.val), rest)
            # Tangents use rank-2k; resolve the policy before that composition.
            alg isa IB.Fast && (alg = IB.default_algorithm(IB.$f, value(A), C.val))
            alg isa IB.Widened && (alg = precision_algorithm(rest))
            u, t = uplo.val, trans.val
            lower = u == 'L' || u == 'l'
            if C isa Duplicated
                dC = C.dval
                Cold = β isa Duplicated ? copy(C.val) : nothing
                # On the triangle: dC = β dC + α (op(dA) op(A)ᵀ + op(A) op(dA)ᵀ)
                # + dα op(A) op(A)ᵀ + dβ C, with adjoints for herk!.
                s = value(β)
                if A isa Duplicated
                    IB.$f2(u, t, value(α), A.dval, value(A), s, dC, alg)
                    s = one(s)
                end
                if α isa Duplicated
                    IB.$f(u, t, α.dval, value(A), s, dC, alg)
                    s = one(s)
                end
                s === value(β) && IB.$f(u, t, zero(value(α)), value(A), s, dC, alg)
                if β isa Duplicated
                    n = size(dC, 1)
                    T = IB.compute_type(alg, value(A), C.val)
                    for j in 1:n, i in triangle_rows(lower, j, n)
                        c = $herm && i == j ? real(Cold[i, i]) : Cold[i, j]
                        dC[i, j] = convert(T, dC[i, j]) + convert(T, β.dval) * convert(T, c)
                    end
                end
            end
            primal_call() do
                IB.$f(u, t, value(α), value(A), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar}, α, A, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] && (active_array(A) || α isa Active) ? copy(value(A)) : nothing
            Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
            IB.$f(uplo.val, trans.val, value(α), value(A), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, Cold))
        end

        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, Cold = tape
            Av = keepA === nothing ? value(A) : keepA
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Duplicated || return (nothing, nothing, dα, nothing, dβ, nothing,
                                        map(_ -> nothing, rest)...)
            u, t = uplo.val, trans.val
            lower = u == 'L' || u == 'l'
            C̄ = C.dval
            hc = $herm && eltype(C̄) <: Complex
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, Av, C.val), rest)
            alg isa IB.Fast && (alg = IB.default_algorithm(IB.$f, Av, C.val))
            T = IB.compute_type(alg, Av, C.val)
            alg isa IB.Widened && (alg = widened_derivative(alg, T))
            n = size(C̄, 1)
            k = t == 'N' || t == 'n' ? size(Av, 2) : size(Av, 1)
            if α isa Active
                wsP = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
                P = IB.$f(u, t, one(real(T)), Av, zero(real(T)), zeros(T, n, n), wsP, alg)
                dα = scalar_cotangent(α.val, triangle_inner(P, C̄, lower, hc))
            end
            β isa Active && (dβ = scalar_cotangent(β.val, triangle_inner(Cold, C̄, lower, hc, T)))
            if A isa Duplicated
                ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, n, k, alg))
                IB.$fp(u, t, value(α), Av, C̄, one(real(T)), A.dval, ws, alg)
            end
            # The cotangent of the triangle of the C before the call; herk! reads
            # the real part of its diagonal.
            b = conj(convert(T, value(β)))
            for j in 1:n, i in triangle_rows(lower, j, n)
                if hc && i == j
                    C̄[i, i] = real(b) * real(C̄[i, i])
                else
                    C̄[i, j] = IB.exact_zero(b) ? zero(T) : IB.scale(b, convert(T, C̄[i, j]))
                end
            end
            return (nothing, nothing, dα, nothing, dβ, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# ---- the Cholesky factorization, its solve and the inverses ----

# The factorizations return the factored array with an integer status. The
# shadow of that tuple holds the shadow of the array; the status has none.
function factor_return(config, A::Annotation, rest::Tuple)
    primal = (A.val, rest...)
    shadow = A isa Duplicated ? (A.dval, rest...) : nothing
    if needs_shadow(config) && shadow !== nothing
        needs_primal(config) && return Duplicated(primal, shadow)
        return shadow
    end
    needs_primal(config) && return primal
    return nothing
end
function augmented_factor_return(config, A::Annotation, rest::Tuple, tape)
    primal = needs_primal(config) ? (A.val, rest...) : nothing
    shadow = needs_shadow(config) && A isa Duplicated ? (A.dval, rest...) : nothing
    return AugmentedReturn(primal, shadow, tape)
end
is_lower(u) = u == 'L' || u == 'l'
# op(A) op(B) by gemm! into a new matrix, so that the tangents of the rules
# have the bits of the package's kernels on every machine.
function ibmul(fa::Char, A::AbstractMatrix, fb::Char, B::AbstractMatrix)
    T = promote_type(eltype(A), eltype(B))
    m = fa == 'N' ? size(A, 1) : size(A, 2)
    n = fb == 'N' ? size(B, 2) : size(B, 1)
    return IB.gemm!(fa, fb, one(real(T)), A, B, zero(real(T)), zeros(T, m, n))
end
# The dense Hermitian matrix of the triangle of M in the type T, with the
# real part of the diagonal.
function hermitian_of(::Type{T}, M::AbstractMatrix, lower::Bool) where {T}
    n = size(M, 1)
    return [i == j ? T(real(M[i, i])) : (lower ? i > j : i < j) ? convert(T, M[i, j]) :
                                        conj(convert(T, M[j, i])) for i in 1:n, j in 1:n]
end
# Store the triangle of W into that of D.
function store_triangle!(D::AbstractMatrix, W::AbstractMatrix, lower::Bool, unit::Bool=false)
    n = size(D, 1)
    for j in 1:n, i in triangle_rows(lower, j, n)
        unit && i == j && continue
        D[i, j] = W[i, j]
    end
    return D
end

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

# ---- the LU factorization and its solve ----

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

# ---- the QR factorization ----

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
        x, dx = view(S, (j + 1):m, j), view(dA, (j + 1):m, j)
        u = [one(T); F[(j + 1):m, j]]
        dβ = (real(conj(α) * dα) + real(IB.dotc(x, dx))) / β
        dt = -dα / β + α * dβ / β^2
        du = [zero(T); (dx .- u[2:end] .* (dα - dβ)) ./ (α - β)]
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

# The algorithm of geqrf_pullback! for the call's algorithm: the call's
# Reference, Unblocked or Blocked algorithm, and the default otherwise.
function qr_pullback_algorithm(::Type{T}, rest::Tuple) where {T}
    alg = derivative_algorithm(IB.default_geqrf(T), rest)
    if alg isa IB.Fast
        ws = !isempty(rest) && first(rest).val isa IB.Workspace ? first(rest).val : nothing
        return IB.fast_qr(T, ws, alg)
    end
    return alg isa Union{IB.Reference,IB.Unblocked,IB.Blocked} ? alg : IB.default_geqrf(T)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.geqrf!)}, ::Type,
                             A::Annotation{<:AbstractMatrix}, tau::Annotation{<:AbstractVector},
                             rest::Annotation...)
    S = A isa Duplicated ? copy(A.val) : nothing
    primal_call(() -> IB.geqrf!(A.val, tau.val, map(value, rest)...))
    if A isa Duplicated
        dτ = qr_tangent!(A.dval, S, A.val, tau.val)
        tau isa Duplicated && copyto!(tau.dval, dτ)
    elseif tau isa Duplicated
        fill!(tau.dval, zero(eltype(tau.dval)))
    end
    return pair_return(config, A, tau)
end

function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.geqrf!)}, ::Type,
                                      A::Annotation{<:AbstractMatrix},
                                      tau::Annotation{<:AbstractVector}, rest::Annotation...)
    IB.geqrf!(A.val, tau.val, map(value, rest)...)
    ow = overwritten(config)
    keepF = ow[2] && A isa Duplicated ? copy(A.val) : nothing
    keepT = ow[3] && A isa Duplicated ? copy(tau.val) : nothing
    return augmented_pair_return(config, A, tau, (keepF, keepT))
end

function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.geqrf!)}, dret, tape,
                             A::Annotation{<:AbstractMatrix}, tau::Annotation{<:AbstractVector},
                             rest::Annotation...)
    keepF, keepT = tape
    if A isa Duplicated
        F = keepF === nothing ? A.val : keepF
        t = keepT === nothing ? tau.val : keepT
        T = eltype(F)
        τ̄ = tau isa Duplicated ? tau.dval : zeros(T, length(t))
        alg = qr_pullback_algorithm(T, rest)
        ws = zeros(UInt8, IB.geqrf_pullback_workspace_size(T, size(F, 1), size(F, 2), alg))
        IB.geqrf_pullback!(F, t, A.dval, τ̄, ws, alg)
    end
    # geqrf! writes tau without reading it.
    tau isa Duplicated && fill!(tau.dval, zero(eltype(tau.dval)))
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

# ---- level 1 ----

# The return of a forward rule with a scalar result.
function scalar_return(config, primal, tangent)
    needs_primal(config) && needs_shadow(config) && return Duplicated(primal, tangent)
    needs_shadow(config) && return tangent
    needs_primal(config) && return primal
    return nothing
end
shadow_or_zero(x::Duplicated) = x.dval
shadow_or_zero(x) = nothing
# y += a op(x) element by element, op the conjugate for `c`.
function add_scaled!(y::AbstractVector, a::Number, x::AbstractVector, c::Bool)
    for i in eachindex(y, x)
        y[i] += project(eltype(y), a * (c ? conj(x[i]) : x[i]))
    end
    return y
end
# The cotangent ȳ += a v of an operand, projected onto its space: the real
# part for a real operand of a complex computation.
accumulate!(ȳ::AbstractVector, a::Number, v::AbstractVector) = add_scaled!(ȳ, a, v, false)
add_scaled!(y, a, x, c, ::IB.Reference) = add_scaled!(y, a, x, c)
function add_scaled!(y, a, x, c, alg::IB.Widened)
    T = IB.compute_type(alg, y, x)
    for i in eachindex(y, x)
        v = convert(T, x[i])
        y[i] = project(eltype(y), convert(T, y[i]) + convert(T, a) * (c ? conj(v) : v))
    end
    return y
end
accumulate!(y, a, x, alg) = add_scaled!(y, a, x, false, alg)

# The scalar `a` as the primal call of `f` computes with it: converted to the
# compute type of its algorithm, the one in `rest` or the default for the
# arrays `defaults`, and of the arrays `arrays`. A narrow compute type can
# round it, even to zero, and a widened one keeps more of it.
function primal_scalar(f, a::Number, arrays::Tuple, defaults::Tuple, rest::Tuple)
    alg = isempty(rest) ? IB.default_algorithm(f, defaults...) : value(first(rest))
    return IB.convert_scalar(nameof(f), :α, IB.compute_type(alg, arrays...), a)
end

for (f, conj_first) in ((:dot, true), (:dotc, true), (:dotu, false))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type, x, y,
                                     rest::Annotation...)
            r = primal_call(() -> IB.$f(value(x), value(y), map(value, rest)...))
            dr = zero(r)
            # Tangent reductions retain the primal's explicit compute precision.
            policy = !isempty(rest) && value(last(rest)) isa IB.Widened ?
                     (value(last(rest)),) : ()
            x isa Duplicated && (dr += IB.$f(x.dval, value(y), policy...))
            y isa Duplicated && (dr += IB.$f(value(x), y.dval, policy...))
            return scalar_return(config, r, dr)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, x, y, rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[2] && y isa Duplicated ? copy(value(x)) : nothing
            keepy = ow[3] && x isa Duplicated ? copy(value(y)) : nothing
            r = IB.$f(value(x), value(y), map(value, rest)...)
            return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret::Active,
                                     tape, x, y, rest::Annotation...)
            keepx, keepy = tape
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            r̄ = dret.val
            # dotc: x̄ += conj(r̄) y, ȳ += r̄ x; dotu: x̄ += r̄ conj(y), ȳ += r̄ conj(x).
            if $conj_first
                x isa Duplicated && add_scaled!(x.dval, conj(r̄), yv, false, precision_algorithm(rest))
                y isa Duplicated && add_scaled!(y.dval, r̄, xv, false, precision_algorithm(rest))
            else
                x isa Duplicated && add_scaled!(x.dval, r̄, yv, true, precision_algorithm(rest))
                y isa Duplicated && add_scaled!(y.dval, r̄, xv, true, precision_algorithm(rest))
            end
            return (nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# The derivatives of a norm r = ‖x‖ ≠ 0: dr = Σ Re(conj(xᵢ) dxᵢ) / r and
# x̄ᵢ += xᵢ r̄ / r, each product of two components divided by r with their
# exponents apart (`mul_div`), so that no intermediate leaves the range in
# which the contribution is representable, for large and small elements alike.
function norm_tangent(x::AbstractVector, dx::AbstractVector, r::Real)
    s = zero(r)
    for i in eachindex(x, dx)
        s += mul_div(real(x[i]), real(dx[i]), r) + mul_div(imag(x[i]), imag(dx[i]), r)
    end
    return s
end
function norm_cotangent!(x̄::AbstractVector, x::AbstractVector, r::Real, r̄::Real)
    for i in eachindex(x̄, x)
        q = x[i] isa Complex ? complex(mul_div(real(x[i]), r̄, r), mul_div(imag(x[i]), r̄, r)) :
            mul_div(x[i], r̄, r)
        S = promote_type(eltype(x̄), typeof(q))
        x̄[i] = project(eltype(x̄), convert(S, x̄[i]) + q)
    end
    return x̄
end
# a b / r for finite nonzero a, b and r, from the fractions and exponents of
# the three, so that only the result can overflow or underflow; the plain
# expression for zeros, infinities and NaN.
function mul_div(a::Real, b::Real, r::Real)
    (iszero(a) || iszero(b) || !isfinite(a) || !isfinite(b) || !isfinite(r)) &&
        return a * b / r
    a, b, r = promote(a, b, r)
    fa, ea = frexp(a)
    fb, eb = frexp(b)
    fr, er = frexp(r)
    return ldexp(fa * fb / fr, ea + eb - er)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.nrm2)}, ::Type, x,
                             rest::Annotation...)
    r = primal_call(() -> IB.nrm2(value(x), map(value, rest)...))
    dr = x isa Duplicated && !iszero(r) ? norm_tangent(value(x), x.dval, r) : zero(r)
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.nrm2)}, ::Type, x,
                                      rest::Annotation...)
    r = IB.nrm2(value(x), map(value, rest)...)
    keepx = overwritten(config)[2] && x isa Duplicated ? copy(value(x)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, r))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.nrm2)}, dret::Active, tape,
                             x, rest::Annotation...)
    keepx, r = tape
    # x̄ += r̄ x / r; the norm has no derivative at zero, where it adds nothing.
    if x isa Duplicated && !iszero(r)
        norm_cotangent!(x.dval, keepx === nothing ? value(x) : keepx, r, dret.val)
    end
    return (nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.axpy!)}, ::Type, α, x,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    if y isa Duplicated
        # dy += dα x + α dx.
        x isa Duplicated && IB.axpy!(value(α), x.dval, y.dval, precision_policy(rest)...)
        α isa Duplicated && IB.axpy!(α.dval, value(x), y.dval, precision_policy(rest)...)
    end
    primal_call(() -> IB.axpy!(value(α), value(x), y.val, map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.axpy!)}, ::Type, α,
                                      x, y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepx = overwritten(config)[3] && α isa Active ? copy(value(x)) : nothing
    IB.axpy!(value(α), value(x), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Duplicated ? y.dval : nothing
    return AugmentedReturn(primal, shadow, keepx)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.axpy!)}, dret, keepx, α, x,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    dα = α isa Active ? zero(α.val) : nothing
    if y isa Duplicated
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        arrays = (value(x), y.val)
        x isa Duplicated &&
            accumulate!(x.dval, conj(primal_scalar(IB.axpy!, value(α), arrays, arrays, rest)),
                        ȳ, precision_algorithm(rest))
    end
    return (dα, nothing, nothing, map(_ -> nothing, rest)...)
end

# axpy_dot!: y = α x + y and r = dotc(z, y) on the updated y, where z may be
# y itself or alias x; the contributions of z and y to a shared shadow add.
function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.axpy_dot!)}, ::Type, α, x,
                             y::Annotation{<:AbstractVector}, z, rest::Annotation...)
    if y isa Duplicated
        x isa Duplicated && IB.axpy!(value(α), x.dval, y.dval, precision_policy(rest)...)
        α isa Duplicated && IB.axpy!(α.dval, value(x), y.dval, precision_policy(rest)...)
    end
    r = primal_call() do
        IB.axpy_dot!(value(α), value(x), y.val, value(z), map(value, rest)...)
    end
    # dr = dotc(dz, y) + dotc(z, dy) on the updated y and its tangent.
    dr = zero(r)
    z isa Duplicated && (dr += IB.dotc(z.dval, y.val, precision_policy(rest)...))
    y isa Duplicated && (dr += IB.dotc(value(z), y.dval, precision_policy(rest)...))
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.axpy_dot!)}, ::Type,
                                      α, x, y::Annotation{<:AbstractVector}, z,
                                      rest::Annotation...)
    ow = overwritten(config)
    keepx = ow[3] && α isa Active ? copy(value(x)) : nothing
    r = IB.axpy_dot!(value(α), value(x), y.val, value(z), map(value, rest)...)
    keepy = ow[4] && z isa Duplicated ? copy(y.val) : nothing
    keepz = ow[5] && y isa Duplicated ? copy(value(z)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, keepy, keepz))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.axpy_dot!)}, dret, tape, α,
                             x, y::Annotation{<:AbstractVector}, z, rest::Annotation...)
    keepx, keepy, keepz = tape
    yv = keepy === nothing ? y.val : keepy
    zv = keepz === nothing ? value(z) : keepz
    # The inner product: z̄ += conj(r̄) y and ȳ += r̄ z, with y updated.
    if dret isa Active
        r̄ = dret.val
        z isa Duplicated && add_scaled!(z.dval, conj(r̄), yv, false, precision_algorithm(rest))
        y isa Duplicated && add_scaled!(y.dval, r̄, zv, false, precision_algorithm(rest))
    end
    # The update, as for axpy!.
    dα = α isa Active ? zero(α.val) : nothing
    if y isa Duplicated
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        αp = primal_scalar(IB.axpy_dot!, value(α), (value(x), y.val),
                           (value(x), y.val, value(z)), rest)
        x isa Duplicated && accumulate!(x.dval, conj(αp), ȳ, precision_algorithm(rest))
    end
    return (dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.axpby!)}, ::Type, α, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    if y isa Duplicated
        # dy = β dy + dβ y + α dx + dα x, the terms of y in the compute type
        # of the primal.
        yold = β isa Duplicated ? copy(y.val) : nothing
        dy = y.dval
        T = primal_type(IB.axpby!, (value(x), y.val), rest)
        IB.scal!(value(β), dy, compute_policy(T, rest, dy)...)
        β isa Duplicated && IB.axpy!(β.dval, yold, dy, compute_policy(T, rest, yold, dy)...)
        x isa Duplicated && IB.axpy!(value(α), x.dval, dy, precision_policy(rest)...)
        α isa Duplicated && IB.axpy!(α.dval, value(x), dy, precision_policy(rest)...)
    end
    primal_call(() -> IB.axpby!(value(α), value(x), value(β), y.val, map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.axpby!)}, ::Type, α,
                                      x, β, y::Annotation{<:AbstractVector},
                                      rest::Annotation...)
    keepx = overwritten(config)[3] && α isa Active ? copy(value(x)) : nothing
    yold = β isa Active && y isa Duplicated ? copy(y.val) : nothing
    IB.axpby!(value(α), value(x), value(β), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Duplicated ? y.dval : nothing
    return AugmentedReturn(primal, shadow, (keepx, yold))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.axpby!)}, dret, tape, α, x,
                             β, y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepx, yold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    if y isa Duplicated
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        arrays = (value(x), y.val)
        T = primal_type(IB.axpby!, arrays, rest)
        β isa Active &&
            (dβ = scalar_cotangent(β.val, IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)))
        x isa Duplicated &&
            accumulate!(x.dval, conj(primal_scalar(IB.axpby!, value(α), arrays, arrays, rest)),
                        ȳ, precision_algorithm(rest))
        # The cotangent of the y before the call, with β in T, as the primal
        # scales it.
        IB.scal!(conj(value(β)), ȳ, compute_policy(T, rest, ȳ)...)
    end
    return (dα, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.scal!)}, ::Type, α,
                             x::Annotation{<:AbstractVector}, rest::Annotation...)
    if x isa Duplicated
        # dx = α dx + dα x.
        α isa Duplicated && (xold = copy(x.val))
        IB.scal!(value(α), x.dval, precision_policy(rest)...)
        α isa Duplicated && IB.axpy!(α.dval, xold, x.dval, precision_policy(rest)...)
    end
    primal_call(() -> IB.scal!(value(α), x.val, map(value, rest)...))
    return forward_return(config, x)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.scal!)}, ::Type, α,
                                      x::Annotation{<:AbstractVector}, rest::Annotation...)
    xold = α isa Active && x isa Duplicated ? copy(x.val) : nothing
    IB.scal!(value(α), x.val, map(value, rest)...)
    primal = needs_primal(config) ? x.val : nothing
    shadow = needs_shadow(config) && x isa Duplicated ? x.dval : nothing
    return AugmentedReturn(primal, shadow, xold)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.scal!)}, dret, xold, α,
                             x::Annotation{<:AbstractVector}, rest::Annotation...)
    dα = α isa Active ? zero(α.val) : nothing
    if x isa Duplicated
        α isa Active && (dα = scalar_cotangent(α.val, IB.dotc(xold, x.dval, precision_policy(rest)...)))
        IB.scal!(conj(value(α)), x.dval, precision_policy(rest)...)
    end
    return (dα, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.copy!)}, ::Type,
                             y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    if y isa Duplicated
        x isa Duplicated ? IB.copy!(y.dval, x.dval) : fill!(y.dval, zero(eltype(y.dval)))
    end
    primal_call(() -> IB.copy!(y.val, value(x), map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.copy!)}, ::Type,
                                      y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    IB.copy!(y.val, value(x), map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Duplicated ? y.dval : nothing
    return AugmentedReturn(primal, shadow, nothing)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.copy!)}, dret, tape,
                             y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    if y isa Duplicated
        x isa Duplicated && accumulate!(x.dval, one(real(eltype(y.dval))), y.dval, precision_algorithm(rest))
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

# ---- level 2 ----

# The flags of gemv! as for a one-column gemm!, and the vectors as columns.
as_column(v::AbstractVector) = reshape(v, length(v), 1)
# The compute type T of a call of `f` with the algorithm in `rest` or its
# default, and the algorithm of the gemm! pullbacks that computes in T: the
# reference algorithm, widened to T when the call widens.
function pullback_algorithm(f, arrays::Tuple, rest::Tuple)
    alg = derivative_algorithm(IB.default_algorithm(f, arrays...), rest)
    T = IB.compute_type(alg, arrays...)
    return T, alg isa IB.Widened ? IB.Widened{real(T)}(IB.Reference()) : IB.Reference()
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.gemv!)}, ::Type,
                             trans::Const{<:AbstractChar}, α, A, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    t = trans.val
    T, tangent_alg = pullback_algorithm(IB.gemv!, (value(A), value(x), y.val), rest)
    policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
    if y isa Duplicated
        dy = y.dval
        yold = β isa Duplicated ? copy(y.val) : nothing
        s = value(β)
        if A isa Duplicated
            IB.gemv!(t, value(α), A.dval, value(x), s, dy, policy...)
            s = one(s)
        end
        if x isa Duplicated
            IB.gemv!(t, value(α), value(A), x.dval, s, dy, policy...)
            s = one(s)
        end
        if α isa Duplicated
            IB.gemv!(t, α.dval, value(A), value(x), s, dy, policy...)
            s = one(s)
        end
        s === value(β) && IB.gemv!(t, zero(value(α)), value(A), value(x), s, dy, policy...)
        β isa Duplicated && IB.axpy!(β.dval, yold, dy, compute_policy(T, rest, yold, dy)...)
    end
    primal_call() do
        IB.gemv!(t, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
    end
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.gemv!)}, ::Type,
                                      trans::Const{<:AbstractChar}, α, A, x, β,
                                      y::Annotation{<:AbstractVector}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[4] && (active_array(x) || α isa Active) ? copy(value(A)) : nothing
    keepx = ow[5] && (active_array(A) || α isa Active) ? copy(value(x)) : nothing
    yold = β isa Active && y isa Duplicated ? copy(y.val) : nothing
    IB.gemv!(trans.val, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Duplicated ? y.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepx, yold))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.gemv!)}, dret, tape,
                             trans::Const{<:AbstractChar}, α, A, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepA, keepx, yold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    y isa Duplicated || return (nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    xv = keepx === nothing ? value(x) : keepx
    t = uppercase(trans.val)
    ȳ = y.dval
    T, alg = pullback_algorithm(IB.gemv!, (Av, xv, y.val), rest)
    if α isa Active
        P = IB.gemv!(t, one(real(T)), Av, xv, zero(real(T)), zeros(T, length(ȳ)))
        dα = scalar_cotangent(α.val, IB.dotc(P, ȳ))
    end
    if β isa Active
        beta_inner = IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)
        dβ = scalar_cotangent(β.val, beta_inner)
    end
    # The cotangents of A and x: those of gemm! with x and y as columns.
    m, n = length(ȳ), length(xv)
    if A isa Duplicated || x isa Duplicated
        ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, 1, n, alg))
        A isa Duplicated && pull_into!(T, A.dval) do Ā
            IB.gemm_pullback_a!(t, 'N', value(α), as_column(xv), as_column(ȳ), one(real(T)), Ā,
                                ws, alg)
        end
        x isa Duplicated && pull_into!(T, x.dval) do x̄
            IB.gemm_pullback_b!(t, 'N', value(α), Av, as_column(ȳ), one(real(T)),
                                as_column(x̄), ws, alg)
        end
    end
    scale_matrix!(T, conj(convert(T, value(β))), as_column(ȳ))
    return (nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

# The cotangents of A += α x op(y), op the conjugate for gerc!, for the
# cotangent Ā and α as the primal computes with it (`primal_scalar`): with
# q = op(y), x̄ += conj(α) Ā conj(q) and ȳ the cotangent of y through q,
# α Āᴴ x for gerc! and its conjugate otherwise, for the shadows that are not
# `nothing`; returns dotc(x, Ā conj(q)), the cotangent of α before its real
# part. α scales the products of Ā after them, so that `gemv!` does not
# convert it to a narrower type.
function rank_one_cotangents!(conj_y::Bool, α::Number, xv::AbstractVector, yv::AbstractVector,
                              Ā::AbstractMatrix, x̄, ȳ, alg::IB.Algorithm=IB.Reference())
    T = IB.compute_type(alg, xv, yv, Ā)
    policy = alg isa IB.Widened ? (alg,) : ()
    yq = conj_y ? yv : conj.(yv)
    u = IB.gemv!('N', one(real(T)), Ā, convert(Vector{T}, yq), zero(real(T)),
                 zeros(T, length(xv)), policy...)
    x̄ === nothing || accumulate!(x̄, conj(α), u, alg)
    if ȳ !== nothing
        w = IB.gemv!('C', one(real(T)), Ā, convert(Vector{T}, xv), zero(real(T)),
                     zeros(T, length(yv)), policy...)
        conj_y ? accumulate!(ȳ, α, w, alg) : add_scaled!(ȳ, conj(α), w, true, alg)
    end
    return IB.dotc(xv, u, policy...)
end

for (f, conj_y) in ((:ger!, false), (:geru!, false), (:gerc!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type, α, x,
                                     y, A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            if A isa Duplicated
                # dA += dα x op(y) + α dx op(y) + α x op(dy).
                x isa Duplicated && IB.$f(value(α), x.dval, value(y), A.dval, precision_policy(rest)...)
                y isa Duplicated && IB.$f(value(α), value(x), y.dval, A.dval, precision_policy(rest)...)
                α isa Duplicated && IB.$f(α.dval, value(x), value(y), A.dval, precision_policy(rest)...)
            end
            primal_call() do
                IB.$f(value(α), value(x), value(y), A.val, map(value, rest)...)
            end
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, α, x, y,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[3] && (active_array(y) || α isa Active) ? copy(value(x)) : nothing
            keepy = ow[4] && (active_array(x) || α isa Active) ? copy(value(y)) : nothing
            IB.$f(value(α), value(x), value(y), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Duplicated ? A.dval : nothing
            return AugmentedReturn(primal, shadow, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape, α,
                                     x, y, A::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepx, keepy = tape
            dα = α isa Active ? zero(α.val) : nothing
            A isa Duplicated || return (dα, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            arrays = (value(x), value(y), A.val)
            αp = primal_scalar(IB.$f, value(α), arrays, arrays, rest)
            g = rank_one_cotangents!($conj_y, αp, xv, yv, A.dval, shadow_or_zero(x),
                                     shadow_or_zero(y), precision_algorithm(rest))
            α isa Active && (dα = scalar_cotangent(α.val, g))
            return (dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

for (f, fm, pb) in ((:trsv!, :trsm!, :trsm_pullback!), (:trmv!, :trmm!, :trmm_pullback!))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     diag::Const{<:AbstractChar}, A,
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            u, t, d = uplo.val, trans.val, diag.val
            xold = $(f === :trmv!) && x isa Duplicated && A isa Duplicated ? copy(x.val) :
                   nothing
            primal_call(() -> IB.$f(u, t, d, value(A), x.val, map(value, rest)...))
            if x isa Duplicated
                dx = x.dval
                T, tangent_alg = pullback_algorithm(IB.$f, (value(A), x.val), rest)
                policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
                lower, unit = is_lower(u), d == 'U' || d == 'u'
                if $(f === :trsv!)
                    # dx = op(A)⁻¹ (dx - op(dA) x).
                    A isa Duplicated &&
                        (dx .-= IB.trmv!(u, t, 'N', triangle_copy(A.dval, lower, unit),
                                         convert(Vector{T}, copy(x.val)), policy...))
                    IB.trsv!(u, t, d, value(A), dx, policy...)
                else
                    # dx = op(A) dx + op(dA) x, with the x before the call.
                    IB.trmv!(u, t, d, value(A), dx, policy...)
                    A isa Duplicated &&
                        (dx .+= IB.trmv!(u, t, 'N', triangle_copy(A.dval, lower, unit),
                                         convert(Vector{T}, xold), policy...))
                end
            end
            return forward_return(config, x)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar},
                                              diag::Const{<:AbstractChar}, A,
                                              x::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] && x isa Duplicated ? copy(value(A)) : nothing
            # trmv! reads the x before the call, trsv! the solution.
            xold = $(f === :trmv!) && A isa Duplicated && x isa Duplicated ? copy(x.val) :
                   nothing
            IB.$f(uplo.val, trans.val, diag.val, value(A), x.val, map(value, rest)...)
            xsol = $(f === :trsv!) && ow[6] && A isa Duplicated && x isa Duplicated ?
                   copy(x.val) : nothing
            primal = needs_primal(config) ? x.val : nothing
            shadow = needs_shadow(config) && x isa Duplicated ? x.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, xold, xsol))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     diag::Const{<:AbstractChar}, A,
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            keepA, xold, xsol = tape
            x isa Duplicated || return (nothing, nothing, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            Av = keepA === nothing ? value(A) : keepA
            T, alg = pullback_algorithm(IB.$f, (Av, x.dval), rest)
            n = length(x.dval)
            Ā = A isa Duplicated ? A.dval : zeros(T, n, n)
            if $(f === :trsv!)
                X = as_column(xsol === nothing ? x.val : xsol)
                ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, 'L', n, 1, alg))
            else
                X = as_column(xold === nothing ? x.val : xold)
                ws = zeros(UInt8, IB.trmm_pullback_workspace_size(T, 'L', n, 1, alg))
            end
            IB.$pb('L', uplo.val, trans.val, diag.val, one(real(T)), Av, X, as_column(x.dval),
                   one(real(T)), Ā, ws, alg)
            return (nothing, nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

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
            if isempty(policy)
                dY .+= β.dval .* Yold
            else
                for j in axes(dY, 2)
                    IB.axpy!(β.dval, view(Yold, :, j), view(dY, :, j), policy...)
                end
            end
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
    Ā = A isa Duplicated ? A.dval : zeros(T, n, n, size(X.dval, 2))
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, 'L', n, 1, alg))
    for i in axes(X.dval, 2)
        pull_into!(T, view(Ā, :, :, i)) do G
            IB.trsm_pullback!('L', uplo.val, trans.val, diag.val, one(real(T)),
                              view(Av, :, :, i), view(Xv, :, i:i), view(X.dval, :, i:i),
                              one(real(T)), G, ws, alg)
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

# ---- the products on a triangle: gemmt!, syr2k!, her2k!, syr2!, her2! ----

# The cotangent of the written triangle of C as a dense matrix of the
# compute type: zero outside the triangle and, for a Hermitian update, which
# writes a real diagonal, the real part on it.
function triangle_cotangent(::Type{T}, C̄::AbstractMatrix, lower::Bool, herm::Bool) where {T}
    n = size(C̄, 1)
    return [(lower ? i >= j : i <= j) ? (herm && i == j ? T(real(C̄[i, i])) : convert(T, C̄[i, j])) :
            zero(T) for i in 1:n, j in 1:n]
end
# The triangle of C̄ becomes the cotangent of the C before the call, conj(β)
# times itself, and β times the real part on a Hermitian diagonal.
function scale_triangle_cotangent!(::Type{T}, β::Number, C̄::AbstractMatrix, lower::Bool,
                                   herm::Bool) where {T}
    b = conj(convert(T, β))
    n = size(C̄, 1)
    for j in 1:n, i in triangle_rows(lower, j, n)
        if herm && i == j
            C̄[i, i] = real(b) * real(C̄[i, i])
        else
            C̄[i, j] = IB.exact_zero(b) ? zero(T) : IB.scale(b, convert(T, C̄[i, j]))
        end
    end
    return C̄
end
# The cotangents of A and B of α op1(A) op2(B) + α₂ op1(B) op2(A) on a
# triangle, with Ct the cotangent of the triangle as a dense matrix: the
# GEMM pullbacks of the two terms.
function rank_2k_cotangents!(f1::Char, f2::Char, α, α₂, Av, Bv, Ct, Ā, B̄, alg)
    T = eltype(Ct)
    m, n = size(Ct)
    k = f1 == 'N' ? size(Av, 2) : size(Av, 1)
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    o = one(real(T))
    if Ā !== nothing
        pull_into!(T, Ā) do G
            IB.gemm_pullback_a!(f1, f2, α, Bv, Ct, o, G, ws, alg)
            IB.gemm_pullback_b!(f1, f2, α₂, Bv, Ct, o, G, ws, alg)
        end
    end
    if B̄ !== nothing
        pull_into!(T, B̄) do G
            IB.gemm_pullback_b!(f1, f2, α, Av, Ct, o, G, ws, alg)
            IB.gemm_pullback_a!(f1, f2, α₂, Av, Ct, o, G, ws, alg)
        end
    end
    return nothing
end
# The flags of the two gemm! terms of syr2k! and her2k!.
rank_2k_flags(t::Char, herm::Bool) =
    t == 'N' || t == 'n' ? ('N', herm ? 'C' : 'T') : (herm ? 'C' : 'T', 'N')

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.gemmt!)}, ::Type,
                             uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                             tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    u, a, b = uplo.val, tA.val, tB.val
    lower = is_lower(u)
    if C isa Duplicated
        dC = C.dval
        Cold = β isa Duplicated ? copy(C.val) : nothing
        s = value(β)
        if A isa Duplicated
            IB.gemmt!(u, a, b, value(α), A.dval, value(B), s, dC, precision_policy(rest)...)
            s = one(s)
        end
        if B isa Duplicated
            IB.gemmt!(u, a, b, value(α), value(A), B.dval, s, dC, precision_policy(rest)...)
            s = one(s)
        end
        if α isa Duplicated
            IB.gemmt!(u, a, b, α.dval, value(A), value(B), s, dC, precision_policy(rest)...)
            s = one(s)
        end
        s === value(β) && IB.gemmt!(u, a, b, zero(value(α)), value(A), value(B), s, dC, precision_policy(rest)...)
        if β isa Duplicated
            n = size(dC, 1)
            T = IB.compute_type(precision_algorithm(rest), value(A), value(B), C.val)
            for j in 1:n, i in triangle_rows(lower, j, n)
                dC[i, j] = convert(T, dC[i, j]) + convert(T, β.dval) * convert(T, Cold[i, j])
            end
        end
    end
    primal_call() do
        IB.gemmt!(u, a, b, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    end
    return forward_return(config, C)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.gemmt!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                                      tB::Const{<:AbstractChar}, α, A, B, β,
                                      C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[6] && (active_array(B) || α isa Active) ? copy(value(A)) : nothing
    keepB = ow[7] && (active_array(A) || α isa Active) ? copy(value(B)) : nothing
    Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
    IB.gemmt!(uplo.val, tA.val, tB.val, value(α), value(A), value(B), value(β), C.val,
              map(value, rest)...)
    primal = needs_primal(config) ? C.val : nothing
    shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.gemmt!)}, dret, tape,
                             uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                             tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepB, Cold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Duplicated || return (nothing, nothing, nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    Bv = keepB === nothing ? value(B) : keepB
    u, a, b = uplo.val, tA.val, tB.val
    lower = is_lower(u)
    C̄ = C.dval
    T = IB.compute_type(precision_algorithm(rest), Av, Bv, C̄)
    Ct = triangle_cotangent(T, C̄, lower, false)
    alg = isempty(precision_policy(rest)) ? IB.default_algorithm(IB.gemm!, T) : precision_algorithm(rest)
    if α isa Active
        P = IB.gemm!(a, b, one(real(T)), Av, Bv, zero(real(T)), zeros(T, size(C̄)), precision_policy(rest)...)
        dα = scalar_cotangent(α.val, inner(P, Ct))
    end
    β isa Active && (dβ = scalar_cotangent(β.val, triangle_inner(Cold, C̄, lower, false, T)))
    m, n = size(Ct)
    k = a == 'N' || a == 'n' ? size(Av, 2) : size(Av, 1)
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    A isa Duplicated &&
        pull_into!(Ā -> IB.gemm_pullback_a!(a, b, value(α), Bv, Ct, one(real(T)), Ā, ws, alg),
                   T, A.dval)
    B isa Duplicated &&
        pull_into!(B̄ -> IB.gemm_pullback_b!(a, b, value(α), Av, Ct, one(real(T)), B̄, ws, alg),
                   T, B.dval)
    scale_triangle_cotangent!(T, value(β), C̄, lower, false)
    return (nothing, nothing, nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

for (f, herm) in ((:syr2k!, false), (:her2k!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            u, t = uplo.val, trans.val
            lower = is_lower(u)
            if C isa Duplicated
                dC = C.dval
                Cold = β isa Duplicated ? copy(C.val) : nothing
                s = value(β)
                if A isa Duplicated
                    IB.$f(u, t, value(α), A.dval, value(B), s, dC, precision_policy(rest)...)
                    s = one(s)
                end
                if B isa Duplicated
                    IB.$f(u, t, value(α), value(A), B.dval, s, dC, precision_policy(rest)...)
                    s = one(s)
                end
                if α isa Duplicated
                    IB.$f(u, t, α.dval, value(A), value(B), s, dC, precision_policy(rest)...)
                    s = one(s)
                end
                s === value(β) && IB.$f(u, t, zero(value(α)), value(A), value(B), s, dC, precision_policy(rest)...)
                if β isa Duplicated
                    n = size(dC, 1)
                    T = IB.compute_type(precision_algorithm(rest), value(A), value(B), C.val)
                    for j in 1:n, i in triangle_rows(lower, j, n)
                        c = $herm && i == j ? real(Cold[i, i]) : Cold[i, j]
                        dC[i, j] = convert(T, dC[i, j]) + convert(T, β.dval) * convert(T, c)
                    end
                end
            end
            primal_call() do
                IB.$f(u, t, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar}, α, A, B, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] ? copy(value(A)) : nothing
            keepB = ow[6] ? copy(value(B)) : nothing
            Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
            IB.$f(uplo.val, trans.val, value(α), value(A), value(B), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, keepB, Cold = tape
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Duplicated || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                                        map(_ -> nothing, rest)...)
            Av = keepA === nothing ? value(A) : keepA
            Bv = keepB === nothing ? value(B) : keepB
            u = uplo.val
            lower = is_lower(u)
            C̄ = C.dval
            T = IB.compute_type(precision_algorithm(rest), Av, Bv, C̄)
            hc = $herm && T <: Complex
            Ct = triangle_cotangent(T, C̄, lower, hc)
            f1, f2 = rank_2k_flags(trans.val, hc)
            αv = convert(T, value(α))
            α₂ = hc ? conj(αv) : αv
            if α isa Active
                P1 = IB.gemm!(f1, f2, one(real(T)), Av, Bv, zero(real(T)), zeros(T, size(C̄)), precision_policy(rest)...)
                P2 = IB.gemm!(f1, f2, one(real(T)), Bv, Av, zero(real(T)), zeros(T, size(C̄)), precision_policy(rest)...)
                g = hc ? inner(P1, Ct) + conj(inner(P2, Ct)) : inner(P1, Ct) + inner(P2, Ct)
                dα = scalar_cotangent(α.val, g)
            end
            β isa Active && (dβ = scalar_cotangent(β.val, triangle_inner(Cold, C̄, lower, hc, T)))
            rank_2k_cotangents!(f1, f2, αv, α₂, Av, Bv, Ct,
                                A isa Duplicated ? A.dval : nothing,
                                B isa Duplicated ? B.dval : nothing,
                                (isempty(precision_policy(rest)) ? IB.default_algorithm(IB.gemm!, T) : precision_algorithm(rest)))
            scale_triangle_cotangent!(T, value(β), C̄, lower, hc)
            return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                    map(_ -> nothing, rest)...)
        end
    end
end

# ---- the symmetric and Hermitian matrix-vector kernels ----

# The diagonal of a complex matrix made real; a real matrix is unchanged.
function real_diagonal!(M::AbstractMatrix)
    eltype(M) <: Complex || return M
    for i in 1:minimum(size(M))
        M[i, i] = real(M[i, i])
    end
    return M
end

for (f, fm, fa, fb, fr, fr2, herm) in
    ((:symv!, :symm!, :symm_pullback_a!, :symm_pullback_b!, :syr!, :syr2!, false),
     (:hemv!, :hemm!, :hemm_pullback_a!, :hemm_pullback_b!, :her!, :her2!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, A, x, β,
                                     y::Annotation{<:AbstractVector}, rest::Annotation...)
            u = uplo.val
            if y isa Duplicated
                dy = y.dval
                yold = β isa Duplicated ? copy(y.val) : nothing
                s = value(β)
                if A isa Duplicated
                    IB.$f(u, value(α), A.dval, value(x), s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                if x isa Duplicated
                    IB.$f(u, value(α), value(A), x.dval, s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                if α isa Duplicated
                    IB.$f(u, α.dval, value(A), value(x), s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                s === value(β) && IB.$f(u, zero(value(α)), value(A), value(x), s, dy, precision_policy(rest)...)
                T = IB.compute_type(precision_algorithm(rest), value(A), value(x), y.val)
                β isa Duplicated && IB.axpy!(β.dval, yold, dy, compute_policy(T, rest, yold, dy)...)
            end
            primal_call() do
                IB.$f(u, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
            end
            return forward_return(config, y)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, A, x, β,
                                              y::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[4] && (active_array(x) || α isa Active) ? copy(value(A)) : nothing
            keepx = ow[5] && (active_array(A) || α isa Active) ? copy(value(x)) : nothing
            yold = β isa Active && y isa Duplicated ? copy(y.val) : nothing
            IB.$f(uplo.val, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
            primal = needs_primal(config) ? y.val : nothing
            shadow = needs_shadow(config) && y isa Duplicated ? y.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, keepx, yold))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, α, A, x, β,
                                     y::Annotation{<:AbstractVector}, rest::Annotation...)
            keepA, keepx, yold = tape
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            y isa Duplicated || return (nothing, dα, nothing, nothing, dβ, nothing,
                                        map(_ -> nothing, rest)...)
            Av = keepA === nothing ? value(A) : keepA
            xv = keepx === nothing ? value(x) : keepx
            u = uplo.val
            ȳ = y.dval
            T = IB.compute_type(precision_algorithm(rest), Av, xv, ȳ)
            if α isa Active
                P = IB.$f(u, one(real(T)), Av, xv, zero(real(T)), zeros(T, length(ȳ)), precision_policy(rest)...)
                dα = scalar_cotangent(α.val, IB.dotc(P, ȳ, precision_policy(rest)...))
            end
            β isa Active &&
                (dβ = scalar_cotangent(β.val, IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)))
            n = length(ȳ)
            alg = precision_algorithm(rest)
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, 'L', n, 1, alg))
            A isa Duplicated && IB.$fa('L', u, value(α), as_column(xv), as_column(ȳ),
                                       one(real(T)), A.dval, ws, alg)
            x isa Duplicated && IB.$fb('L', u, value(α), Av, as_column(ȳ), one(real(T)),
                                       as_column(x.dval), ws, alg)
            IB.scal!(conj(convert(T, value(β))), ȳ, compute_policy(T, rest, ȳ)...)
            return (nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
        end

        # The rank-one update of a triangle: syr!/her!, as syrk!/herk! of one column.
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$fr)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, x,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            u = uplo.val
            if A isa Duplicated
                # dA += α (dx op(x) + x op(dx)) + dα x op(x) on the triangle.
                x isa Duplicated && IB.$fr2(u, value(α), x.dval, value(x), A.dval, precision_policy(rest)...)
                α isa Duplicated && IB.$fr(u, α.dval, value(x), A.dval, precision_policy(rest)...)
                $herm && real_diagonal!(A.dval)
            end
            primal_call(() -> IB.$fr(u, value(α), value(x), A.val, map(value, rest)...))
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$fr)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, x,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            keepx = overwritten(config)[4] ? copy(value(x)) : nothing
            IB.$fr(uplo.val, value(α), value(x), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Duplicated ? A.dval : nothing
            return AugmentedReturn(primal, shadow, keepx)
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$fr)}, dret, keepx,
                                     uplo::Const{<:AbstractChar}, α, x,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            dα = α isa Active ? zero(α.val) : nothing
            A isa Duplicated || return (nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            u = uplo.val
            lower = is_lower(u)
            Ā = A.dval
            T = IB.compute_type(precision_algorithm(rest), xv, Ā)
            hc = $herm && T <: Complex
            n = length(xv)
            if α isa Active
                P = zeros(T, n, n)
                IB.$fr(u, one(real(T)), convert(Vector{T}, xv), P, precision_policy(rest)...)
                dα = scalar_cotangent(α.val, triangle_inner(P, Ā, lower, hc))
            end
            if x isa Duplicated
                alg = precision_algorithm(rest)
                ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, n, 1, alg))
                pb = hc ? IB.herk_pullback! : IB.syrk_pullback!
                pb(u, 'N', value(α), as_column(xv), Ā, one(real(T)), as_column(x.dval), ws, alg)
            end
            # The update reads the real part of a Hermitian diagonal.
            hc && real_diagonal!(Ā)
            return (nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
        end

        # The rank-two update of a triangle: syr2!/her2!, as syr2k!/her2k! of
        # one column each.
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$fr2)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, x, y,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            u = uplo.val
            if A isa Duplicated
                x isa Duplicated && IB.$fr2(u, value(α), x.dval, value(y), A.dval, precision_policy(rest)...)
                y isa Duplicated && IB.$fr2(u, value(α), value(x), y.dval, A.dval, precision_policy(rest)...)
                α isa Duplicated && IB.$fr2(u, α.dval, value(x), value(y), A.dval, precision_policy(rest)...)
                $herm && real_diagonal!(A.dval)
            end
            primal_call() do
                IB.$fr2(u, value(α), value(x), value(y), A.val, map(value, rest)...)
            end
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$fr2)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, x, y,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[4] ? copy(value(x)) : nothing
            keepy = ow[5] ? copy(value(y)) : nothing
            IB.$fr2(uplo.val, value(α), value(x), value(y), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Duplicated ? A.dval : nothing
            return AugmentedReturn(primal, shadow, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$fr2)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, α, x, y,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            keepx, keepy = tape
            dα = α isa Active ? zero(α.val) : nothing
            A isa Duplicated || return (nothing, dα, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            lower = is_lower(uplo.val)
            Ā = A.dval
            T = IB.compute_type(precision_algorithm(rest), xv, yv, Ā)
            hc = $herm && T <: Complex
            Ct = triangle_cotangent(T, Ā, lower, hc)
            f1, f2 = rank_2k_flags('N', hc)
            αv = convert(T, value(α))
            α₂ = hc ? conj(αv) : αv
            X, Y = as_column(convert(Vector{T}, xv)), as_column(convert(Vector{T}, yv))
            if α isa Active
                P1 = IB.gemm!(f1, f2, one(real(T)), X, Y, zero(real(T)), zeros(T, size(Ā)), precision_policy(rest)...)
                P2 = IB.gemm!(f1, f2, one(real(T)), Y, X, zero(real(T)), zeros(T, size(Ā)), precision_policy(rest)...)
                g = hc ? inner(P1, Ct) + conj(inner(P2, Ct)) : inner(P1, Ct) + inner(P2, Ct)
                dα = scalar_cotangent(α.val, g)
            end
            rank_2k_cotangents!(f1, f2, αv, α₂, X, Y, Ct,
                                x isa Duplicated ? as_column(x.dval) : nothing,
                                y isa Duplicated ? as_column(y.dval) : nothing, precision_algorithm(rest))
            hc && real_diagonal!(Ā)
            return (nothing, dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# ---- swap!, fill!, rot!, asum and iamax ----

EnzymeRules.inactive(::typeof(IB.iamax), args...) = nothing

# The forward return and the augmented return of a kernel that returns the
# pair (x, y).
function pair_return(config, x, y)
    shadow = x isa Duplicated && y isa Duplicated ? (x.dval, y.dval) : nothing
    if needs_shadow(config) && shadow !== nothing
        needs_primal(config) && return Duplicated((x.val, y.val), shadow)
        return shadow
    end
    needs_primal(config) && return (value(x), value(y))
    return nothing
end
augmented_pair_return(config, x, y, tape) =
    AugmentedReturn(needs_primal(config) ? (value(x), value(y)) : nothing,
                    needs_shadow(config) && x isa Duplicated && y isa Duplicated ?
                    (x.dval, y.dval) : nothing, tape)

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.swap!)}, ::Type, x, y,
                             rest::Annotation...)
    primal_call(() -> IB.swap!(value(x), value(y), map(value, rest)...))
    if x isa Duplicated && y isa Duplicated
        IB.swap!(x.dval, y.dval)
    elseif x isa Duplicated
        fill!(x.dval, zero(eltype(x.dval)))
    elseif y isa Duplicated
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return pair_return(config, x, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.swap!)}, ::Type, x,
                                      y, rest::Annotation...)
    IB.swap!(value(x), value(y), map(value, rest)...)
    return augmented_pair_return(config, x, y, nothing)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.swap!)}, dret, tape, x, y,
                             rest::Annotation...)
    if x isa Duplicated && y isa Duplicated
        IB.swap!(x.dval, y.dval)
    elseif x isa Duplicated
        fill!(x.dval, zero(eltype(x.dval)))
    elseif y isa Duplicated
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.fill!)}, ::Type,
                             x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    primal_call(() -> IB.fill!(x.val, value(a), map(value, rest)...))
    x isa Duplicated && fill!(x.dval, a isa Duplicated ? a.dval : zero(eltype(x.dval)))
    return forward_return(config, x)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.fill!)}, ::Type,
                                      x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    IB.fill!(x.val, value(a), map(value, rest)...)
    primal = needs_primal(config) ? x.val : nothing
    shadow = needs_shadow(config) && x isa Duplicated ? x.dval : nothing
    return AugmentedReturn(primal, shadow, nothing)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.fill!)}, dret, tape,
                             x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    da = a isa Active ? zero(a.val) : nothing
    if x isa Duplicated
        if a isa Active
            alg = precision_algorithm(rest)
            if alg isa IB.Widened
                T = IB.compute_type(alg, x.val)
                total = zero(T)
                for v in x.dval
                    total += convert(T, v)
                end
            else
                total = sum(x.dval)
            end
            da = scalar_cotangent(a.val, total)
        end
        fill!(x.dval, zero(eltype(x.dval)))
    end
    return (nothing, da, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.asum)}, ::Type, x,
                             rest::Annotation...)
    r = primal_call(() -> IB.asum(value(x), map(value, rest)...))
    dr = zero(r)
    if x isa Duplicated
        for (v, d) in zip(value(x), x.dval)
            dr += sign(real(v)) * convert(typeof(r), real(d)) +
                  sign(imag(v)) * convert(typeof(r), imag(d))
        end
    end
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.asum)}, ::Type, x,
                                      rest::Annotation...)
    r = IB.asum(value(x), map(value, rest)...)
    keepx = overwritten(config)[2] && x isa Duplicated ? copy(value(x)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, keepx)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.asum)}, dret::Active, keepx,
                             x, rest::Annotation...)
    # The subgradient of |t| is sign(t), zero at zero.
    if x isa Duplicated
        xv = keepx === nothing ? value(x) : keepx
        r̄ = dret.val
        for i in eachindex(xv, x.dval)
            v = xv[i]
            x.dval[i] += eltype(x.dval) <: Complex ?
                         complex(r̄ * sign(real(v)), r̄ * sign(imag(v))) : r̄ * sign(v)
        end
    end
    return (nothing, map(_ -> nothing, rest)...)
end
EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.asum)}, dret::Type, tape,
                    args::Annotation...) = map(_ -> nothing, args)

function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.rot!)}, ::Type, x, y, c, s,
                             rest::Annotation...)
    xo, yo = copy(value(x)), copy(value(y))
    primal_call(() -> IB.rot!(value(x), value(y), value(c), value(s), map(value, rest)...))
    if x isa Duplicated || y isa Duplicated
        # dx' = dc x + c dx + ds y + s dy, dy' = dc y + c dy - conj(ds) x - conj(s) dx.
        dx = x isa Duplicated ? x.dval : zero(xo)
        dy = y isa Duplicated ? y.dval : zero(yo)
        T = IB.compute_type(precision_algorithm(rest), xo, yo)
        cv, sv = convert(real(T), value(c)), convert(T, value(s))
        dc = c isa Duplicated ? convert(real(T), c.dval) : zero(cv)
        ds = s isa Duplicated ? convert(T, s.dval) : zero(sv)
        nx = @. dc * xo + cv * dx + ds * yo + sv * dy
        ny = @. dc * yo + cv * dy - conj(ds) * xo - conj(sv) * dx
        x isa Duplicated && copyto!(x.dval, nx)
        y isa Duplicated && copyto!(y.dval, ny)
    end
    return pair_return(config, x, y)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.rot!)}, ::Type, x, y,
                                      c, s, rest::Annotation...)
    keep = c isa Active || s isa Active ? (copy(value(x)), copy(value(y))) : nothing
    IB.rot!(value(x), value(y), value(c), value(s), map(value, rest)...)
    return augmented_pair_return(config, x, y, keep)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.rot!)}, dret, keep, x, y, c,
                             s, rest::Annotation...)
    dc = c isa Active ? zero(c.val) : nothing
    ds = s isa Active ? zero(s.val) : nothing
    T = promote_type(eltype(value(x)), eltype(value(y)))
    x̄ = x isa Duplicated ? x.dval : zeros(T, length(value(x)))
    ȳ = y isa Duplicated ? y.dval : zeros(T, length(value(y)))
    if keep !== nothing
        xo, yo = keep
        c isa Active && (dc = scalar_cotangent(c.val, real(IB.dotc(x̄, xo, precision_policy(rest)...) + IB.dotc(ȳ, yo, precision_policy(rest)...))))
        s isa Active && (ds = scalar_cotangent(s.val, IB.dotc(yo, x̄, precision_policy(rest)...) - IB.dotc(ȳ, xo, precision_policy(rest)...)))
    end
    # x̄ = c x̄' - s ȳ', ȳ = conj(s) x̄' + c ȳ': the rotation with -s.
    IB.rot!(x̄, ȳ, value(c), -value(s), precision_policy(rest)...)
    return (nothing, nothing, dc, ds, map(_ -> nothing, rest)...)
end


# ---- the triple products ----

# The triple products update a region of C, all of it or a triangle, with
# α P + β C, where P is a sum of chains: products of up to four factors,
# each a matrix of an argument under the flag op ('N', 'T' or 'C'). The
# kind of a factor gives its matrix: :plain the argument, :sym and :herm
# the symmetric and Hermitian matrices of its triangle, :diag the diagonal
# matrix of a vector, :tri its triangle and :invtri the inverse of its
# triangle. A chain carries α or, for he2cong!, conj(α). The rules form
# the dense matrices of the factors with the kernels and differentiate the
# chains by the product rule; their bits do not depend on the association
# of the triple product, which a derivative does not need to reproduce.
struct ChainFactor{A}
    op::Char
    kind::Symbol
    src::A
    lower::Bool
end
ChainFactor(op::Char, kind::Symbol, src) = ChainFactor(op, kind, src, false)

struct Region
    full::Bool
    lower::Bool
    herm::Bool
end

function symmetric_of(::Type{T}, M::AbstractMatrix, lower::Bool) where {T}
    n = size(M, 1)
    return [(lower ? i >= j : i <= j) ? convert(T, M[i, j]) : convert(T, M[j, i])
            for i in 1:n, j in 1:n]
end

# The dense matrix of a factor of kind `kind` for the array M.
function factor_matrix(::Type{T}, kind::Symbol, M, lower::Bool) where {T}
    kind === :plain && return Matrix{T}(M)
    kind === :sym && return symmetric_of(T, M, lower)
    kind === :herm && return hermitian_of(T, M, lower)
    if kind === :diag
        k = length(M)
        return [i == j ? convert(T, M[i]) : zero(T) for i in 1:k, j in 1:k]
    end
    W = Matrix{T}(triangle_copy(M, lower, false))
    kind === :tri && return W
    n = size(W, 1)
    X = [i == j ? one(T) : zero(T) for i in 1:n, j in 1:n]
    return IB.trsm!('L', lower ? 'L' : 'U', 'N', 'N', one(real(T)), W, X)
end

# The tangent of the matrix V of a factor for the tangent dM of its array.
function factor_tangent(::Type{T}, f::ChainFactor, V::AbstractMatrix) where {T}
    f.src isa Duplicated || return nothing
    dM = f.src.dval
    f.kind === :invtri || return factor_matrix(T, f.kind, dM, f.lower)
    # d(W⁻¹) = -W⁻¹ dW W⁻¹.
    dW = factor_matrix(T, :tri, dM, f.lower)
    return -ibmul('N', ibmul('N', V, 'N', dW), 'N', V)
end

# Add x to S[i] in the element type of S, its real part for a real S.
add_to!(S::AbstractArray, i, x) = (S[i] += eltype(S) <: Real ? real(x) : x; S)

# Add the cotangent of a factor whose dense matrix V has the cotangent M̄
# to the shadow of its array.
function factor_pullback!(f::ChainFactor, V::AbstractMatrix, M̄::AbstractMatrix)
    f.src isa Duplicated || return nothing
    S = f.src.dval
    k = f.kind
    if k === :plain
        for j in axes(M̄, 2), i in axes(M̄, 1)
            add_to!(S, CartesianIndex(i, j), M̄[i, j])
        end
    elseif k === :diag
        for p in eachindex(S)
            add_to!(S, p, M̄[p, p])
        end
    else
        G = k === :invtri ? -ibmul('N', ibmul('C', V, 'N', M̄), 'C', V) : M̄
        n = size(G, 1)
        for j in 1:n, i in triangle_rows(f.lower, j, n)
            g = G[i, j]
            if i != j
                k === :sym && (g += G[j, i])
                k === :herm && (g += conj(G[j, i]))
            elseif k === :herm
                g = real(g)
            end
            add_to!(S, CartesianIndex(i, j), g)
        end
    end
    return nothing
end

op_copy(op::Char, M::AbstractMatrix) =
    op == 'N' ? copy(M) : op == 'T' ? Matrix(transpose(M)) : Matrix(adjoint(M))

# The product of the factors lo:hi of a chain under their flags.
function chain_product(vals, fs, lo::Int, hi::Int)
    P = op_copy(fs[lo].op, vals[lo])
    for k in (lo + 1):hi
        P = ibmul('N', P, fs[k].op, vals[k])
    end
    return P
end
chain_product(vals, fs) = chain_product(vals, fs, 1, length(fs))

# The tangent of a chain, the sum over its factors of the chain with the
# tangent of that factor, or nothing for constant factors.
function chain_tangent(::Type{T}, vals, fs) where {T}
    dP = nothing
    for k in eachindex(fs)
        dV = factor_tangent(T, fs[k], vals[k])
        dV === nothing && continue
        tv = Any[vals...]
        tv[k] = dV
        term = chain_product(tv, fs)
        dP === nothing ? (dP = term) : (dP .+= term)
    end
    return dP
end

# Add the cotangents of the factors of a chain whose product has the
# cotangent G: that of op_k(V_k) is Lᴴ G Rᴴ, with L and R the products of
# the factors before and after it, mapped back through op_k.
function chain_pullback!(vals, fs, G::AbstractMatrix)
    n = length(fs)
    for k in 1:n
        fs[k].src isa Duplicated || continue
        X = k == 1 ? copy(G) : ibmul('C', chain_product(vals, fs, 1, k - 1), 'N', G)
        k == n || (X = ibmul('N', X, 'C', chain_product(vals, fs, k + 1, n)))
        factor_pullback!(fs[k], vals[k], fs[k].op == 'N' ? X :
                                          fs[k].op == 'T' ? Matrix(transpose(X)) :
                                          Matrix(adjoint(X)))
    end
    return nothing
end

chain_scalar(kind::Symbol, a) = kind === :alpha ? a : conj(a)
chain_type(chains, C) =
    promote_type(eltype(value(C)),
                 (eltype(value(f.src)) for (_, fs) in chains for f in fs)...)
chain_values(::Type{T}, chains) where {T} =
    [[factor_matrix(T, f.kind, value(f.src), f.lower) for f in fs] for (_, fs) in chains]

# The region of M as a dense matrix of T with zeros elsewhere, the real part
# on a Hermitian diagonal.
region_matrix(::Type{T}, r::Region, M::AbstractMatrix) where {T} =
    r.full ? Matrix{T}(M) : triangle_cotangent(T, M, r.lower, r.herm)

function store_region!(D::AbstractMatrix, r::Region, W::AbstractMatrix)
    r.herm && real_diagonal!(W)
    return r.full ? copyto!(D, W) : store_triangle!(D, W, r.lower)
end

# The tangent of the region of C: Σ (dsᵢ Pᵢ + sᵢ dPᵢ) + dβ C₀ + β dC₀, before
# the call writes C.
function triple_tangent!(region::Region, chains, α, β, C, alg=IB.Reference())
    C isa Duplicated || return nothing
    T = IB.widened(alg, chain_type(chains, C))
    vals = chain_values(T, chains)
    out = zeros(T, size(C.val))
    for (c, (kind, fs)) in enumerate(chains)
        dP = chain_tangent(T, vals[c], fs)
        dP === nothing || (out .+= chain_scalar(kind, value(α)) .* dP)
        α isa Duplicated && (out .+= chain_scalar(kind, α.dval) .* chain_product(vals[c], fs))
    end
    b = value(β)
    IB.exact_zero(b) || (out .+= b .* region_matrix(T, region, C.dval))
    β isa Duplicated && (out .+= β.dval .* region_matrix(T, region, C.val))
    store_region!(C.dval, region, out)
    return nothing
end

# The cotangents of a triple product from that of the region of C, with the
# dense factor matrices and the C before the call that the forward pass saved.
function triple_cotangents!(region::Region, chains, vals, Cold, α, β, C, alg=IB.Reference())
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Duplicated || return (dα, dβ)
    T = IB.widened(alg, chain_type(chains, C))
    Ḡ = region_matrix(T, region, C.dval)
    if α isa Active
        g = zero(T)
        for (c, (kind, fs)) in enumerate(chains)
            P = chain_product(vals[c], fs)
            g += kind === :alpha ? inner(P, Ḡ) : inner(Ḡ, P)
        end
        dα = scalar_cotangent(α.val, g)
    end
    β isa Active && (dβ = scalar_cotangent(β.val, inner(region_matrix(T, region, Cold), Ḡ)))
    for (c, (kind, fs)) in enumerate(chains)
        chain_pullback!(vals[c], fs, conj(chain_scalar(kind, value(α))) .* Ḡ)
    end
    b = value(β)
    if region.full
        b̄ = conj(convert(T, b))
        C.dval .= IB.exact_zero(b̄) ? zero(T) : b̄ .* C.dval
    else
        scale_triangle_cotangent!(T, b, C.dval, region.lower, region.herm)
    end
    return (dα, dβ)
end

# The chains and the region of each kernel from its flags and arrays.
function triple_chains(::typeof(IB.gemm3!), flags, arrays)
    _, tV, tU = map(c -> uppercase(value(c)), flags)
    V, A, U = arrays
    fs = (ChainFactor(tV, :plain, V), ChainFactor('N', :plain, A), ChainFactor(tU, :plain, U))
    return ((:alpha, fs),), Region(true, false, false)
end
function triple_chains(::typeof(IB.gemmw!), flags, arrays)
    tA, tB = map(c -> uppercase(value(c)), flags)
    A, d, B = arrays
    fs = (ChainFactor(tA, :plain, A), ChainFactor('N', :diag, d), ChainFactor(tB, :plain, B))
    return ((:alpha, fs),), Region(true, false, false)
end
function weighted_chains(herm::Bool, flags, arrays)
    u, t = map(c -> uppercase(value(c)), flags)
    A, d = arrays
    tt = herm ? 'C' : 'T'
    D = ChainFactor('N', :diag, d)
    fs = t == 'N' ? (ChainFactor('N', :plain, A), D, ChainFactor(tt, :plain, A)) :
         (ChainFactor(tt, :plain, A), D, ChainFactor('N', :plain, A))
    return ((:alpha, fs),), Region(false, u == 'L', herm)
end
triple_chains(::typeof(IB.syrkw!), flags, arrays) = weighted_chains(false, flags, arrays)
triple_chains(::typeof(IB.herkw!), flags, arrays) = weighted_chains(true, flags, arrays)
function congruence_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    fs = t == 'N' ? (ChainFactor('N', :plain, U), Â, ChainFactor(tt, :plain, U)) :
         (ChainFactor(tt, :plain, U), Â, ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sycong!), flags, arrays) = congruence_chains(false, flags, arrays)
triple_chains(::typeof(IB.hecong!), flags, arrays) = congruence_chains(true, flags, arrays)
function paired_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U, V = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    P(x) = ChainFactor('N', :plain, x)
    Q(x) = ChainFactor(tt, :plain, x)
    c1, c2 = t == 'N' ? ((P(V), Â, Q(U)), (P(U), Â, Q(V))) : ((Q(V), Â, P(U)), (Q(U), Â, P(V)))
    return ((:alpha, c1), (herm ? :conj : :alpha, c2)), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sy2cong!), flags, arrays) = paired_chains(false, flags, arrays)
triple_chains(::typeof(IB.he2cong!), flags, arrays) = paired_chains(true, flags, arrays)
function triple_chains(::typeof(IB.pocong!), flags, arrays)
    uC, uF = map(c -> uppercase(value(c)), flags)
    F, U = arrays
    lower = uF == 'L'
    # Uᴴ A⁻¹ U with A⁻¹ = F⁻ᴴ F⁻¹ ('L') or F⁻¹ F⁻ᴴ ('U').
    i1, i2 = lower ? ('C', 'N') : ('N', 'C')
    fs = (ChainFactor('C', :plain, U), ChainFactor(i1, :invtri, F, lower),
          ChainFactor(i2, :invtri, F, lower), ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', true)
end

for (f, nflags, narrays) in ((:gemm3!, 3, 3), (:gemmw!, 2, 3), (:syrkw!, 2, 2),
                             (:herkw!, 2, 2), (:sycong!, 3, 2), (:hecong!, 3, 2),
                             (:sy2cong!, 3, 3), (:he2cong!, 3, 3), (:pocong!, 2, 2))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     args::Annotation...)
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, region = triple_chains(IB.$f, flags, arrays)
            triple_tangent!(region, chains, α, β, C, precision_algorithm(args))
            primal_call(() -> IB.$f(map(value, args)...))
            return forward_return(config, C)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, args::Annotation...)
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, _ = triple_chains(IB.$f, flags, arrays)
            active = C isa Duplicated
            vals = active ? chain_values(IB.widened(precision_algorithm(args), chain_type(chains, C)), chains) : nothing
            Cold = active && β isa Active ? copy(C.val) : nothing
            IB.$f(map(value, args)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && active ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (vals, Cold))
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, tape,
                                     args::Annotation...)
            vals, Cold = tape
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, region = triple_chains(IB.$f, flags, arrays)
            dα, dβ = triple_cotangents!(region, chains, vals, Cold, α, β, C, precision_algorithm(args))
            return ntuple(i -> i == $nflags + 1 ? dα : i == $nflags + 2 + $narrays ? dβ : nothing,
                          Val(length(args)))
        end
    end
end

# sygst! and hegst!: the triangle of A becomes the congruence of the matrix
# of its triangle by the factor in B, with no scalars.
function reduction_chains(herm::Bool, itype::Int, u::Char, A, B)
    lower = u == 'L'
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, lower)
    if itype == 1
        # inv(L) A inv(L)ᴴ or inv(U)ᴴ A inv(U).
        fs = lower ? (ChainFactor('N', :invtri, B, true), Â, ChainFactor(tt, :invtri, B, true)) :
             (ChainFactor(tt, :invtri, B, false), Â, ChainFactor('N', :invtri, B, false))
    else
        # Lᴴ A L or U A Uᴴ.
        fs = lower ? (ChainFactor(tt, :tri, B, true), Â, ChainFactor('N', :tri, B, true)) :
             (ChainFactor('N', :tri, B, false), Â, ChainFactor(tt, :tri, B, false))
    end
    return ((:alpha, fs),), Region(false, lower, herm)
end

for (f, herm) in ((:sygst!, false), (:hegst!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, ::Const{typeof(IB.$f)}, ::Type,
                                     itype::Const{<:Integer}, uplo::Const{<:AbstractChar},
                                     A::Annotation{<:AbstractMatrix}, B, rest::Annotation...)
            u = uppercase(uplo.val)
            chains, region = reduction_chains($herm, Int(itype.val), u, A, B)
            dA = nothing
            if A isa Duplicated
                T = IB.widened(precision_algorithm(rest), chain_type(chains, A))
                vals = chain_values(T, chains)
                dA = chain_tangent(T, vals[1], chains[1][2])
            end
            primal_call() do
                IB.$f(itype.val, uplo.val, A.val, value(B), map(value, rest)...)
            end
            dA === nothing || store_region!(A.dval, region, dA)
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)},
                                              ::Type, itype::Const{<:Integer},
                                              uplo::Const{<:AbstractChar},
                                              A::Annotation{<:AbstractMatrix}, B,
                                              rest::Annotation...)
            u = uppercase(uplo.val)
            chains, _ = reduction_chains($herm, Int(itype.val), u, A, B)
            vals = A isa Duplicated ? chain_values(IB.widened(precision_algorithm(rest), chain_type(chains, A)), chains) : nothing
            IB.$f(itype.val, uplo.val, A.val, value(B), map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Duplicated ? A.dval : nothing
            return AugmentedReturn(primal, shadow, vals)
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, ::Const{typeof(IB.$f)}, dret, vals,
                                     itype::Const{<:Integer}, uplo::Const{<:AbstractChar},
                                     A::Annotation{<:AbstractMatrix}, B, rest::Annotation...)
            if A isa Duplicated
                u = uppercase(uplo.val)
                chains, region = reduction_chains($herm, Int(itype.val), u, A, B)
                T = IB.widened(precision_algorithm(rest), chain_type(chains, A))
                Ḡ = region_matrix(T, region, A.dval)
                # The triangle of A was overwritten: its cotangent before the
                # call is that through the factor of A alone.
                n = size(A.dval, 1)
                for j in 1:n, i in triangle_rows(region.lower, j, n)
                    A.dval[i, j] = zero(eltype(A.dval))
                end
                chain_pullback!(vals[1], chains[1][2], Ḡ)
            end
            return (nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end


# ---- the wrapper forms ----

# The wrapper forms of gemm!, gemv!, trsv!, trmv!, trsm! and trmm! take
# the rules of their flag forms: the flags come from the wrappers of the
# values, the arrays are the parents of the value and of the shadow, and a
# reverse pass maps the overwritten arguments to the positions of the flag
# form and drops the cotangents of the flags.
op_char(::IB.NoTrans) = 'N'
op_char(::IB.Trans) = 'T'
op_char(::IB.ConjTrans) = 'C'

unwrap_with(f, a::Const) = Const(f(a.val))
unwrap_with(f, a::Duplicated) = Duplicated(f(a.val), f(a.dval))
op_flag_of(a::Annotation) = Const(op_char(first(IB.unwrap_op(a.val))))
op_parent(a::Annotation) = unwrap_with(M -> last(IB.unwrap_op(M)), a)
function triangle_flags(a::Annotation)
    upper, f, unit, _ = IB.unwrap_triangle(a.val)
    return (Const(upper ? 'U' : 'L'), Const(op_char(f)), Const(unit ? 'U' : 'N'))
end
triangle_parent(a::Annotation) = unwrap_with(M -> last(IB.unwrap_triangle(M)), a)

# The configuration of the flag form, with `k` arguments not overwritten
# inserted after the argument `after` of the wrapper form (the function is
# argument 1 of the tuple).
function flag_config(::RevConfig{P,S,W,O,R,Z}, after::Int, k::Int) where {P,S,W,O,R,Z}
    ow = (O[1:after]..., ntuple(_ -> false, k)..., O[(after + 1):end]...)
    return RevConfig{P,S,W,ow,R,Z}()
end
# The cotangents of the wrapper form from those of the flag form.
drop_flags(r::Tuple, after::Int, k::Int) = (r[1:(after - 1)]..., r[(after + k):end]...)

function EnzymeRules.forward(config::FwdConfigWidth{1}, f::Const{typeof(IB.gemm!)}, RT::Type,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix},
                             opB::Annotation{<:AbstractMatrix}, β::Annotation{<:Number},
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    return EnzymeRules.forward(config, f, RT, op_flag_of(opA), op_flag_of(opB), α,
                               op_parent(opA), op_parent(opB), β, C, rest...)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, f::Const{typeof(IB.gemm!)},
                                      RT::Type, α::Annotation{<:Number},
                                      opA::Annotation{<:AbstractMatrix},
                                      opB::Annotation{<:AbstractMatrix},
                                      β::Annotation{<:Number},
                                      C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    return EnzymeRules.augmented_primal(flag_config(config, 1, 2), f, RT, op_flag_of(opA),
                                        op_flag_of(opB), α, op_parent(opA), op_parent(opB),
                                        β, C, rest...)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, f::Const{typeof(IB.gemm!)}, dret, tape,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix},
                             opB::Annotation{<:AbstractMatrix}, β::Annotation{<:Number},
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    r = EnzymeRules.reverse(flag_config(config, 1, 2), f, dret, tape, op_flag_of(opA),
                            op_flag_of(opB), α, op_parent(opA), op_parent(opB), β, C, rest...)
    return drop_flags(r, 1, 2)
end

function EnzymeRules.forward(config::FwdConfigWidth{1}, f::Const{typeof(IB.gemv!)}, RT::Type,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix}, x,
                             β::Annotation{<:Number}, y::Annotation{<:AbstractVector},
                             rest::Annotation...)
    return EnzymeRules.forward(config, f, RT, op_flag_of(opA), α, op_parent(opA), x, β, y,
                               rest...)
end
function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, f::Const{typeof(IB.gemv!)},
                                      RT::Type, α::Annotation{<:Number},
                                      opA::Annotation{<:AbstractMatrix}, x,
                                      β::Annotation{<:Number},
                                      y::Annotation{<:AbstractVector}, rest::Annotation...)
    return EnzymeRules.augmented_primal(flag_config(config, 1, 1), f, RT, op_flag_of(opA), α,
                                        op_parent(opA), x, β, y, rest...)
end
function EnzymeRules.reverse(config::RevConfigWidth{1}, f::Const{typeof(IB.gemv!)}, dret, tape,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix}, x,
                             β::Annotation{<:Number}, y::Annotation{<:AbstractVector},
                             rest::Annotation...)
    r = EnzymeRules.reverse(flag_config(config, 1, 1), f, dret, tape, op_flag_of(opA), α,
                            op_parent(opA), x, β, y, rest...)
    return drop_flags(r, 1, 1)
end

for g in (:trsv!, :trmv!)
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, f::Const{typeof(IB.$g)}, RT::Type,
                                     A::Annotation{<:IB.TriangularOperand},
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            return EnzymeRules.forward(config, f, RT, triangle_flags(A)..., triangle_parent(A),
                                       x, rest...)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, f::Const{typeof(IB.$g)},
                                              RT::Type, A::Annotation{<:IB.TriangularOperand},
                                              x::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            return EnzymeRules.augmented_primal(flag_config(config, 1, 3), f, RT,
                                                triangle_flags(A)..., triangle_parent(A), x,
                                                rest...)
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, f::Const{typeof(IB.$g)}, dret, tape,
                                     A::Annotation{<:IB.TriangularOperand},
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            r = EnzymeRules.reverse(flag_config(config, 1, 3), f, dret, tape,
                                    triangle_flags(A)..., triangle_parent(A), x, rest...)
            return drop_flags(r, 1, 3)
        end
    end
end

for g in (:trsm!, :trmm!)
    @eval begin
        function EnzymeRules.forward(config::FwdConfigWidth{1}, f::Const{typeof(IB.$g)}, RT::Type,
                                     side::Const{<:AbstractChar}, α::Annotation{<:Number},
                                     A::Annotation{<:IB.TriangularOperand},
                                     B::Annotation{<:AbstractMatrix}, rest::Annotation...)
            return EnzymeRules.forward(config, f, RT, side, triangle_flags(A)..., α,
                                       triangle_parent(A), B, rest...)
        end
        function EnzymeRules.augmented_primal(config::RevConfigWidth{1}, f::Const{typeof(IB.$g)},
                                              RT::Type, side::Const{<:AbstractChar},
                                              α::Annotation{<:Number},
                                              A::Annotation{<:IB.TriangularOperand},
                                              B::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            return EnzymeRules.augmented_primal(flag_config(config, 2, 3), f, RT, side,
                                                triangle_flags(A)..., α, triangle_parent(A), B,
                                                rest...)
        end
        function EnzymeRules.reverse(config::RevConfigWidth{1}, f::Const{typeof(IB.$g)}, dret, tape,
                                     side::Const{<:AbstractChar}, α::Annotation{<:Number},
                                     A::Annotation{<:IB.TriangularOperand},
                                     B::Annotation{<:AbstractMatrix}, rest::Annotation...)
            r = EnzymeRules.reverse(flag_config(config, 2, 3), f, dret, tape, side,
                                    triangle_flags(A)..., α, triangle_parent(A), B, rest...)
            return drop_flags(r, 2, 3)
        end
    end
end


# ---- widths above one ----

# A call with several directions, BatchDuplicated arrays and a width above
# one, runs the rules of width one (the methods below take untyped
# arguments, so that every rule of width one is more specific) and calls
# the kernel once:
# - forward, the rule of width one per direction: the first direction runs
#   the primal call; before each other direction the arrays of the call are
#   restored, so that the rule reads the inputs of the call, and its primal
#   call (`primal_call`) copies the arrays that the first direction left
#   and returns its result instead of running the kernel again;
# - reverse, the augmented primal of width one once, whose tape depends on
#   which arguments are active, the same for every direction, and the
#   reverse rule of width one per direction with that tape.
# The shadows of the directions form the batch. On a Xeon W-2145, gemm! of
# order 256 at width 4 takes 7.2 ms forward and 5.8 ms reverse, where four
# calls of width one take 7.7 and 7.5 ms; the arrays that the call writes
# are copied twice per direction after the first.
single_annotation(a::BatchDuplicated, k::Int) = Duplicated(a.val, a.dval[k])
single_annotation(a::BatchDuplicatedNoNeed, k::Int) = DuplicatedNoNeed(a.val, a.dval[k])
single_annotation(a::Annotation, ::Int) = a
single_return(::Type{<:BatchDuplicated{T}}) where {T} = Duplicated{T}
single_return(::Type{<:BatchDuplicatedNoNeed{T}}) where {T} = DuplicatedNoNeed{T}
single_return(RT::Type) = RT
# The cotangent of an active result: one Active per direction.
single_dret(dret::Tuple, k::Int) = dret[k]
single_dret(dret, ::Int) = dret
single_config(::FwdConfig{P,S,W,R,Z}) where {P,S,W,R,Z} = FwdConfig{P,S,1,R,Z}()
single_config(::RevConfig{P,S,W,O,R,Z}) where {P,S,W,O,R,Z} = RevConfig{P,S,1,O,R,Z}()
array_snapshot(args) = map(a -> value(a) isa AbstractArray ? copy(value(a)) : nothing, args)
function restore_arrays!(args, snapshot)
    foreach((a, c) -> c === nothing || copyto!(value(a), c), args, snapshot)
    return nothing
end

# The primal call of a forward rule: the kernel call `f`, or, for a
# direction after the first of a call of several directions, the arrays
# and the result that the first left (`batch_forward`). The record lives in
# a scoped value of the task, which the batch sets around each direction.
mutable struct PrimalRecord
    replay::Bool
    args::Any
    before::Any
    after::Any
    result::Any
end
const PRIMAL = Base.ScopedValues.ScopedValue{Union{PrimalRecord,Nothing}}(nothing)
# The result keeps the inferred type of the call, which the rules return.
function primal_call(f::F) where {F}
    rec = PRIMAL[]
    rec === nothing && return f()
    R = Base.promote_op(f)
    if rec.replay
        restore_arrays!(rec.args, rec.after)
        return rec.result::R
    end
    r = f()
    rec.result = r
    rec.after = array_snapshot(rec.args)
    return r
end
# The snapshot `after` with `nothing` for every array that the call left as
# `before` held it, so that only the arrays the call wrote are restored.
written(before, after) = map((b, a) -> b !== nothing && isequal(a, b) ? nothing : a, before,
                             after)

function batch_forward(config::FwdConfig, f, RT, args)
    n = width(config)
    c1, RT1 = single_config(config), single_return(RT)
    rec = PrimalRecord(false, args, array_snapshot(args), nothing, nothing)
    rs = ntuple(Val(n)) do k
        if k == 2
            # Only the arrays that the call wrote change between directions.
            rec.after = written(rec.before, rec.after)
            rec.before = map((b, a) -> a === nothing ? nothing : b, rec.before, rec.after)
        end
        if k > 1
            restore_arrays!(args, rec.before)
            rec.replay = true
        end
        Base.ScopedValues.with(PRIMAL => rec) do
            EnzymeRules.forward(c1, f, RT1, map(a -> single_annotation(a, k), args)...)
        end
    end
    if needs_shadow(config)
        needs_primal(config) && return BatchDuplicated(rs[n].val, map(r -> r.dval, rs))
        return rs
    end
    return needs_primal(config) ? rs[n] : nothing
end
# The shadow of direction k that corresponds to the shadow `s` of the first
# direction: the shadow of the same argument, element by element in a tuple,
# and `s` itself where it is not a shadow, as the status of a factorization.
function direction_shadow(s, args1, args, k::Int)
    s === nothing && return nothing
    s isa Tuple && return map(x -> direction_shadow(x, args1, args, k), s)
    for (a1, a) in zip(args1, args)
        a1 isa Union{Duplicated,DuplicatedNoNeed} && s === a1.dval &&
            return single_annotation(a, k).dval
    end
    return s
end
function batch_augmented(config::RevConfig, f, RT, args)
    n = width(config)
    c1, RT1 = single_config(config), single_return(RT)
    args1 = map(a -> single_annotation(a, 1), args)
    aug = EnzymeRules.augmented_primal(c1, f, RT1, args1...)
    # The shadows of the directions have the type of that of the first.
    S = typeof(aug.shadow)
    shadow = needs_shadow(config) ?
             ntuple(k -> direction_shadow(aug.shadow, args1, args, k)::S, Val(n)) : nothing
    return AugmentedReturn(needs_primal(config) ? aug.primal : nothing, shadow, aug.tape)
end
function batch_reverse(config::RevConfig, f, dret, tape, args)
    n = width(config)
    c1 = single_config(config)
    rs = ntuple(Val(n)) do k
        EnzymeRules.reverse(c1, f, single_dret(dret, k), tape,
                            map(a -> single_annotation(a, k), args)...)
    end
    # An Active argument takes the tuple of its cotangents of the directions.
    return ntuple(i -> rs[1][i] === nothing ? nothing : map(r -> r[i], rs), length(args))
end

for g in (:dot, :dotc, :dotu, :nrm2, :asum, :axpy!, :axpby!, :axpy_dot!, :scal!, :copy!,
          :swap!, :fill!, :rot!, :gemv!, :symv!, :hemv!, :ger!, :geru!, :gerc!, :syr!, :her!,
          :syr2!, :her2!, :trsv!, :trmv!, :gemv_batch!, :ger_batch!, :gerc_batch!,
          :trsv_batch!, :nrm2_batch!, :gemm!, :gemmt!, :symm!, :hemm!, :syrk!, :herk!,
          :syr2k!, :her2k!, :trsm!, :trmm!, :gemm3!, :gemmw!, :syrkw!, :herkw!, :sycong!,
          :hecong!, :sy2cong!, :he2cong!, :pocong!, :sygst!, :hegst!, :potrf!, :potrs!,
          :getrf!, :getrs!, :trtri!, :potri!, :geqrf!)
    @eval begin
        function EnzymeRules.forward(config::FwdConfig, f::Const{typeof(IB.$g)}, RT::Type,
                                     args...)
            width(config) == 1 && throw_no_rule($(QuoteNode(g)))
            return batch_forward(config, f, RT, args)
        end
        function EnzymeRules.augmented_primal(config::RevConfig, f::Const{typeof(IB.$g)},
                                              RT::Type, args...)
            width(config) == 1 && throw_no_rule($(QuoteNode(g)))
            return batch_augmented(config, f, RT, args)
        end
        function EnzymeRules.reverse(config::RevConfig, f::Const{typeof(IB.$g)}, dret, tape,
                                     args...)
            width(config) == 1 && throw_no_rule($(QuoteNode(g)))
            return batch_reverse(config, f, dret, tape, args)
        end
    end
end

end
