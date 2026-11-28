# Wrapper rules preserve the parent arrays and map operations to flag-form rules.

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
unwrap_with(f, a::DuplicatedNoNeed) = DuplicatedNoNeed(f(a.val), f(a.dval))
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

function EnzymeRules.forward(config::Fwd1, f::Const{typeof(IB.gemm!)}, RT::Type,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix},
                             opB::Annotation{<:AbstractMatrix}, β::Annotation{<:Number},
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    return EnzymeRules.forward(config, f, RT, op_flag_of(opA), op_flag_of(opB), α,
                               op_parent(opA), op_parent(opB), β, C, rest...)
end
function EnzymeRules.augmented_primal(config::Rev1, f::Const{typeof(IB.gemm!)},
                                      RT::Type, α::Annotation{<:Number},
                                      opA::Annotation{<:AbstractMatrix},
                                      opB::Annotation{<:AbstractMatrix},
                                      β::Annotation{<:Number},
                                      C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    return EnzymeRules.augmented_primal(flag_config(config, 1, 2), f, RT, op_flag_of(opA),
                                        op_flag_of(opB), α, op_parent(opA), op_parent(opB),
                                        β, C, rest...)
end
function EnzymeRules.reverse(config::Rev1, f::Const{typeof(IB.gemm!)}, dret, tape,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix},
                             opB::Annotation{<:AbstractMatrix}, β::Annotation{<:Number},
                             C::Annotation{<:AbstractMatrix}, rest::Annotation...)
    r = EnzymeRules.reverse(flag_config(config, 1, 2), f, dret, tape, op_flag_of(opA),
                            op_flag_of(opB), α, op_parent(opA), op_parent(opB), β, C, rest...)
    return drop_flags(r, 1, 2)
end

function EnzymeRules.forward(config::Fwd1, f::Const{typeof(IB.gemv!)}, RT::Type,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix}, x,
                             β::Annotation{<:Number}, y::Annotation{<:AbstractVector},
                             rest::Annotation...)
    return EnzymeRules.forward(config, f, RT, op_flag_of(opA), α, op_parent(opA), x, β, y,
                               rest...)
end
function EnzymeRules.augmented_primal(config::Rev1, f::Const{typeof(IB.gemv!)},
                                      RT::Type, α::Annotation{<:Number},
                                      opA::Annotation{<:AbstractMatrix}, x,
                                      β::Annotation{<:Number},
                                      y::Annotation{<:AbstractVector}, rest::Annotation...)
    return EnzymeRules.augmented_primal(flag_config(config, 1, 1), f, RT, op_flag_of(opA), α,
                                        op_parent(opA), x, β, y, rest...)
end
function EnzymeRules.reverse(config::Rev1, f::Const{typeof(IB.gemv!)}, dret, tape,
                             α::Annotation{<:Number}, opA::Annotation{<:AbstractMatrix}, x,
                             β::Annotation{<:Number}, y::Annotation{<:AbstractVector},
                             rest::Annotation...)
    r = EnzymeRules.reverse(flag_config(config, 1, 1), f, dret, tape, op_flag_of(opA), α,
                            op_parent(opA), x, β, y, rest...)
    return drop_flags(r, 1, 1)
end

for g in (:trsv!, :trmv!)
    @eval begin
        function EnzymeRules.forward(config::Fwd1, f::Const{typeof(IB.$g)}, RT::Type,
                                     A::Annotation{<:IB.TriangularOperand},
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            return EnzymeRules.forward(config, f, RT, triangle_flags(A)..., triangle_parent(A),
                                       x, rest...)
        end
        function EnzymeRules.augmented_primal(config::Rev1, f::Const{typeof(IB.$g)},
                                              RT::Type, A::Annotation{<:IB.TriangularOperand},
                                              x::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            return EnzymeRules.augmented_primal(flag_config(config, 1, 3), f, RT,
                                                triangle_flags(A)..., triangle_parent(A), x,
                                                rest...)
        end
        function EnzymeRules.reverse(config::Rev1, f::Const{typeof(IB.$g)}, dret, tape,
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
        function EnzymeRules.forward(config::Fwd1, f::Const{typeof(IB.$g)}, RT::Type,
                                     side::Const{<:AbstractChar}, α::Annotation{<:Number},
                                     A::Annotation{<:IB.TriangularOperand},
                                     B::Annotation{<:AbstractMatrix}, rest::Annotation...)
            return EnzymeRules.forward(config, f, RT, side, triangle_flags(A)..., α,
                                       triangle_parent(A), B, rest...)
        end
        function EnzymeRules.augmented_primal(config::Rev1, f::Const{typeof(IB.$g)},
                                              RT::Type, side::Const{<:AbstractChar},
                                              α::Annotation{<:Number},
                                              A::Annotation{<:IB.TriangularOperand},
                                              B::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            return EnzymeRules.augmented_primal(flag_config(config, 2, 3), f, RT, side,
                                                triangle_flags(A)..., α, triangle_parent(A), B,
                                                rest...)
        end
        function EnzymeRules.reverse(config::Rev1, f::Const{typeof(IB.$g)}, dret, tape,
                                     side::Const{<:AbstractChar}, α::Annotation{<:Number},
                                     A::Annotation{<:IB.TriangularOperand},
                                     B::Annotation{<:AbstractMatrix}, rest::Annotation...)
            r = EnzymeRules.reverse(flag_config(config, 2, 3), f, dret, tape, side,
                                    triangle_flags(A)..., α, triangle_parent(A), B, rest...)
            return drop_flags(r, 2, 3)
        end
    end
end



# The flag rule works on the stored triangles. Return the wrapper around
# the written primal and shadow, preserving the public call's return type.
function congruence_arguments(α, A, U, β, C, rest)
    f, basis, trans = IB.congruence_form(A.val, U.val, C.val)
    V = basis === U.val ? U : unwrap_with(parent, U)
    args = (Const(C.val.uplo), Const(trans), Const(A.val.uplo), α, unwrap_with(parent, A),
            V, β, unwrap_with(parent, C), rest...)
    return Const(f), args
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.congruence!)}, RT::Type,
                             α, A, U, β, C, rest::Annotation...)
    f, args = congruence_arguments(α, A, U, β, C, rest)
    EnzymeRules.forward(config, f, RT, args...)
    return forward_return(config, C)
end

function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.congruence!)},
                                      RT::Type, α, A, U, β, C, rest::Annotation...)
    f, args = congruence_arguments(α, A, U, β, C, rest)
    result = EnzymeRules.augmented_primal(flag_config(config, 1, 3), f, RT, args...)
    return augmented_array_return(config, C, result.tape)
end

function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.congruence!)}, dret, tape,
                             α, A, U, β, C, rest::Annotation...)
    f, args = congruence_arguments(α, A, U, β, C, rest)
    r = EnzymeRules.reverse(flag_config(config, 1, 3), f, dret, tape, args...)
    return drop_flags(r, 1, 3)
end
