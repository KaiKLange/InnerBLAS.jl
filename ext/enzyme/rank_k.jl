# Rank-k derivatives combine the two appearances of the same input matrix.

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
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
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
            if C isa Dup
                Tc = IB.compute_type(alg, value(A), C.val)
                dC = tangent_buffer(alg, Tc, C.dval, value(β))
                n = size(dC, 1)
                k = size(value(A), t == 'N' || t == 'n' ? 2 : 1)
                # One workspace for the rank-2k and the rank-k tangents.
                ws = tangent_workspace(alg, () -> max(IB.gemmt_workspace_size(Tc, n, k, alg),
                                                      IB.syrk_workspace_size(Tc, n, k, alg)))
                # On the triangle: dC = β dC + α (op(dA) op(A)ᵀ + op(A) op(dA)ᵀ)
                # + dα op(A) op(A)ᵀ + dβ C, with adjoints for herk!.
                s = IB.product_scalar($(QuoteNode(f)), :β, Tc, value(β))
                a = IB.product_scalar($(QuoteNode(f)), :α, Tc, value(α))
                da = α isa Dup ? IB.product_scalar($(QuoteNode(f)), :α, Tc, α.dval) : nothing
                db = β isa Dup ? IB.product_scalar($(QuoteNode(f)), :β, Tc, β.dval) : nothing
                Cold = β isa Dup && !IB.exact_zero(db) ? copy(C.val) : nothing
                if A isa Dup
                    IB.$f2(u, t, a, A.dval, value(A), s, dC, ws..., alg)
                    s = one(s)
                end
                if α isa Dup
                    IB.$f(u, t, da, value(A), s, dC, ws..., alg)
                    s = one(s)
                end
                if !(A isa Dup || α isa Dup)
                    IB.$f(u, t, zero(a), value(A), s, dC, ws..., alg)
                end
                if Cold !== nothing
                    for j in 1:n, i in triangle_rows(lower, j, n)
                        if $herm && i == j
                            R = real(Tc)
                            dC[i, i] = convert(R, real(dC[i, i])) + db * convert(R, real(Cold[i, i]))
                        else
                            dC[i, j] = convert(Tc, dC[i, j]) + IB.scale(db, convert(Tc, Cold[i, j]))
                        end
                    end
                end
                dC === C.dval || store_triangle!(C.dval, dC, lower)
            end
            primal_call() do
                IB.$f(u, t, value(α), value(A), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar}, α, A, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] && (active_array(A) || α isa Active) ? copy(value(A)) : nothing
            Cold = β isa Active && C isa Dup ? copy(C.val) : nothing
            IB.$f(uplo.val, trans.val, value(α), value(A), value(β), C.val,
                  map(value, rest)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && C isa Dup ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, Cold))
        end

        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     α, A, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, Cold = tape
            Av = keepA === nothing ? value(A) : keepA
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Dup || return (nothing, nothing, dα, nothing, dβ, nothing,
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
                g = triangle_inner(P, C̄, lower, hc)
                dα = scalar_cotangent(α.val, $herm ? real(g) : g)
            end
            if β isa Active
                g = triangle_inner(Cold, C̄, lower, hc, T)
                dβ = scalar_cotangent(β.val, $herm ? real(g) : g)
            end
            if A isa Dup
                ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, n, k, alg))
                pull_into!(T, A.dval) do Ā
                    IB.$fp(u, t, value(α), Av, C̄, one(real(T)), Ā, ws, alg)
                end
            end
            # The cotangent of the triangle of the C before the call; herk! reads
            # the real part of its diagonal.
            b = IB.product_scalar($(QuoteNode(f)), :β, T, value(β))
            scale_triangle!(T, C̄, conj(b), lower, hc)
            return (nothing, nothing, dα, nothing, dβ, nothing, map(_ -> nothing, rest)...)
        end
    end
end



# The triangle of `C̄` times `b`, the real part of the diagonal for a
# Hermitian product. A function of its own, so that the loop is compiled
# for the types that the rule finds at run time.
function scale_triangle!(::Type{T}, C̄::AbstractMatrix, b, lower::Bool, hc::Bool) where {T}
    n = size(C̄, 1)
    for j in 1:n, i in triangle_rows(lower, j, n)
        if IB.exact_zero(b)
            C̄[i, j] = zero(T)
        elseif hc && i == j
            C̄[i, i] = real(b) * convert(real(T), real(C̄[i, i]))
        else
            C̄[i, j] = IB.scale(b, convert(T, C̄[i, j]))
        end
    end
    return C̄
end
