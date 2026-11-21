# Vector-update rules track overwritten inputs and project real scalar cotangents.

EnzymeRules.inactive(::typeof(IB.iamax), args...) = nothing

# The forward return and the augmented return of a kernel that returns the
# pair (x, y).
# The shadow of a returned pair with at least one active array: the shadow of
# each active array, and for a constant array a new array of zeros of its
# type, so that code that takes the pair as active reads a zero tangent and
# writes no derivative into the primal. Under run-time activity the wrapper
# replaces that array by the constant array itself (`runtime_pair_shadow`).
# `nothing` when both are constant. The new array has the structure of the
# constant one, a view of a copy of its parent for a view, and all of its
# storage is zero, the elements of the parent outside the view included:
# they are part of the shadow that the caller holds. The shadow is built
# only where the configuration asks for one.
zero_shadow(x) = (z = deepcopy(x); zero_storage!(z); z)
function zero_storage!(z::AbstractArray)
    p = parent(z)
    return p === z ? fill!(z, zero(eltype(z))) : zero_storage!(p)
end
pair_shadow(x, y) = x isa Dup || y isa Dup ?
                    (x isa Dup ? x.dval : zero_shadow(value(x)),
                     y isa Dup ? y.dval : zero_shadow(value(y))) : nothing
function pair_return(config, x, y)
    shadow = needs_shadow(config) ? pair_shadow(x, y) : nothing
    if shadow !== nothing
        needs_primal(config) && return Duplicated((value(x), value(y)), shadow)
        return shadow
    end
    needs_primal(config) && return (value(x), value(y))
    return nothing
end
augmented_pair_return(config, x, y, tape) =
    AugmentedReturn(needs_primal(config) ? (value(x), value(y)) : nothing,
                    needs_shadow(config) ? pair_shadow(x, y) : nothing, tape)

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.swap!)}, ::Type, x, y,
                             rest::Annotation...)
    primal_call(() -> IB.swap!(value(x), value(y), map(value, rest)...))
    if x isa Dup && y isa Dup
        IB.swap!(x.dval, y.dval)
    elseif x isa Dup
        fill!(x.dval, zero(eltype(x.dval)))
    elseif y isa Dup
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return pair_return(config, x, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.swap!)}, ::Type, x,
                                      y, rest::Annotation...)
    IB.swap!(value(x), value(y), map(value, rest)...)
    return augmented_pair_return(config, x, y, nothing)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.swap!)}, dret, tape, x, y,
                             rest::Annotation...)
    if x isa Dup && y isa Dup
        IB.swap!(x.dval, y.dval)
    elseif x isa Dup
        fill!(x.dval, zero(eltype(x.dval)))
    elseif y isa Dup
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.fill!)}, ::Type,
                             x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    primal_call(() -> IB.fill!(x.val, value(a), map(value, rest)...))
    x isa Dup && fill!(x.dval, a isa Dup ? a.dval : zero(eltype(x.dval)))
    return forward_return(config, x)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.fill!)}, ::Type,
                                      x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    IB.fill!(x.val, value(a), map(value, rest)...)
    primal = needs_primal(config) ? x.val : nothing
    shadow = needs_shadow(config) && x isa Dup ? x.dval : nothing
    return AugmentedReturn(primal, shadow, nothing)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.fill!)}, dret, tape,
                             x::Annotation{<:AbstractVector}, a, rest::Annotation...)
    da = a isa Active ? zero(a.val) : nothing
    if x isa Dup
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

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.asum)}, ::Type, x,
                             rest::Annotation...)
    r = primal_call(() -> IB.asum(value(x), map(value, rest)...))
    dr = zero(r)
    if x isa Dup
        for (v, d) in zip(value(x), x.dval)
            dr += sign(real(v)) * convert(typeof(r), real(d)) +
                  sign(imag(v)) * convert(typeof(r), imag(d))
        end
    end
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.asum)}, ::Type, x,
                                      rest::Annotation...)
    r = IB.asum(value(x), map(value, rest)...)
    keepx = overwritten(config)[2] && x isa Dup ? copy(value(x)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, keepx)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.asum)}, dret::Active, keepx,
                             x, rest::Annotation...)
    # The subgradient of |t| is sign(t), zero at zero.
    if x isa Dup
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
EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.asum)}, dret::Type, tape,
                    args::Annotation...) = map(_ -> nothing, args)

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.rot!)}, ::Type, x, y, c, s,
                             rest::Annotation...)
    if x isa Dup && y isa Dup && !(c isa Dup) && !(s isa Dup)
        # The rotation is linear in x and y: the tangents take the rotation.
        IB.rot!(x.dval, y.dval, value(c), value(s), map(value, rest)...)
        primal_call(() -> IB.rot!(value(x), value(y), value(c), value(s), map(value, rest)...))
        return pair_return(config, x, y)
    end
    xo, yo = copy(value(x)), copy(value(y))
    primal_call(() -> IB.rot!(value(x), value(y), value(c), value(s), map(value, rest)...))
    if x isa Dup || y isa Dup
        # dx' = dc x + c dx + ds y + s dy, dy' = dc y + c dy - conj(ds) x - conj(s) dx.
        dx = x isa Dup ? x.dval : zero(xo)
        dy = y isa Dup ? y.dval : zero(yo)
        T = IB.compute_type(precision_algorithm(rest), xo, yo)
        cv, sv = convert(real(T), value(c)), convert(T, value(s))
        dc = c isa Dup ? convert(real(T), c.dval) : zero(cv)
        ds = s isa Dup ? convert(T, s.dval) : zero(sv)
        nx = @. dc * xo + cv * dx + ds * yo + sv * dy
        ny = @. dc * yo + cv * dy - conj(ds) * xo - conj(sv) * dx
        x isa Dup && copyto!(x.dval, nx)
        y isa Dup && copyto!(y.dval, ny)
    end
    return pair_return(config, x, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.rot!)}, ::Type, x, y,
                                      c, s, rest::Annotation...)
    keep = c isa Active || s isa Active ? (copy(value(x)), copy(value(y))) : nothing
    IB.rot!(value(x), value(y), value(c), value(s), map(value, rest)...)
    return augmented_pair_return(config, x, y, keep)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.rot!)}, dret, keep, x, y, c,
                             s, rest::Annotation...)
    dc = c isa Active ? zero(c.val) : nothing
    ds = s isa Active ? zero(s.val) : nothing
    T = promote_type(eltype(value(x)), eltype(value(y)))
    x̄ = x isa Dup ? x.dval : zeros(T, length(value(x)))
    ȳ = y isa Dup ? y.dval : zeros(T, length(value(y)))
    if keep !== nothing
        xo, yo = keep
        c isa Active && (dc = scalar_cotangent(c.val, real(IB.dotc(x̄, xo, precision_policy(rest)...) + IB.dotc(ȳ, yo, precision_policy(rest)...))))
        s isa Active && (ds = scalar_cotangent(s.val, IB.dotc(yo, x̄, precision_policy(rest)...) - IB.dotc(ȳ, xo, precision_policy(rest)...)))
    end
    # x̄ = c x̄' - s ȳ', ȳ = conj(s) x̄' + c ȳ': the rotation with -s.
    IB.rot!(x̄, ȳ, value(c), -value(s), precision_policy(rest)...)
    return (nothing, nothing, dc, ds, map(_ -> nothing, rest)...)
end


