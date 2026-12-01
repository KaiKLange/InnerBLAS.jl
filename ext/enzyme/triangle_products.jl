# Triangle-product derivatives mask the unwritten triangle before applying dense pullbacks.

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
    return scale_triangle!(T, C̄, conj(β), lower, herm)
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

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.gemmt!)}, ::Type,
                             uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                             tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    u, a, b = uplo.val, tA.val, tB.val
    lower = is_lower(u)
    if C isa Dup
        precision = precision_algorithm(rest)
        Tc = IB.compute_type(precision, value(A), value(B), C.val)
        dC = tangent_buffer(precision, Tc, C.dval, value(β))
        Cold = β isa Dup ? copy(C.val) : nothing
        s = value(β)
        if A isa Dup
            IB.gemmt!(u, a, b, value(α), A.dval, value(B), s, dC, precision_policy(rest)...)
            s = one(s)
        end
        if B isa Dup
            IB.gemmt!(u, a, b, value(α), value(A), B.dval, s, dC, precision_policy(rest)...)
            s = one(s)
        end
        if α isa Dup
            IB.gemmt!(u, a, b, α.dval, value(A), value(B), s, dC, precision_policy(rest)...)
            s = one(s)
        end
        !(A isa Dup) && !(B isa Dup) && !(α isa Dup) && IB.gemmt!(u, a, b, zero(value(α)), value(A), value(B), s, dC, precision_policy(rest)...)
        if β isa Dup
            n = size(dC, 1)
            T = IB.compute_type(precision_algorithm(rest), value(A), value(B), C.val)
            for j in 1:n, i in triangle_rows(lower, j, n)
                dC[i, j] = convert(T, dC[i, j]) + convert(T, β.dval) * convert(T, Cold[i, j])
            end
        end
        dC === C.dval || store_triangle!(C.dval, dC, lower)
    end
    primal_call() do
        IB.gemmt!(u, a, b, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
    end
    return forward_return(config, C)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.gemmt!)}, ::Type,
                                      uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                                      tB::Const{<:AbstractChar}, α, A, B, β,
                                      C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[6] && (active_array(B) || α isa Active) ? copy(value(A)) : nothing
    keepB = ow[7] && (active_array(A) || α isa Active) ? copy(value(B)) : nothing
    Cold = β isa Active && C isa Dup ? copy(C.val) : nothing
    IB.gemmt!(uplo.val, tA.val, tB.val, value(α), value(A), value(B), value(β), C.val,
              map(value, rest)...)
    primal = needs_primal(config) ? C.val : nothing
    shadow = needs_shadow(config) && C isa Dup ? C.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.gemmt!)}, dret, tape,
                             uplo::Const{<:AbstractChar}, tA::Const{<:AbstractChar},
                             tB::Const{<:AbstractChar}, α, A, B, β,
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    keepA, keepB, Cold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Dup || return (nothing, nothing, nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    Bv = keepB === nothing ? value(B) : keepB
    u, a, b = uplo.val, tA.val, tB.val
    lower = is_lower(u)
    C̄ = C.dval
    T = IB.compute_type(precision_algorithm(rest), Av, Bv, C̄)
    Ct = triangle_cotangent(T, C̄, lower, false)
    # The default of the arrays, which is the reference for mixed storage.
    alg = isempty(precision_policy(rest)) ? IB.default_algorithm(IB.gemm!, Av, Bv, Ct) :
          precision_algorithm(rest)
    if α isa Active
        P = IB.gemm!(a, b, one(real(T)), Av, Bv, zero(real(T)), zeros(T, size(C̄)), precision_policy(rest)...)
        dα = scalar_cotangent(α.val, inner(P, Ct))
    end
    β isa Active && (dβ = scalar_cotangent(β.val, triangle_inner(Cold, C̄, lower, false, T)))
    m, n = size(Ct)
    k = a == 'N' || a == 'n' ? size(Av, 2) : size(Av, 1)
    ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, n, k, alg))
    A isa Dup &&
        pull_into!(Ā -> IB.gemm_pullback_a!(a, b, value(α), Bv, Ct, one(real(T)), Ā, ws, alg),
                   T, A.dval)
    B isa Dup &&
        pull_into!(B̄ -> IB.gemm_pullback_b!(a, b, value(α), Av, Ct, one(real(T)), B̄, ws, alg),
                   T, B.dval)
    scale_triangle_cotangent!(T, IB.product_scalar(:gemmt!, :β, T, value(β)), C̄, lower, false)
    return (nothing, nothing, nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

for (f, herm) in ((:syr2k!, false), (:her2k!, true))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            u, t = uplo.val, trans.val
            lower = is_lower(u)
            if C isa Dup
                alg = precision_algorithm(rest)
                T = IB.compute_type(alg, value(A), value(B), C.val)
                a = IB.product_scalar($(QuoteNode(f)), :α, T, value(α))
                s = IB.product_scalar($(QuoteNode(f)), :β, T, value(β))
                da = α isa Dup ? IB.product_scalar($(QuoteNode(f)), :α, T, α.dval) : zero(a)
                db = β isa Dup ? IB.product_scalar($(QuoteNode(f)), :β, T, β.dval) : zero(s)
                dC = tangent_buffer(alg, T, C.dval, s)
                if A isa Dup
                    IB.$f(u, t, a, A.dval, value(B), s, dC, precision_policy(rest)...)
                    s = one(s)
                end
                if B isa Dup
                    IB.$f(u, t, a, value(A), B.dval, s, dC, precision_policy(rest)...)
                    s = one(s)
                end
                if !IB.exact_zero(da) || !(A isa Dup || B isa Dup)
                    IB.$f(u, t, da, value(A), value(B), s, dC, precision_policy(rest)...)
                end
                if !IB.exact_zero(db)
                    n = size(dC, 1)
                    for j in 1:n, i in triangle_rows(lower, j, n)
                        if $herm && i == j
                            dC[i, i] = real(dC[i, i]) + db * convert(real(T), real(C.val[i, i]))
                        else
                            dC[i, j] += IB.scale(db, convert(T, C.val[i, j]))
                        end
                    end
                end
                dC === C.dval || store_triangle!(C.dval, dC, lower)
            end
            primal_call() do
                IB.$f(u, t, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar}, α, A, B, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] ? copy(value(A)) : nothing
            keepB = ow[6] ? copy(value(B)) : nothing
            Cold = β isa Active && C isa Dup ? copy(C.val) : nothing
            IB.$f(uplo.val, trans.val, value(α), value(A), value(B), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Dup ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, keepB, Cold))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, keepB, Cold = tape
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Dup || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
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
            if β isa Active
                g = triangle_inner(Cold, C̄, lower, hc, T)
                dβ = scalar_cotangent(β.val, $herm ? real(g) : g)
            end
            alg = isempty(precision_policy(rest)) ? IB.default_algorithm(IB.gemm!, Av, Bv, Ct) :
                  precision_algorithm(rest)
            rank_2k_cotangents!(f1, f2, αv, α₂, Av, Bv, Ct,
                                A isa Dup ? A.dval : nothing,
                                B isa Dup ? B.dval : nothing, alg)
            scale_triangle_cotangent!(T, IB.product_scalar($(QuoteNode(f)), :β, T, value(β)), C̄, lower, hc)
            return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                    map(_ -> nothing, rest)...)
        end
    end
end

