# Derivative kernels preserve the primal compute type. They use an explicit
# algorithm argument when supported, but resolve Tuned to the default because
# a profile describes the primal schedule. Fast keeps its thresholds while
# dropping the profile for derivative compositions.
derivative_algorithm(default, rest::Tuple{}) = default
function derivative_algorithm(default, rest::Tuple)
    alg = last(rest).val
    alg isa IB.Algorithm || return default
    return alg isa IB.Tuned ? default : derivative_policy(alg)
end
derivative_policy(alg::IB.Algorithm) = alg
derivative_policy(alg::IB.Fast) = IB.with_policy_profile(alg, nothing)
derivative_policy(alg::IB.Split{<:IB.Fast}) = IB.Split(IB.with_policy_profile(alg.inner, nothing))

# Derivative compositions need the primal compute precision, but may use a
# reference schedule with mixed storage and compute-type temporaries.
precision_algorithm(rest::Tuple) = precision_algorithm_value(derivative_algorithm(IB.Reference(), rest))
precision_algorithm_value(alg::IB.Widened{F}) where {F} = IB.Widened{F}(IB.Reference())
precision_algorithm_value(alg::IB.Split) = precision_algorithm_value(alg.inner)
precision_algorithm_value(::IB.Algorithm) = IB.Reference()
precision_policy(rest::Tuple) = precision_algorithm(rest) isa IB.Widened ?
                               (precision_algorithm(rest),) : ()
# Keep derivative arithmetic in the primal compute type T, even when the
# available arrays are narrower shadows. Use the precision policy directly
# when it resolves to T; otherwise widen Reference explicitly.
function compute_policy(::Type{T}, rest::Tuple, arrays::AbstractArray...) where {T}
    p = precision_policy(rest)
    IB.compute_type(isempty(p) ? IB.Reference() : only(p), arrays...) === T && return p
    return (IB.Widened{real(T)}(IB.Reference()),)
end
# The compute type of the primal call of `f` on `arrays`.
primal_type(f, arrays::Tuple, rest::Tuple) =
    IB.compute_type(derivative_algorithm(IB.default_algorithm(f, arrays...), rest), arrays...)
# Accumulate a scalar tangent in the primal precision even when both arrays
# use narrower storage.
function scalar_tangent!(f, arrays::Tuple, rest::Tuple, scalar, old, tangent)
    T = primal_type(f, arrays, rest)
    policy = compute_policy(T, rest, old, tangent)
    for j in axes(tangent, 2)
        IB.axpy!(scalar, view(old, :, j), view(tangent, :, j), policy...)
    end
    return tangent
end

# A widened Reference primal keeps Reference derivatives. Other widened
# primals use Fast in the same compute type, allowing tiled derivatives when
# their operands share a storage type.
widened_derivative(::IB.Widened{<:AbstractFloat,IB.Reference}, ::Type{T}) where {T} =
    IB.Widened{real(T)}(IB.Reference())
widened_derivative(::IB.Widened, ::Type{T}) where {T} = IB.Widened{real(T)}(IB.Fast())

# Sum derivative terms in the widened primal precision, then round the
# completed tangent once into its shadow. A zero coefficient discards the
# previous shadow, which may contain uninitialized elements.
tangent_buffer(::IB.Algorithm, T, shadow, scale) = shadow
function tangent_buffer(::IB.Widened, ::Type{T}, shadow, scale) where {T}
    eltype(shadow) === T && return shadow
    buffer = similar(shadow, T)
    IB.exact_zero(scale) || copyto!(buffer, shadow)
    return buffer
end
function store_tangent!(shadow, buffer)
    shadow === buffer || map!(x -> IB.store_value(eltype(shadow), x), shadow, buffer)
    return shadow
end

# Allocate tangent workspace only when the derivative algorithm requires
# it. This storage belongs to the Enzyme rule, not to a kernel call.
tangent_workspace(alg, bytes) = IB.requires_workspace(alg) ? (zeros(UInt8, bytes()),) : ()

@noinline throw_no_rule(f) =
    throw(ArgumentError("InnerBLAS: $f has no Enzyme rule for this form of the call; " *
                        "the calls on packed operands have none"))

value(x::Annotation) = x.val
value(x) = x
active_array(x) = x isa Dup

# The forward return value for the output array `out`.
function forward_return(config, out::Annotation)
    if out isa Dup
        needs_primal(config) && needs_shadow(config) && return Duplicated(out.val, out.dval)
        needs_shadow(config) && return out.dval
    end
    needs_primal(config) && return out.val
    return nothing
end

# Keep real factors real. Complex multiplication would form 0 * Inf
# in the other component of a nonfinite cotangent.
reverse_beta(T, β) = conj(IB.convert_scalar(:pullback, :β, T, value(β)))

function output_tangent_term(kernel, T, β, C)
    db = β isa Dup ? IB.product_scalar(kernel, :β, T, β.dval) : zero(real(T))
    return db, IB.exact_zero(db) ? nothing : copy(C.val)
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
# Accumulate in the primal compute type. For a real input of a complex
# computation, first build a complex cotangent and project its real part onto
# the input's shadow; converting each intermediate early would lose terms.
function pull_into!(f!, ::Type{T}, S::AbstractArray) where {T}
    if eltype(S) <: Real && T <: Complex
        G = zeros(T, size(S))
        f!(G)
        S .+= real.(G)
    else
        f!(S)
    end
    return S
end
# x projected onto the space of an element of type S: its real part for a
# real S.
project(::Type{S}, x::Number) where {S<:Real} = convert(S, real(x))
project(::Type{S}, x::Number) where {S} = convert(S, x)

# The cotangent of a scalar of the type of `x`: the real part for a real one.
scalar_cotangent(x::Real, g::Number) = oftype(x, real(g))
scalar_cotangent(x::Complex, g::Number) = oftype(x, g)
inner(P::AbstractArray, Q::AbstractArray) = IB.dotc(vec(collect(P)), vec(collect(Q)))
# Dense read-only operands need no ownership copies; wrappers keep the generic path.
inner(P::Array, Q::Array) = IB.dotc(vec(P), vec(Q))

# Save only values needed by a later reverse pass. `overwritten` also covers
# writes after this call, so an input can need a snapshot even though GEMM
# itself only reads it. The old output is needed only for an active β.
function product_tape(overwritten, α, A, B, β, C)
    keepA = overwritten[1] && (active_array(B) || α isa Active) ? copy(value(A)) : nothing
    keepB = overwritten[2] && (active_array(A) || α isa Active) ? copy(value(B)) : nothing
    Cold = β isa Active && C isa Dup ? copy(C.val) : nothing
    return (keepA, keepB, Cold)
end
# A missing snapshot means Enzyme guarantees the original value is still valid.
saved_value(operand, saved) = saved === nothing ? value(operand) : saved
function augmented_array_return(config, C, tape)
    primal = needs_primal(config) ? C.val : nothing
    shadow = needs_shadow(config) && C isa Dup ? C.dval : nothing
    return AugmentedReturn(primal, shadow, tape)
end
# Consume the output cotangent before a reverse rule rescales it for the
# pre-call output. Scalar projection happens after the compute-type dot.
function beta_cotangent(β, Cold, Cbar, T, rest)
    β isa Active || return nothing
    result = IB.dotc(vec(Cold), vec(Cbar), compute_policy(T, rest, Cold, Cbar)...)
    return scalar_cotangent(β.val, result)
end

# The factorizations return the factored array with an integer status. The
# shadow of that tuple holds the shadow of the array; the status has none.
function factor_return(config, A::Annotation, rest::Tuple)
    primal = (A.val, rest...)
    shadow = A isa Dup ? (A.dval, rest...) : nothing
    if needs_shadow(config) && shadow !== nothing
        needs_primal(config) && return Duplicated(primal, shadow)
        return shadow
    end
    needs_primal(config) && return primal
    return nothing
end
function augmented_factor_return(config, A::Annotation, rest::Tuple, tape)
    primal = needs_primal(config) ? (A.val, rest...) : nothing
    shadow = needs_shadow(config) && A isa Dup ? (A.dval, rest...) : nothing
    return AugmentedReturn(primal, shadow, tape)
end
is_lower(u) = u == 'L' || u == 'l'
# Build an independent product in the requested compute type. Derivative
# compositions use the same explicit arithmetic contracts as primal kernels;
# Fast remains an exception to cross-machine bitwise reproducibility.
function ibmul(fa::Char, A::AbstractMatrix, fb::Char, B::AbstractMatrix)
    T = promote_type(eltype(A), eltype(B))
    m = fa == 'N' ? size(A, 1) : size(A, 2)
    n = fb == 'N' ? size(B, 2) : size(B, 1)
    return IB.gemm!(fa, fb, one(real(T)), A, B, zero(real(T)), zeros(T, m, n))
end
# The dense Hermitian matrix of the triangle of M in the type T, with the
# real part of the diagonal.
function hermitian_of(::Type{T}, M::AbstractMatrix, lower::Bool) where {T}
    n = size(M, 1)
    return [i == j ? T(real(M[i, i])) : (lower ? i > j : i < j) ? convert(T, M[i, j]) :
                                        conj(convert(T, M[j, i])) for i in 1:n, j in 1:n]
end
# Store the triangle of W into that of D.
function store_triangle!(D::AbstractMatrix, W::AbstractMatrix, lower::Bool, unit::Bool=false)
    n = size(D, 1)
    for j in 1:n, i in triangle_rows(lower, j, n)
        unit && i == j && continue
        D[i, j] = IB.store_value(eltype(D), W[i, j])
    end
    return D
end

# The strict or full triangle `uplo` of M, zeros elsewhere.
function triangle_copy(M::AbstractMatrix, lower::Bool, unit::Bool)
    k = size(M, 1)
    return [((lower ? i >= j : i <= j) && !(unit && i == j)) ? M[i, j] : zero(eltype(M))
            for i in 1:k, j in 1:k]
end

