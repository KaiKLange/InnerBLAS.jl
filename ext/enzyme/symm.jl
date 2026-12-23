# SYMM and HEMM derivatives project the structured operand onto its stored triangle.

for (f, fa, fb) in ((:symm!, :symm_pullback_a!, :symm_pullback_b!),
                    (:hemm!, :hemm_pullback_a!, :hemm_pullback_b!))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            alg = derivative_algorithm(IB.default_algorithm(IB.gemm!, value(A), value(B),
                                                            C.val), rest)
            alg isa IB.Widened && (alg = precision_algorithm(rest))
            sd, u = side.val, uplo.val
            if C isa Dup
                T = IB.compute_type(alg, value(A), value(B), C.val)
                dC = tangent_buffer(alg, T, C.dval, value(β))
                db, Cold = output_tangent_term($(QuoteNode(f)), T, β, C)
                ws = tangent_workspace(alg, () -> IB.symm_workspace_size(T, sd, size(dC)..., alg))
                # dC = β dC + α (dM B + M dB) + dα M B + dβ C, dM the matrix of the
                # triangle of dA.
                s = value(β)
                if A isa Dup
                    IB.$f(sd, u, value(α), A.dval, value(B), s, dC, ws..., alg)
                    s = one(s)
                end
                if B isa Dup
                    IB.$f(sd, u, value(α), value(A), B.dval, s, dC, ws..., alg)
                    s = one(s)
                end
                if α isa Dup
                    IB.$f(sd, u, α.dval, value(A), value(B), s, dC, ws..., alg)
                    s = one(s)
                end
                !(A isa Dup) && !(B isa Dup) && !(α isa Dup) &&
                    IB.$f(sd, u, zero(value(α)), value(A), value(B), s, dC, ws..., alg)
                if Cold !== nothing
                    scalar_tangent!(IB.$f, (value(A), value(B), C.val), rest,
                                    db, Cold, dC)
                end
                store_tangent!(C.dval, dC)
            end
            finish_primal() do
                IB.$f(sd, u, value(α), value(A), value(B), value(β), C.val, map(value, rest)...)
            end
            return forward_return(config, C)
        end

        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, side::Const{<:AbstractChar},
                                              uplo::Const{<:AbstractChar}, α, A, B, β,
                                              C::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            tape = product_tape((ow[5], ow[6]), α, A, B, β, C)
            IB.$f(side.val, uplo.val, value(α), value(A), value(B), value(β), C.val,
                  map(value, rest)...)
            return augmented_array_return(config, C, tape)
        end

        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     side::Const{<:AbstractChar}, uplo::Const{<:AbstractChar},
                                     α, A, B, β, C::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepA, keepB, Cold = tape
            Av = saved_value(A, keepA)
            Bv = saved_value(B, keepB)
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            C isa Dup || return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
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
            # Keep the incoming output cotangent intact until every active
            # operand and scalar has consumed it.
            dβ = beta_cotangent(β, Cold, C̄, T, rest)
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, sd, m, n, alg))
            A isa Dup &&
                pull_into!(Ā -> IB.$fa(sd, u, value(α), Bv, C̄, one(real(T)), Ā, ws, alg), T,
                           A.dval)
            B isa Dup &&
                pull_into!(B̄ -> IB.$fb(sd, u, value(α), Av, C̄, one(real(T)), B̄, ws, alg), T,
                           B.dval)
            scale_matrix!(T, reverse_beta(T, β), C̄)
            return (nothing, nothing, dα, nothing, nothing, dβ, nothing,
                    map(_ -> nothing, rest)...)
        end
    end
end

