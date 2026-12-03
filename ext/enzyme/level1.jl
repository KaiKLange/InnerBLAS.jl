# Vector derivatives keep the primal scalar conversions and complex conjugation rules.

# The return of a forward rule with a scalar result.
function scalar_return(config, primal, tangent)
    needs_primal(config) && needs_shadow(config) && return Duplicated(primal, tangent)
    needs_shadow(config) && return tangent
    needs_primal(config) && return primal
    return nothing
end
shadow_or_zero(x::Dup) = x.dval
shadow_or_zero(x) = nothing
# y += a op(x) element by element, op the conjugate for `c`. A zero `a`
# leaves `y` unchanged without reading `x`, as the primal with a zero scalar
# does not read its operand, so that a nonfinite `x` adds no NaN.
function add_scaled!(y::AbstractVector, a::Number, x::AbstractVector, c::Bool)
    IB.exact_zero(a) && return y
    for i in eachindex(y, x)
        y[i] += project(eltype(y), a * (c ? conj(x[i]) : x[i]))
    end
    return y
end
# The cotangent ȳ += a v of an operand, projected onto its space: the real
# part for a real operand of a complex computation.
accumulate!(ȳ::AbstractVector, a::Number, v::AbstractVector) = add_scaled!(ȳ, a, v, false)
add_scaled!(y, a, x, c, ::IB.Reference) = add_scaled!(y, a, x, c)
function add_scaled!(y, a, x, c, alg::IB.Widened)
    T = IB.compute_type(alg, y, x)
    IB.exact_zero(convert(T, a)) && return y
    for i in eachindex(y, x)
        v = convert(T, x[i])
        y[i] = project(eltype(y), convert(T, y[i]) + convert(T, a) * (c ? conj(v) : v))
    end
    return y
end
accumulate!(y, a, x, alg) = add_scaled!(y, a, x, false, alg)

# The scalar `a` as the primal call of `f` computes with it: converted to the
# compute type of its algorithm, the one in `rest` or the default for the
# arrays `defaults`, and of the arrays `arrays`. A narrow compute type can
# round it, even to zero, and a widened one keeps more of it.
function primal_scalar(f, a::Number, arrays::Tuple, defaults::Tuple, rest::Tuple)
    alg = isempty(rest) ? IB.default_algorithm(f, defaults...) : value(first(rest))
    return IB.convert_scalar(nameof(f), :α, IB.compute_type(alg, arrays...), a)
end

for (f, conj_first) in ((:dot, true), (:dotc, true), (:dotu, false))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type, x, y,
                                     rest::Annotation...)
            r = primal_call(() -> IB.$f(value(x), value(y), map(value, rest)...))
            dr = zero(r)
            # Tangent reductions retain the primal's explicit compute precision.
            policy = !isempty(rest) && value(last(rest)) isa IB.Widened ?
                     (value(last(rest)),) : ()
            x isa Dup && (dr += IB.$f(x.dval, value(y), policy...))
            y isa Dup && (dr += IB.$f(value(x), y.dval, policy...))
            return scalar_return(config, r, dr)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, x, y, rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[2] && y isa Dup ? copy(value(x)) : nothing
            keepy = ow[3] && x isa Dup ? copy(value(y)) : nothing
            r = IB.$f(value(x), value(y), map(value, rest)...)
            return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret::Active,
                                     tape, x, y, rest::Annotation...)
            keepx, keepy = tape
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            r̄ = dret.val
            # dotc: x̄ += conj(r̄) y, ȳ += r̄ x; dotu: x̄ += r̄ conj(y), ȳ += r̄ conj(x).
            if $conj_first
                x isa Dup && add_scaled!(x.dval, conj(r̄), yv, false, precision_algorithm(rest))
                y isa Dup && add_scaled!(y.dval, r̄, xv, false, precision_algorithm(rest))
            else
                x isa Dup && add_scaled!(x.dval, r̄, yv, true, precision_algorithm(rest))
                y isa Dup && add_scaled!(y.dval, r̄, xv, true, precision_algorithm(rest))
            end
            return (nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# The derivatives of a norm r = ‖x‖ ≠ 0: dr = Σ Re(conj(xᵢ) dxᵢ) / r and
# x̄ᵢ += xᵢ r̄ / r, each product of two components divided by r with their
# exponents apart (`mul_div`), so that no intermediate leaves the range in
# which the contribution is representable, for large and small elements alike.
function norm_tangent(x::AbstractVector, dx::AbstractVector, r::Real)
    s = zero(r)
    for i in eachindex(x, dx)
        s += mul_div(real(x[i]), real(dx[i]), r) + mul_div(imag(x[i]), imag(dx[i]), r)
    end
    return s
end
function norm_cotangent!(x̄::AbstractVector, x::AbstractVector, r::Real, r̄::Real)
    for i in eachindex(x̄, x)
        q = x[i] isa Complex ? complex(mul_div(real(x[i]), r̄, r), mul_div(imag(x[i]), r̄, r)) :
            mul_div(x[i], r̄, r)
        S = promote_type(eltype(x̄), typeof(q))
        x̄[i] = project(eltype(x̄), convert(S, x̄[i]) + q)
    end
    return x̄
end
# a b / r for finite nonzero a, b and r, from the fractions and exponents of
# the three, so that only the result can overflow or underflow; the plain
# expression for zeros, infinities and NaN.
function mul_div(a::Real, b::Real, r::Real)
    (iszero(a) || iszero(b) || !isfinite(a) || !isfinite(b) || !isfinite(r)) &&
        return a * b / r
    a, b, r = promote(a, b, r)
    fa, ea = frexp(a)
    fb, eb = frexp(b)
    fr, er = frexp(r)
    return ldexp(fa * fb / fr, ea + eb - er)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.nrm2)}, ::Type, x,
                             rest::Annotation...)
    r = primal_call(() -> IB.nrm2(value(x), map(value, rest)...))
    dr = x isa Dup && !iszero(r) ? norm_tangent(value(x), x.dval, r) : zero(r)
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.nrm2)}, ::Type, x,
                                      rest::Annotation...)
    r = IB.nrm2(value(x), map(value, rest)...)
    keepx = overwritten(config)[2] && x isa Dup ? copy(value(x)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, r))
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.nrm2)}, dret::Active, tape,
                             x, rest::Annotation...)
    keepx, r = tape
    # x̄ += r̄ x / r; the norm has no derivative at zero, where it adds nothing.
    if x isa Dup && !iszero(r)
        norm_cotangent!(x.dval, keepx === nothing ? value(x) : keepx, r, dret.val)
    end
    return (nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.axpy!)}, ::Type, α, x,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    if y isa Dup
        precision = precision_algorithm(rest)
        Tc = IB.compute_type(precision, value(x), y.val)
        dy = tangent_buffer(precision, Tc, y.dval, 1)
        # dy += dα x + α dx.
        x isa Dup && IB.axpy!(value(α), x.dval, dy, precision_policy(rest)...)
        α isa Dup && IB.axpy!(α.dval, value(x), dy, precision_policy(rest)...)
        store_tangent!(y.dval, dy)
    end
    primal_call(() -> IB.axpy!(value(α), value(x), y.val, map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.axpy!)}, ::Type, α,
                                      x, y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepx = overwritten(config)[3] && α isa Active ? copy(value(x)) : nothing
    IB.axpy!(value(α), value(x), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Dup ? y.dval : nothing
    return AugmentedReturn(primal, shadow, keepx)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.axpy!)}, dret, keepx, α, x,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    dα = α isa Active ? zero(α.val) : nothing
    if y isa Dup
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        arrays = (value(x), y.val)
        x isa Dup &&
            accumulate!(x.dval, conj(primal_scalar(IB.axpy!, value(α), arrays, arrays, rest)),
                        ȳ, precision_algorithm(rest))
    end
    return (dα, nothing, nothing, map(_ -> nothing, rest)...)
end

# axpy_dot!: y = α x + y and r = dotc(z, y) on the updated y, where z may be
# y itself or alias x; the contributions of z and y to a shared shadow add.
function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.axpy_dot!)}, ::Type, α, x,
                             y::Annotation{<:AbstractVector}, z, rest::Annotation...)
    if y isa Dup
        precision = precision_algorithm(rest)
        Tc = IB.compute_type(precision, value(x), y.val)
        dy = tangent_buffer(precision, Tc, y.dval, 1)
        x isa Dup && IB.axpy!(value(α), x.dval, dy, precision_policy(rest)...)
        α isa Dup && IB.axpy!(α.dval, value(x), dy, precision_policy(rest)...)
        store_tangent!(y.dval, dy)
    end
    r = primal_call() do
        IB.axpy_dot!(value(α), value(x), y.val, value(z), map(value, rest)...)
    end
    # dr = dotc(dz, y) + dotc(z, dy) on the updated y and its tangent.
    dr = zero(r)
    z isa Dup && (dr += IB.dotc(z.dval, y.val, precision_policy(rest)...))
    y isa Dup && (dr += IB.dotc(value(z), y.dval, precision_policy(rest)...))
    return scalar_return(config, r, dr)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.axpy_dot!)}, ::Type,
                                      α, x, y::Annotation{<:AbstractVector}, z,
                                      rest::Annotation...)
    ow = overwritten(config)
    keepx = ow[3] && α isa Active ? copy(value(x)) : nothing
    r = IB.axpy_dot!(value(α), value(x), y.val, value(z), map(value, rest)...)
    keepy = ow[4] && z isa Dup ? copy(y.val) : nothing
    keepz = ow[5] && y isa Dup ? copy(value(z)) : nothing
    return AugmentedReturn(needs_primal(config) ? r : nothing, nothing, (keepx, keepy, keepz))
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.axpy_dot!)}, dret, tape, α,
                             x, y::Annotation{<:AbstractVector}, z, rest::Annotation...)
    keepx, keepy, keepz = tape
    yv = keepy === nothing ? y.val : keepy
    zv = keepz === nothing ? value(z) : keepz
    # The inner product: z̄ += conj(r̄) y and ȳ += r̄ z, with y updated.
    if dret isa Active
        r̄ = dret.val
        z isa Dup && add_scaled!(z.dval, conj(r̄), yv, false, precision_algorithm(rest))
        y isa Dup && add_scaled!(y.dval, r̄, zv, false, precision_algorithm(rest))
    end
    # The update, as for axpy!.
    dα = α isa Active ? zero(α.val) : nothing
    if y isa Dup
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        αp = primal_scalar(IB.axpy_dot!, value(α), (value(x), y.val),
                           (value(x), y.val, value(z)), rest)
        x isa Dup && accumulate!(x.dval, conj(αp), ȳ, precision_algorithm(rest))
    end
    return (dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.axpby!)}, ::Type, α, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    if y isa Dup
        precision = precision_algorithm(rest)
        Tc = IB.compute_type(precision, value(x), y.val)
        dy = tangent_buffer(precision, Tc, y.dval, value(β))
        # dy = β dy + dβ y + α dx + dα x, the terms of y in the compute type
        # of the primal.
        yold = β isa Dup ? copy(y.val) : nothing
        T = primal_type(IB.axpby!, (value(x), y.val), rest)
        IB.scal!(value(β), dy, compute_policy(T, rest, dy)...)
        β isa Dup && IB.axpy!(β.dval, yold, dy, compute_policy(T, rest, yold, dy)...)
        x isa Dup && IB.axpy!(value(α), x.dval, dy, precision_policy(rest)...)
        α isa Dup && IB.axpy!(α.dval, value(x), dy, precision_policy(rest)...)
        store_tangent!(y.dval, dy)
    end
    primal_call(() -> IB.axpby!(value(α), value(x), value(β), y.val, map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.axpby!)}, ::Type, α,
                                      x, β, y::Annotation{<:AbstractVector},
                                      rest::Annotation...)
    keepx = overwritten(config)[3] && α isa Active ? copy(value(x)) : nothing
    yold = β isa Active && y isa Dup ? copy(y.val) : nothing
    IB.axpby!(value(α), value(x), value(β), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Dup ? y.dval : nothing
    return AugmentedReturn(primal, shadow, (keepx, yold))
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.axpby!)}, dret, tape, α, x,
                             β, y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepx, yold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    if y isa Dup
        ȳ = y.dval
        α isa Active &&
            (dα = scalar_cotangent(α.val, IB.dotc(keepx === nothing ? value(x) : keepx, ȳ, precision_policy(rest)...)))
        arrays = (value(x), y.val)
        T = primal_type(IB.axpby!, arrays, rest)
        β isa Active &&
            (dβ = scalar_cotangent(β.val, IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)))
        x isa Dup &&
            accumulate!(x.dval, conj(primal_scalar(IB.axpby!, value(α), arrays, arrays, rest)),
                        ȳ, precision_algorithm(rest))
        # The cotangent of the y before the call, with β in T, as the primal
        # scales it.
        IB.scal!(conj(value(β)), ȳ, compute_policy(T, rest, ȳ)...)
    end
    return (dα, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.scal!)}, ::Type, α,
                             x::Annotation{<:AbstractVector}, rest::Annotation...)
    if x isa Dup
        precision = precision_algorithm(rest)
        Tc = IB.compute_type(precision, x.val)
        dx = tangent_buffer(precision, Tc, x.dval, value(α))
        # dx = α dx + dα x.
        α isa Dup && (xold = copy(x.val))
        IB.scal!(value(α), dx, precision_policy(rest)...)
        α isa Dup && IB.axpy!(α.dval, xold, dx, precision_policy(rest)...)
        store_tangent!(x.dval, dx)
    end
    primal_call(() -> IB.scal!(value(α), x.val, map(value, rest)...))
    return forward_return(config, x)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.scal!)}, ::Type, α,
                                      x::Annotation{<:AbstractVector}, rest::Annotation...)
    xold = α isa Active && x isa Dup ? copy(x.val) : nothing
    IB.scal!(value(α), x.val, map(value, rest)...)
    primal = needs_primal(config) ? x.val : nothing
    shadow = needs_shadow(config) && x isa Dup ? x.dval : nothing
    return AugmentedReturn(primal, shadow, xold)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.scal!)}, dret, xold, α,
                             x::Annotation{<:AbstractVector}, rest::Annotation...)
    dα = α isa Active ? zero(α.val) : nothing
    if x isa Dup
        α isa Active && (dα = scalar_cotangent(α.val, IB.dotc(xold, x.dval, precision_policy(rest)...)))
        IB.scal!(conj(value(α)), x.dval, precision_policy(rest)...)
    end
    return (dα, nothing, map(_ -> nothing, rest)...)
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.copy!)}, ::Type,
                             y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    if y isa Dup
        x isa Dup ? IB.copy!(y.dval, x.dval) : fill!(y.dval, zero(eltype(y.dval)))
    end
    primal_call(() -> IB.copy!(y.val, value(x), map(value, rest)...))
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.copy!)}, ::Type,
                                      y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    IB.copy!(y.val, value(x), map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Dup ? y.dval : nothing
    return AugmentedReturn(primal, shadow, nothing)
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.copy!)}, dret, tape,
                             y::Annotation{<:AbstractVector}, x, rest::Annotation...)
    if y isa Dup
        x isa Dup && accumulate!(x.dval, one(real(eltype(y.dval))), y.dval, precision_algorithm(rest))
        fill!(y.dval, zero(eltype(y.dval)))
    end
    return (nothing, nothing, map(_ -> nothing, rest)...)
end

