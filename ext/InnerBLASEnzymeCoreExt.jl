# Enzyme rules for gemm!, symm!, hemm!, syrk!, herk!, trsm!, trmm!, potrf!,
# potrs!, getrf!, getrs!, trtri! and potri! (implementation plan, section
# 4.3): the
# forward rules compute the tangents with the kernels, and the reverse rules
# the cotangents with the pullback kernels, so Enzyme never differentiates
# the vectorized code. The rules take the flag forms with the scalars Const,
# Active (reverse) or Duplicated (forward) and the arrays Const or
# Duplicated, for a width of one. They allocate their workspaces and the
# copies of the inputs that the call overwrites or that a later write may
# overwrite before the reverse pass; that memory belongs to the rules, above
# the kernels.

module InnerBLASEnzymeCoreExt

using InnerBLAS
using EnzymeCore
using EnzymeCore: Annotation, Const, Active, Duplicated
using EnzymeCore.EnzymeRules: EnzymeRules, FwdConfig, RevConfig, AugmentedReturn,
                              needs_primal, needs_shadow, overwritten, width

const IB = InnerBLAS

# The algorithm of a call: the last argument when it is one, and the
# default otherwise; the derivative kernels run with it.
derivative_algorithm(default, rest::Tuple{}) = default
derivative_algorithm(default, rest::Tuple) =
    last(rest).val isa IB.Algorithm ? last(rest).val : default

@noinline throw_width(f::Symbol) =
    throw(ArgumentError("InnerBLAS: the Enzyme rules of $f take a width of one"))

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
# The cotangent of a scalar of the type of `x`: the real part for a real one.
scalar_cotangent(x::Real, g::Number) = oftype(x, real(g))
scalar_cotangent(x::Complex, g::Number) = oftype(x, g)
inner(P::AbstractArray, Q::AbstractArray) = IB.dotc(vec(collect(P)), vec(collect(Q)))

# ---- gemm! ----

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.gemm!)}, ::Type,
                             tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:gemm!)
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
        β isa Duplicated && (dC .+= β.dval .* Cold)
    end
    IB.gemm!(a, b, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    return forward_return(config, C)
end

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.gemm!)}, ::Type,
                                      tA::Const{<:AbstractChar}, tB::Const{<:AbstractChar},
                                      α, A, B, β, C::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    width(config) == 1 || throw_width(:gemm!)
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

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.gemm!)}, dret, tape,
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
    m, n = size(C̄)
    k = size(Av, a == 'N' || a == 'n' ? 2 : 1)
    if α isa Active
        P = IB.gemm!(a, b, one(real(T)), Av, Bv, zero(real(T)), zeros(T, m, n), alg)
        dα = scalar_cotangent(α.val, inner(P, C̄))
    end
    β isa Active && (dβ = scalar_cotangent(β.val, inner(Cold, C̄)))
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    A isa Duplicated &&
        IB.gemm_pullback_a!(a, b, value(α), Bv, C̄, one(real(T)), A.dval, ws, alg)
    B isa Duplicated &&
        IB.gemm_pullback_b!(a, b, value(α), Av, C̄, one(real(T)), B.dval, ws, alg)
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

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.trsm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:trsm!)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    Bold = B isa Duplicated && α isa Duplicated ? copy(B.val) : nothing
    IB.trsm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...)
    if B isa Duplicated
        # dX = M⁻¹ (α dB + dα B - dM X) (left) or (α dB + dα B - X dM) M⁻¹
        # (right), with X the solution now in B.
        X, dX = B.val, B.dval
        T = IB.compute_type(IB.Reference(), value(A), X)
        scale_matrix!(T, convert(T, value(α)), dX)
        α isa Duplicated && (dX .+= α.dval .* Bold)
        if A isa Duplicated
            lower = uplo.val == 'L' || uplo.val == 'l'
            unit = d == 'U' || d == 'u'
            W = IB.trmm!(s, u, t, 'N', one(real(T)), triangle_copy(A.dval, lower, unit),
                         copyto!(similar(X, T), X))
            dX .-= W
        end
        IB.trsm!(s, u, t, d, one(real(T)), value(A), dX)
    end
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.trsm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:trsm!)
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

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.trsm!)}, dret, tape,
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
    alg isa IB.Sided && (alg = IB.default_algorithm(IB.gemm!, Av, X, X̄))
    T = IB.compute_type(IB.Reference(), Av, X, X̄)
    m, n = size(X̄)
    if α isa Active
        # The solution with α = 1, from the B before the call.
        Z = IB.trsm!(s, u, t, d, one(real(T)), Av, copyto!(similar(Bold, T), Bold))
        dα = scalar_cotangent(α.val, inner(Z, X̄))
    end
    k = s == 'L' || s == 'l' ? m : n
    ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, s, m, n, alg))
    Ā = A isa Duplicated ? A.dval : zeros(T, k, k)
    IB.trsm_pullback!(s, u, t, d, value(α), Av, X, X̄, one(real(T)), Ā, ws, alg)
    return (nothing, nothing, nothing, nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
end

# ---- trmm! ----

# The cotangent of B of trmm!, X̄ = conj(α) op(A)ᴴ X̄, the second step of
# trmm_pullback!, for a constant A.
function trmm_cotangent_b!(::Type{T}, s, u, t, d, α, A, X̄) where {T}
    tconj = T <: Complex && (t == 'T' || t == 't')
    tconj && (X̄ .= conj.(X̄))
    IB.trmm!(s, u, tconj || !(t == 'N' || t == 'n') ? 'N' : 'C', d, one(real(T)), A, X̄)
    tconj && (X̄ .= conj.(X̄))
    IB.exact_one(α) || scale_matrix!(T, conj(convert(T, α)), X̄)
    return X̄
end

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.trmm!)}, ::Type,
                             side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                             tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar}, α, A,
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:trmm!)
    s, u, t, d = side.val, uplo.val, tA.val, diag.val
    Bold = B isa Duplicated && (A isa Duplicated || α isa Duplicated) ? copy(B.val) : nothing
    if B isa Duplicated
        # dX = α M dB + α dM B + dα M B, with the B before the call.
        dX = B.dval
        T = IB.compute_type(IB.Reference(), value(A), B.val)
        IB.trmm!(s, u, t, d, value(α), value(A), dX)
        if A isa Duplicated
            lower = u == 'L' || u == 'l'
            unit = d == 'U' || d == 'u'
            dX .+= IB.trmm!(s, u, t, 'N', value(α), triangle_copy(A.dval, lower, unit),
                            copyto!(similar(Bold, T), Bold))
        end
        α isa Duplicated &&
            (dX .+= IB.trmm!(s, u, t, d, α.dval, value(A), copyto!(similar(Bold, T), Bold)))
    end
    IB.trmm!(s, u, t, d, value(α), value(A), B.val, map(value, rest)...)
    return forward_return(config, B)
end

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.trmm!)}, ::Type,
                                      side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                      tA::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      α, A, B::Annotation{<:AbstractMatrix},
                                      rest::Annotation...)
    width(config) == 1 || throw_width(:trmm!)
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

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.trmm!)}, dret, tape,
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
    T = IB.compute_type(IB.Reference(), Av, X̄)
    m, n = size(X̄)
    if α isa Active
        P = IB.trmm!(s, u, t, d, one(real(T)), Av, copyto!(similar(Bold, T), Bold))
        dα = scalar_cotangent(α.val, inner(P, X̄))
    end
    if A isa Duplicated
        alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, Av, Bold, X̄), rest)
        alg isa IB.Vectorized && (alg = IB.default_algorithm(IB.gemm!, Av, Bold, X̄))
        ws = zeros(UInt8, IB.trmm_pullback_workspace_size(T, s, m, n, alg))
        IB.trmm_pullback!(s, u, t, d, value(α), Av, Bold, X̄, one(real(T)), A.dval, ws, alg)
    else
        trmm_cotangent_b!(T, s, u, t, d, value(α), Av, X̄)
    end
    return (nothing, nothing, nothing, nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
end

# ---- symm! and hemm! ----

for (f, fa, fb) in ((:symm!, :symm_pullback_a!, :symm_pullback_b!),
                    (:hemm!, :hemm_pullback_a!, :hemm_pullback_b!))
    @eval begin
        function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.$f)}, ::Type,
                                     side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            width(config) == 1 || throw_width($(QuoteNode(f)))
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
                β isa Duplicated && (dC .+= β.dval .* Cold)
            end
            IB.$f(sd, u, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.$f)},
                                              ::Type, side::Const{<:AbstractChar},
                                              uplo::Const{<:AbstractChar}, α, A, B, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            width(config) == 1 || throw_width($(QuoteNode(f)))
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

        function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.$f)}, dret, tape,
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
            m, n = size(C̄)
            if α isa Active
                P = IB.$f(sd, u, one(real(T)), Av, Bv, zero(real(T)), zeros(T, m, n), alg)
                dα = scalar_cotangent(α.val, inner(P, C̄))
            end
            β isa Active && (dβ = scalar_cotangent(β.val, inner(Cold, C̄)))
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, sd, m, n, alg))
            A isa Duplicated &&
                IB.$fa(sd, u, value(α), Bv, C̄, one(real(T)), A.dval, ws, alg)
            B isa Duplicated &&
                IB.$fb(sd, u, value(α), Av, C̄, one(real(T)), B.dval, ws, alg)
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
function triangle_inner(P, Q, lower::Bool, herm::Bool)
    n = size(Q, 1)
    t = zero(promote_type(eltype(P), eltype(Q)))
    for j in 1:n, i in triangle_rows(lower, j, n)
        t += herm && i == j ? real(P[i, i]) * real(Q[i, i]) : conj(P[i, j]) * Q[i, j]
    end
    return t
end

for (f, f2, fp, herm) in ((:syrk!, :syr2k!, :syrk_pullback!, false),
                          (:herk!, :her2k!, :herk_pullback!, true))
    @eval begin
        function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            width(config) == 1 || throw_width($(QuoteNode(f)))
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(A),
                                                            C.val), rest)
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
                    for j in 1:n, i in triangle_rows(lower, j, n)
                        c = $herm && i == j ? real(Cold[i, i]) : Cold[i, j]
                        dC[i, j] += β.dval * c
                    end
                end
            end
            IB.$f(u, t, value(α), value(A), value(β), C.val, map(value, rest)...)
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar}, α, A, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            width(config) == 1 || throw_width($(QuoteNode(f)))
            ow = overwritten(config)
            keepA = ow[5] && (active_array(A) || α isa Active) ? copy(value(A)) : nothing
            Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
            IB.$f(uplo.val, trans.val, value(α), value(A), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, Cold))
        end

        function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.$f)}, dret, tape,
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
            T = IB.compute_type(alg, Av, C.val)
            n = size(C̄, 1)
            k = t == 'N' || t == 'n' ? size(Av, 2) : size(Av, 1)
            if α isa Active
                P = IB.$f(u, t, one(real(T)), Av, zero(real(T)), zeros(T, n, n), alg)
                dα = scalar_cotangent(α.val, triangle_inner(P, C̄, lower, hc))
            end
            β isa Active && (dβ = scalar_cotangent(β.val, triangle_inner(Cold, C̄, lower, hc)))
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

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.potrf!)}, ::Type,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    width(config) == 1 || throw_width(:potrf!)
    u = uplo.val
    lower = is_lower(u)
    _, info = IB.potrf!(u, A.val, map(value, rest)...)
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

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.potrf!)}, ::Type,
                                      uplo::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:potrf!)
    _, info = IB.potrf!(uplo.val, A.val, map(value, rest)...)
    keepF = overwritten(config)[3] && A isa Duplicated ? copy(A.val) : nothing
    return augmented_factor_return(config, A, (info,), keepF)
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.potrf!)}, dret, keepF,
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

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.potrs!)}, ::Type,
                             uplo::Const{<:AbstractChar}, F, B::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    width(config) == 1 || throw_width(:potrs!)
    u = uplo.val
    lower = is_lower(u)
    IB.potrs!(u, value(F), B.val, map(value, rest)...)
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

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.potrs!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, F,
                                      B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:potrs!)
    ow = overwritten(config)
    keepF = ow[3] && B isa Duplicated ? copy(value(F)) : nothing
    IB.potrs!(uplo.val, value(F), B.val, map(value, rest)...)
    keepX = ow[4] && F isa Duplicated && B isa Duplicated ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepF, keepX))
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.potrs!)}, dret, tape,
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

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.trtri!)}, ::Type,
                             uplo::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                             A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:trtri!)
    u, d = uplo.val, diag.val
    lower, unit = is_lower(u), d == 'U' || d == 'u'
    _, info = IB.trtri!(u, d, A.val, map(value, rest)...)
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

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.trtri!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, diag::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:trtri!)
    _, info = IB.trtri!(uplo.val, diag.val, A.val, map(value, rest)...)
    keepX = overwritten(config)[4] && A isa Duplicated ? copy(A.val) : nothing
    return augmented_factor_return(config, A, (info,), keepX)
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.trtri!)}, dret, keepX,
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

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.potri!)}, ::Type,
                             uplo::Const{<:AbstractChar}, A::Annotation{<:AbstractMatrix},
                             rest::Annotation...)
    width(config) == 1 || throw_width(:potri!)
    u = uplo.val
    lower = is_lower(u)
    F = A isa Duplicated ? triangle_copy(A.val, lower, false) : nothing
    _, info = IB.potri!(u, A.val, map(value, rest)...)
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

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.potri!)}, ::Type,
                                      uplo::Const{<:AbstractChar},
                                      A::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:potri!)
    # The factor before the call, which potri! overwrites with the inverse.
    keepF = A isa Duplicated ? copy(A.val) : nothing
    _, info = IB.potri!(uplo.val, A.val, map(value, rest)...)
    return augmented_factor_return(config, A, (info,), keepF)
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.potri!)}, dret, keepF,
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
@noinline throw_square_getrf() =
    throw(ArgumentError("InnerBLAS: the Enzyme rules of getrf! take a square matrix"))

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.getrf!)}, ::Type,
                             A::Annotation{<:AbstractMatrix}, ipiv::Annotation{<:AbstractVector},
                             rest::Annotation...)
    width(config) == 1 || throw_width(:getrf!)
    size(A.val, 1) == size(A.val, 2) || throw_square_getrf()
    _, _, info = IB.getrf!(A.val, ipiv.val, map(value, rest)...)
    if A isa Duplicated
        # Z = L⁻¹ P dA U⁻¹; dL = L tril₋(Z) and dU = triu(Z) U in the layout of
        # the factors.
        F, p = A.val, ipiv.val
        T = eltype(F)
        o = one(real(T))
        Z = swap_rows!(copy(A.dval), p, true)
        IB.trsm!('L', 'L', 'N', 'U', o, F, Z)
        IB.trsm!('R', 'U', 'N', 'N', o, F, Z)
        n = size(Z, 1)
        dL = [i > j ? Z[i, j] : zero(T) for i in 1:n, j in 1:n]
        dU = [i <= j ? Z[i, j] : zero(T) for i in 1:n, j in 1:n]
        IB.trmm!('L', 'L', 'N', 'U', o, F, dL)
        IB.trmm!('R', 'U', 'N', 'N', o, F, dU)
        A.dval .= ifelse.([i > j for i in 1:n, j in 1:n], dL, dU)
    end
    return factor_return(config, A, (ipiv.val, info))
end

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.getrf!)}, ::Type,
                                      A::Annotation{<:AbstractMatrix},
                                      ipiv::Annotation{<:AbstractVector}, rest::Annotation...)
    width(config) == 1 || throw_width(:getrf!)
    size(A.val, 1) == size(A.val, 2) || throw_square_getrf()
    _, _, info = IB.getrf!(A.val, ipiv.val, map(value, rest)...)
    ow = overwritten(config)
    keepF = ow[2] && A isa Duplicated ? copy(A.val) : nothing
    keepP = A isa Duplicated ? copy(ipiv.val) : nothing
    return augmented_factor_return(config, A, (ipiv.val, info), (keepF, keepP))
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.getrf!)}, dret, tape,
                             A::Annotation{<:AbstractMatrix}, ipiv::Annotation{<:AbstractVector},
                             rest::Annotation...)
    keepF, keepP = tape
    if A isa Duplicated
        F = keepF === nothing ? A.val : keepF
        T = eltype(F)
        alg = IB.default_algorithm(IB.gemm!, T)
        ws = zeros(UInt8, IB.getrf_pullback_workspace_size(T, size(F, 1), alg))
        IB.getrf_pullback!(F, keepP, A.dval, ws, alg)
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::FwdConfig, ::Const{typeof(IB.getrs!)}, ::Type,
                             trans::Const{<:AbstractChar}, F, ipiv::Annotation{<:AbstractVector},
                             B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:getrs!)
    t = uppercase(trans.val)
    IB.getrs!(t, value(F), ipiv.val, B.val, map(value, rest)...)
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

function EnzymeRules.augmented_primal(config::RevConfig, ::Const{typeof(IB.getrs!)}, ::Type,
                                      trans::Const{<:AbstractChar}, F,
                                      ipiv::Annotation{<:AbstractVector},
                                      B::Annotation{<:AbstractMatrix}, rest::Annotation...)
    width(config) == 1 || throw_width(:getrs!)
    ow = overwritten(config)
    keepF = ow[3] && B isa Duplicated ? copy(value(F)) : nothing
    keepP = B isa Duplicated ? copy(ipiv.val) : nothing
    IB.getrs!(trans.val, value(F), ipiv.val, B.val, map(value, rest)...)
    keepX = ow[5] && F isa Duplicated && B isa Duplicated ? copy(B.val) : nothing
    primal = needs_primal(config) ? B.val : nothing
    shadow = needs_shadow(config) && B isa Duplicated ? B.dval : nothing
    return AugmentedReturn(primal, shadow, (keepF, keepP, keepX))
end

function EnzymeRules.reverse(config::RevConfig, ::Const{typeof(IB.getrs!)}, dret, tape,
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

end
