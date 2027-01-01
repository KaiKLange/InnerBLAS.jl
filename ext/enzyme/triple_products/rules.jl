for (f, nflags, narrays) in ((:gemm3!, 3, 3), (:gemmw!, 2, 3), (:syrkw!, 2, 2),
                             (:herkw!, 2, 2), (:sycong!, 3, 2), (:hecong!, 3, 2),
                             (:sy2cong!, 3, 3), (:he2cong!, 3, 3), (:pocong!, 2, 2))
    @eval begin
        function triple_forward!(::typeof(IB.$f), args::Tuple)
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            alg = precision_algorithm(args)
            buffered = false
            if $(f === :sycong!) && C isa Dup
                policy = length(args) == 10 ? value(args[10]) : IB.plain_algorithm()
                buffered = buffered_sycong_tangent!(flags, α, arrays..., β, C, value(args[9]),
                                                     alg, policy)
            end
            if !buffered
                chains, region = triple_chains(IB.$f, flags, arrays)
                values_for = $(f === :sycong! ? :sycong_forward_values : :chain_values)
                triple_tangent!($(QuoteNode(f)), region, chains, α, β, C, alg, values_for)
            end
            finish_primal(() -> IB.$f(map(value, args)...))
            return nothing
        end
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     args::Annotation...)
            C = args[$nflags + 3 + $narrays]
            if $(f === :sycong!) && C isa Dup
                # Keep the matrix computations out of Enzyme's inference
                # of the rule while retaining the exact return annotation.
                Base.inferencebarrier(triple_forward!)(IB.$f, args)::Nothing
            else
                triple_forward!(IB.$f, args)
            end
            return forward_return(config, C)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, args::Annotation...)
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, _ = triple_chains(IB.$f, flags, arrays)
            active = C isa Dup
            vals = active ? chain_values(IB.widened(precision_algorithm(args), chain_type(chains, C)), chains) : nothing
            Cold = active && β isa Active ? copy(C.val) : nothing
            IB.$f(map(value, args)...)
            primal = needs_primal(config) ? C.val : nothing
            shadow = needs_shadow(config) && active ? C.dval : nothing
            return AugmentedReturn(primal, shadow, (vals, Cold))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     args::Annotation...)
            vals, Cold = tape
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, region = triple_chains(IB.$f, flags, arrays)
            dα, dβ = triple_cotangents!($(QuoteNode(f)), region, chains, vals, Cold, α, β, C, precision_algorithm(args))
            return ntuple(i -> i == $nflags + 1 ? dα : i == $nflags + 2 + $narrays ? dβ : nothing,
                          Val(length(args)))
        end
    end
end

for (f, herm) in ((:sygst!, false), (:hegst!, true))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     itype::Const{<:Integer}, uplo::Const{<:AbstractChar},
                                     A::Annotation{<:AbstractMatrix}, B, rest::Annotation...)
            u = uppercase(uplo.val)
            chains, region = reduction_chains($herm, Int(itype.val), u, A, B)
            dA = nothing
            if A isa Dup
                T = IB.widened(precision_algorithm(rest), chain_type(chains, A))
                vals = chain_values(T, chains)
                dA = chain_tangent(T, vals[1], chains[1][2])
            end
            finish_primal() do
                IB.$f(itype.val, uplo.val, A.val, value(B), map(value, rest)...)
            end
            dA === nothing || store_region!(A.dval, region, dA)
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, itype::Const{<:Integer},
                                              uplo::Const{<:AbstractChar},
                                              A::Annotation{<:AbstractMatrix}, B,
                                              rest::Annotation...)
            u = uppercase(uplo.val)
            chains, _ = reduction_chains($herm, Int(itype.val), u, A, B)
            vals = A isa Dup ? chain_values(IB.widened(precision_algorithm(rest), chain_type(chains, A)), chains) : nothing
            IB.$f(itype.val, uplo.val, A.val, value(B), map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Dup ? A.dval : nothing
            return AugmentedReturn(primal, shadow, vals)
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, vals,
                                     itype::Const{<:Integer}, uplo::Const{<:AbstractChar},
                                     A::Annotation{<:AbstractMatrix}, B, rest::Annotation...)
            if A isa Dup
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
