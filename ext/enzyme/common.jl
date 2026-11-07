# The algorithm of a call: the last argument when it is one, and the
# default otherwise; the derivative kernels run with it. `Tuned()` stands
# for a schedule of the primal call that the pullbacks do not take: the
# derivative kernels run the default, which computes in the same type. For
# the same reason they run `Fast` with a profile as `Fast()` with its
# thresholds.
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
# The policy of a derivative kernel on `arrays` that computes in the primal
# compute type T: that of `precision_policy`, or the reference widened to T
# when the arrays alone give a narrower type, as the shadow of a narrow
# output does for a wider operand.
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

# The algorithm of the derivative products of a widened primal in the compute
# type T: the widened reference for a widened reference primal, and otherwise
# `Widened{real(T)}(Fast())`, which takes the tiled or vectorized kernels of
# the compute type for operands of one storage type.
widened_derivative(::IB.Widened{<:AbstractFloat,IB.Reference}, ::Type{T}) where {T} =
    IB.Widened{real(T)}(IB.Reference())
widened_derivative(::IB.Widened, ::Type{T}) where {T} = IB.Widened{real(T)}(IB.Fast())

# The workspace argument of the tangent calls of a forward rule: a new
# workspace of `bytes()` bytes when the algorithm of the call requires one,
# and none otherwise.
tangent_workspace(alg, bytes) = IB.requires_workspace(alg) ? (zeros(UInt8, bytes()),) : ()

@noinline throw_no_rule(f) =
    throw(ArgumentError("InnerBLAS: $f has no Enzyme rule for this form of the call; " *
                        "the calls on packed operands have none"))

value(x::Annotation) = x.val
value(x) = x
active_array(x) = x isa Duplicated

# The forward return value for the output array `out`.
function forward_return(config, out::Annotation)
    if out isa Duplicated
        needs_primal(config) && needs_shadow(config) && return Duplicated(out.val, out.dval)
        needs_shadow(config) && return out.dval
    end
    needs_primal(config) && return out.val
    return nothing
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
# Run the pullback kernel `f!`, which accumulates the cotangent of the shadow
# S in the compute type T: into S itself, or, for a real S of a complex
# computation, into a complex zero array whose real part S then takes, the
# projection of the cotangent onto the real input space.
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

function product_tape(overwritten, α, A, B, β, C)
    keepA = overwritten[1] && (active_array(B) || α isa Active) ? copy(value(A)) : nothing
    keepB = overwritten[2] && (active_array(A) || α isa Active) ? copy(value(B)) : nothing
    Cold = β isa Active && C isa Duplicated ? copy(C.val) : nothing
    return (keepA, keepB, Cold)
end
saved_value(operand, saved) = saved === nothing ? value(operand) : saved
function augmented_array_return(config, C, tape)
    primal = needs_primal(config) ? C.val : nothing
    shadow = needs_shadow(config) && C isa Duplicated ? C.dval : nothing
    return AugmentedReturn(primal, shadow, tape)
end
function beta_cotangent(β, Cold, Cbar, T, rest)
    β isa Active || return nothing
    result = IB.dotc(vec(Cold), vec(Cbar), compute_policy(T, rest, Cold, Cbar)...)
    return scalar_cotangent(β.val, result)
end

# The factorizations return the factored array with an integer status. The
# shadow of that tuple holds the shadow of the array; the status has none.
function factor_return(config, A::Annotation, rest::Tuple)
    primal = (A.val, rest...)
    shadow = A isa Duplicated ? (A.dval, rest...) : nothing
    if needs_shadow(config) && shadow !== nothing
        needs_primal(config) && return Duplicated(primal, shadow)
        return shadow
    end
    needs_primal(config) && return primal
    return nothing
end
function augmented_factor_return(config, A::Annotation, rest::Tuple, tape)
    primal = needs_primal(config) ? (A.val, rest...) : nothing
    shadow = needs_shadow(config) && A isa Duplicated ? (A.dval, rest...) : nothing
    return AugmentedReturn(primal, shadow, tape)
end
is_lower(u) = u == 'L' || u == 'l'
# op(A) op(B) by gemm! into a new matrix, so that the tangents of the rules
# have the bits of the package's kernels on every machine.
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
        D[i, j] = W[i, j]
    end
    return D
end

# The strict or full triangle `uplo` of M, zeros elsewhere.
function triangle_copy(M::AbstractMatrix, lower::Bool, unit::Bool)
    k = size(M, 1)
    return [((lower ? i >= j : i <= j) && !(unit && i == j)) ? M[i, j] : zero(eltype(M))
            for i in 1:k, j in 1:k]
end

