# Structured vector derivatives read only the stored triangle and project its diagonal.

# Whether her! or her2! with the scalar `α` returns `A` untouched, imaginary
# diagonal included: a constant α that is exactly zero. An active α follows
# the update, as a dual number with a partial does.
zero_update(α, T) = α isa Const && IB.exact_zero(convert(T, α.val))
# The diagonal of a complex matrix made real; a real matrix is unchanged.
function real_diagonal!(M::AbstractMatrix)
    eltype(M) <: Complex || return M
    for i in 1:minimum(size(M))
        M[i, i] = real(M[i, i])
    end
    return M
end

# The stored triangle and its transpose (adjoint for Hermitian updates)
# contribute twice on the diagonal. The caller projects a Hermitian
# diagonal before either product when the update reads it.
function triangle_sum_product(u::AbstractChar, herm::Bool, A::Matrix{T},
                              v::Vector{T}) where {T<:Union{Float64,ComplexF64}}
    w = Vector{T}(undef, length(v))
    f = herm ? IB.hemv! : IB.symv!
    f(u, 1.0, A, v, 0.0, w)
    @inbounds for i in eachindex(w)
        d = herm ? real(A[i,i]) : A[i,i]
        w[i] += d * v[i]
    end
    return w
end

# Two copies keep both triangular products contiguous for a strided input.
function triangle_sum_product(u::AbstractChar, herm::Bool, Ā::AbstractMatrix,
                              v::AbstractVector)
    w = IB.trmv!(u, 'N', 'N', Ā, copy(v))
    return IB.axpy!(1, IB.trmv!(u, herm ? 'C' : 'T', 'N', Ā, copy(v)), w)
end
# The cotangent of the triangle `u` of A in y = α A x + β y of symv!, or
# hemv! for `herm`, by the default kernels: the rank-two update of syr2! or
# her2! with conj(α), ȳ and x, which counts the diagonal twice; the diagonal
# takes one term, its real part for `herm`. A zero α leaves Ā untouched, as
# the product does not read A: no value of x or ȳ enters Ā.
function symv_cotangent_a!(u::AbstractChar, herm::Bool, α::Number, x::AbstractVector,
                           ȳ::AbstractVector, Ā::AbstractMatrix)
    IB.exact_zero(α) && return Ā
    c = conj(α)
    diagonal = map(eachindex(x)) do i
        g = c * ȳ[i] * conj(x[i])
        Ā[i, i] + (herm ? real(g) : g)
    end
    herm ? IB.her2!(u, c, ȳ, x, Ā) : IB.syr2!(u, c, ȳ, x, Ā)
    for i in eachindex(x)
        Ā[i, i] = diagonal[i]
    end
    return Ā
end

for (f, fm, fa, fb, fr, fr2, herm) in
    ((:symv!, :symm!, :symm_pullback_a!, :symm_pullback_b!, :syr!, :syr2!, false),
     (:hemv!, :hemm!, :hemm_pullback_a!, :hemm_pullback_b!, :her!, :her2!, true))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, A, x, β,
                                     y::Annotation{<:AbstractVector}, rest::Annotation...)
            u = uplo.val
            if y isa Dup
                precision = precision_algorithm(rest)
                Tc = IB.compute_type(precision, value(A), value(x), y.val)
                dy = tangent_buffer(precision, Tc, y.dval, value(β))
                yold = β isa Dup ? copy(y.val) : nothing
                s = value(β)
                if A isa Dup
                    IB.$f(u, value(α), A.dval, value(x), s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                if x isa Dup
                    IB.$f(u, value(α), value(A), x.dval, s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                if α isa Dup
                    IB.$f(u, α.dval, value(A), value(x), s, dy, precision_policy(rest)...)
                    s = one(s)
                end
                !(A isa Dup) && !(x isa Dup) && !(α isa Dup) && IB.$f(u, zero(value(α)), value(A), value(x), s, dy, precision_policy(rest)...)
                T = IB.compute_type(precision_algorithm(rest), value(A), value(x), y.val)
                β isa Dup && IB.axpy!(β.dval, yold, dy, compute_policy(T, rest, yold, dy)...)
                store_tangent!(y.dval, dy)
            end
            primal_call() do
                IB.$f(u, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
            end
            return forward_return(config, y)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, A, x, β,
                                              y::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[4] && (active_array(x) || α isa Active) ? copy(value(A)) : nothing
            keepx = ow[5] && (active_array(A) || α isa Active) ? copy(value(x)) : nothing
            yold = β isa Active && y isa Dup ? copy(y.val) : nothing
            IB.$f(uplo.val, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
            primal = needs_primal(config) ? y.val : nothing
            shadow = needs_shadow(config) && y isa Dup ? y.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, keepx, yold))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, α, A, x, β,
                                     y::Annotation{<:AbstractVector}, rest::Annotation...)
            keepA, keepx, yold = tape
            dα = α isa Active ? zero(α.val) : nothing
            dβ = β isa Active ? zero(β.val) : nothing
            y isa Dup || return (nothing, dα, nothing, nothing, dβ, nothing,
                                        map(_ -> nothing, rest)...)
            Av = keepA === nothing ? value(A) : keepA
            xv = keepx === nothing ? value(x) : keepx
            u = uplo.val
            ȳ = y.dval
            T = IB.compute_type(precision_algorithm(rest), Av, xv, ȳ)
            if α isa Active
                P = IB.$f(u, one(real(T)), Av, xv, zero(real(T)), zeros(T, length(ȳ)), precision_policy(rest)...)
                dα = scalar_cotangent(α.val, IB.dotc(P, ȳ, precision_policy(rest)...))
            end
            β isa Active &&
                (dβ = scalar_cotangent(β.val, IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)))
            n = length(ȳ)
            # A complex symmetric product has no default kernel for conj(A) ȳ.
            if ($herm || T <: Real) &&
               direct_cotangents(T, rest, Av, xv, ȳ, (A isa Dup ? (A.dval,) : ())...,
                                 (x isa Dup ? (x.dval,) : ())...)
                αT = convert(T, value(α))
                A isa Dup && symv_cotangent_a!(u, $herm && T <: Complex, αT, xv, ȳ, A.dval)
                x isa Dup && IB.$f(u, conj(αT), Av, ȳ, one(real(T)), x.dval)
                IB.scal!(conj(convert(T, value(β))), ȳ)
                return (nothing, dα, nothing, nothing, dβ, nothing,
                        map(_ -> nothing, rest)...)
            end
            alg = precision_algorithm(rest)
            alg isa IB.Reference && (alg = default_pullback(IB.$f, T, (Av, xv, ȳ), rest))
            ws = zeros(UInt8, IB.symm_pullback_workspace_size(T, 'L', n, 1, alg))
            A isa Dup && pull_into!(T, A.dval) do Ā
                IB.$fa('L', u, value(α), as_column(xv), as_column(ȳ), one(real(T)), Ā, ws, alg)
            end
            x isa Dup && pull_into!(T, as_column(x.dval)) do X̄
                IB.$fb('L', u, value(α), Av, as_column(ȳ), one(real(T)), X̄, ws, alg)
            end
            IB.scal!(conj(convert(T, value(β))), ȳ, compute_policy(T, rest, ȳ)...)
            return (nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
        end

        # The rank-one update of a triangle: syr!/her!, as syrk!/herk! of one column.
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$fr)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, x,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            u = uplo.val
            if A isa Dup
                precision = precision_algorithm(rest)
                Tc = IB.compute_type(precision, value(x), A.val)
                dA = tangent_buffer(precision, Tc, A.dval, 1)
                # dA += α (dx op(x) + x op(dx)) + dα x op(x) on the triangle.
                x isa Dup && IB.$fr2(u, value(α), x.dval, value(x), dA, precision_policy(rest)...)
                α isa Dup && IB.$fr(u, α.dval, value(x), dA, precision_policy(rest)...)
                if $herm
                    T = IB.compute_type(precision_algorithm(rest), value(x), A.val)
                    zero_update(α, T) || real_diagonal!(dA)
                end
                dA === A.dval || store_triangle!(A.dval, dA, is_lower(u))
            end
            primal_call(() -> IB.$fr(u, value(α), value(x), A.val, map(value, rest)...))
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$fr)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, x,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            keepx = overwritten(config)[4] ? copy(value(x)) : nothing
            IB.$fr(uplo.val, value(α), value(x), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Dup ? A.dval : nothing
            return AugmentedReturn(primal, shadow, keepx)
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$fr)}, dret, keepx,
                                     uplo::Const{<:AbstractChar}, α, x,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            dα = α isa Active ? zero(α.val) : nothing
            A isa Dup || return (nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            u = uplo.val
            lower = is_lower(u)
            Ā = A.dval
            T = IB.compute_type(precision_algorithm(rest), xv, Ā)
            hc = $herm && T <: Complex
            # The update reads the real part of a Hermitian diagonal.
            hc && !zero_update(α, T) && real_diagonal!(Ā)
            n = length(xv)
            if α isa Active
                P = zeros(T, n, n)
                IB.$fr(u, one(real(T)), convert(Vector{T}, xv), P, precision_policy(rest)...)
                g = triangle_inner(P, Ā, lower, hc)
                # The α of her! is real, also when a complex number carries it.
                dα = scalar_cotangent(α.val, hc ? real(g) : g)
            end
            if x isa Dup && direct_cotangents(T, rest, xv, Ā, x.dval)
                # x̄ += conj(α) (Ct + Ctᵀ) conj(x), or α (Ct + Ctᴴ) x for her!.
                s = triangle_sum_product(u, hc, Ā, hc ? xv : conj(xv))
                IB.axpy!(hc ? real(convert(T, value(α))) : conj(convert(T, value(α))), s, x.dval)
            elseif x isa Dup
                alg = precision_algorithm(rest)
                ws = zeros(UInt8, IB.syrk_pullback_workspace_size(T, n, 1, alg))
                pb = hc ? IB.herk_pullback! : IB.syrk_pullback!
                pull_into!(T, as_column(x.dval)) do X̄
                    pb(u, 'N', value(α), as_column(xv), Ā, one(real(T)), X̄, ws, alg)
                end
            end
            return (nothing, dα, nothing, nothing, map(_ -> nothing, rest)...)
        end

        # The rank-two update of a triangle: syr2!/her2!, as syr2k!/her2k! of
        # one column each.
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$fr2)}, ::Type,
                                     uplo::Const{<:AbstractChar}, α, x, y,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            u = uplo.val
            if A isa Dup
                precision = precision_algorithm(rest)
                Tc = IB.compute_type(precision, value(x), value(y), A.val)
                dA = tangent_buffer(precision, Tc, A.dval, 1)
                x isa Dup && IB.$fr2(u, value(α), x.dval, value(y), dA, precision_policy(rest)...)
                y isa Dup && IB.$fr2(u, value(α), value(x), y.dval, dA, precision_policy(rest)...)
                α isa Dup && IB.$fr2(u, α.dval, value(x), value(y), dA, precision_policy(rest)...)
                if $herm
                    T = IB.compute_type(precision_algorithm(rest), value(x), value(y), A.val)
                    zero_update(α, T) || real_diagonal!(dA)
                end
                dA === A.dval || store_triangle!(A.dval, dA, is_lower(u))
            end
            primal_call() do
                IB.$fr2(u, value(α), value(x), value(y), A.val, map(value, rest)...)
            end
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$fr2)},
                                              ::Type, uplo::Const{<:AbstractChar}, α, x, y,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[4] ? copy(value(x)) : nothing
            keepy = ow[5] ? copy(value(y)) : nothing
            IB.$fr2(uplo.val, value(α), value(x), value(y), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Dup ? A.dval : nothing
            return AugmentedReturn(primal, shadow, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$fr2)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, α, x, y,
                                     A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            keepx, keepy = tape
            dα = α isa Active ? zero(α.val) : nothing
            A isa Dup || return (nothing, dα, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            lower = is_lower(uplo.val)
            Ā = A.dval
            T = IB.compute_type(precision_algorithm(rest), xv, yv, Ā)
            hc = $herm && T <: Complex
            # The update reads the real part of a Hermitian diagonal.
            hc && !zero_update(α, T) && real_diagonal!(Ā)
            αv = convert(T, value(α))
            if !(α isa Active) &&
               direct_cotangents(T, rest, xv, yv, Ā, (x isa Dup ? (x.dval,) : ())...,
                                 (y isa Dup ? (y.dval,) : ())...)
                # x̄ += conj(α) (Ct + op(Ct)) op(y) and ȳ += α₂ (Ct + op(Ct)) op(x),
                # with α₂ = α for her2! and conj(α) for syr2!, and op the
                # conjugate for syr2!.
                u = uplo.val
                x isa Dup && IB.axpy!(conj(αv), triangle_sum_product(u, hc, Ā, hc ? yv : conj(yv)),
                                      x.dval)
                y isa Dup && IB.axpy!(hc ? αv : conj(αv),
                                      triangle_sum_product(u, hc, Ā, hc ? xv : conj(xv)), y.dval)
                return (nothing, dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
            end
            Ct = triangle_cotangent(T, Ā, lower, hc)
            f1, f2 = rank_2k_flags('N', hc)
            α₂ = hc ? conj(αv) : αv
            X, Y = as_column(convert(Vector{T}, xv)), as_column(convert(Vector{T}, yv))
            if α isa Active
                P1 = IB.gemm!(f1, f2, one(real(T)), X, Y, zero(real(T)), zeros(T, size(Ā)), precision_policy(rest)...)
                P2 = IB.gemm!(f1, f2, one(real(T)), Y, X, zero(real(T)), zeros(T, size(Ā)), precision_policy(rest)...)
                g = hc ? inner(P1, Ct) + conj(inner(P2, Ct)) : inner(P1, Ct) + inner(P2, Ct)
                dα = scalar_cotangent(α.val, g)
            end
            rank_2k_cotangents!(f1, f2, αv, α₂, X, Y, Ct,
                                x isa Dup ? as_column(x.dval) : nothing,
                                y isa Dup ? as_column(y.dval) : nothing, precision_algorithm(rest))
            return (nothing, dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

