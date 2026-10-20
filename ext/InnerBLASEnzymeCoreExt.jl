# Enzyme rules for gemm!, symm!, hemm!, syrk!, herk!, trsm! and trmm!
# (implementation plan, section 4.3): the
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

end
