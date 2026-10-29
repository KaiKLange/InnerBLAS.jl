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
                T = IB.compute_type(alg, value(A), value(B), C.val)
                ws = tangent_workspace(alg, () -> IB.symm_workspace_size(T, sd, size(dC)..., alg))
                # dC = β dC + α (dM B + M dB) + dα M B + dβ C, dM the matrix of the
                # triangle of dA.
                s = value(β)
                if A isa Duplicated
                    IB.$f(sd, u, value(α), A.dval, value(B), s, dC, ws..., alg)
                    s = one(s)
                end
                if B isa Duplicated
                    IB.$f(sd, u, value(α), value(A), B.dval, s, dC, ws..., alg)
                    s = one(s)
                end
                if α isa Duplicated
                    IB.$f(sd, u, α.dval, value(A), value(B), s, dC, ws..., alg)
                    s = one(s)
                end
                s === value(β) &&
                    IB.$f(sd, u, zero(value(α)), value(A), value(B), s, dC, ws..., alg)
                if β isa Duplicated
                    scalar_tangent!(IB.$f, (value(A), value(B), C.val), rest,
                                    β.dval, Cold, dC)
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

