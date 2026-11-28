# Multiple derivative directions share one primal result and independent shadows.

# BatchDuplicated directions share one primal execution and the width-one
# rules. Their untyped fallback signatures keep width-one methods more specific.
#
# Forward mode restores the original arrays before each later direction, then
# substitutes the first direction's saved primal outputs instead of running
# the primal again. Reverse mode builds one tape, since activity is shared
# by all directions, and applies the width-one reverse rule to each shadow.
# Arrays written by the call are copied twice for each later forward direction.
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
        a1 isa Dup && s === a1.dval &&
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

# With run-time activity Enzyme passes an argument that is constant at run
# time as `Duplicated(x, x)`: its shadow is its primal. The rules take such
# an argument as `Const`, so that no derivative is written into a primal, and
# run with static activity. Only a value that holds a reference, such as an
# array or a view, is recognized this way: a number or another bits value
# equal to its tangent, as `Duplicated(1.0, 1.0)`, is active. The rules
# always return the primal here; the shadow of a constant result is the
# result itself for an array or a tuple that holds one, and zero for a number.
# In a returned pair with one active array, the shadow of an array that is
# constant at run time is that array, where the rule with static activity
# returns zeros (`pair_shadow`).
runtime_constant(a) = a isa Dup && !isbits(a.val) && a.dval === a.val
static_annotation(a) = runtime_constant(a) ? Const(a.val) : a
static_config(::FwdConfig{P,S,W,R,Z}) where {P,S,W,R,Z} = FwdConfig{true,S,W,false,Z}()
static_config(::RevConfig{P,S,W,O,R,Z}) where {P,S,W,O,R,Z} = RevConfig{true,S,W,O,false,Z}()
constant_shadow(p::Number) = zero(p)
constant_shadow(p) = p
runtime_pair_shadow(shadow, primal, args) = shadow
function runtime_pair_shadow(shadow::Tuple, primal::Tuple, args)
    return map(shadow, primal) do s, p
        any(a -> runtime_constant(a) && a.val === p, args) ? p : s
    end
end
function runtime_forward(config::FwdConfig, f, RT, args)
    r = EnzymeRules.forward(static_config(config), f, RT, map(static_annotation, args)...)
    primal = r isa Duplicated ? r.val : r
    if needs_shadow(config)
        shadow = r isa Duplicated ? runtime_pair_shadow(r.dval, primal, args) :
                 constant_shadow(r)
        return needs_primal(config) ? Duplicated(primal, shadow) : shadow
    end
    return needs_primal(config) ? primal : nothing
end
function runtime_augmented(config::RevConfig, f, RT, args)
    aug = EnzymeRules.augmented_primal(static_config(config), f, RT,
                                       map(static_annotation, args)...)
    shadow = !needs_shadow(config) ? nothing :
             aug.shadow === nothing ? constant_shadow(aug.primal) :
             runtime_pair_shadow(aug.shadow, aug.primal, args)
    return AugmentedReturn(needs_primal(config) ? aug.primal : nothing, shadow, aug.tape)
end
runtime_reverse(config::RevConfig, f, dret, tape, args) =
    EnzymeRules.reverse(static_config(config), f, dret, tape, map(static_annotation, args)...)
# A call of one direction that reaches the fallbacks below has run-time
# activity, or no rule.
function single_direction(g::Symbol, config)
    runtime_activity(config) || throw_no_rule(g)
    return nothing
end

for g in (:dot, :dotc, :dotu, :nrm2, :asum, :axpy!, :axpby!, :axpy_dot!, :scal!, :copy!,
          :swap!, :fill!, :rot!, :gemv!, :symv!, :hemv!, :ger!, :geru!, :gerc!, :syr!, :her!,
          :syr2!, :her2!, :trsv!, :trmv!, :gemv_batch!, :ger_batch!, :gerc_batch!,
          :trsv_batch!, :nrm2_batch!, :gemm!, :gemmt!, :symm!, :hemm!, :syrk!, :herk!,
          :syr2k!, :her2k!, :trsm!, :trmm!, :gemm3!, :gemmw!, :syrkw!, :herkw!, :sycong!,
          :hecong!, :congruence!, :sy2cong!, :he2cong!, :pocong!, :sygst!, :hegst!, :potrf!, :potrs!,
          :getrf!, :getrs!, :trtri!, :potri!, :geqrf!)
    @eval begin
        function EnzymeRules.forward(config::FwdConfig, f::Const{typeof(IB.$g)}, RT::Type,
                                     args...)
            if width(config) == 1
                single_direction($(QuoteNode(g)), config)
                return runtime_forward(config, f, RT, args)
            end
            return batch_forward(config, f, RT, args)
        end
        function EnzymeRules.augmented_primal(config::RevConfig, f::Const{typeof(IB.$g)},
                                              RT::Type, args...)
            if width(config) == 1
                single_direction($(QuoteNode(g)), config)
                return runtime_augmented(config, f, RT, args)
            end
            return batch_augmented(config, f, RT, args)
        end
        function EnzymeRules.reverse(config::RevConfig, f::Const{typeof(IB.$g)}, dret, tape,
                                     args...)
            if width(config) == 1
                single_direction($(QuoteNode(g)), config)
                return runtime_reverse(config, f, dret, tape, args)
            end
            return batch_reverse(config, f, dret, tape, args)
        end
    end
end
