# Matrix-vector derivatives use matrix products with vectors treated as columns.

# The flags of gemv! as for a one-column gemm!, and the vectors as columns.
as_column(v::AbstractVector) = reshape(v, length(v), 1)
# The compute type T of a call of `f` with the algorithm in `rest` or its
# default, and the algorithm of the matrix pullbacks that computes in T: the
# reference algorithm, widened to T when the call widens, and for a default
# call of a product or a solve on arrays of one BLAS type the default of
# gemm!, which the pullbacks of gemm!, symm! and trsm! take as their rules do.
function pullback_algorithm(f, arrays::Tuple, rest::Tuple)
    alg = derivative_algorithm(IB.default_algorithm(f, arrays...), rest)
    T = IB.compute_type(alg, arrays...)
    alg isa IB.Widened && return T, IB.Widened{real(T)}(IB.Reference())
    return T, default_pullback(f, T, arrays, rest)
end
const DefaultPullbackKernel = Union{typeof(IB.gemv!),typeof(IB.gemv_batch!),typeof(IB.trsv!),
                                    typeof(IB.trsv_batch!),typeof(IB.symv!),typeof(IB.hemv!)}
default_pullback(f, ::Type, arrays::Tuple, rest::Tuple) = IB.Reference()
function default_pullback(::DefaultPullbackKernel, ::Type{T}, arrays::Tuple,
                          rest::Tuple) where {T}
    explicit = !isempty(rest) && last(rest).val isa IB.Algorithm
    uniform = IB.uniform_blas(T, arrays...)
    return !explicit && uniform ? IB.default_gemm(T) : IB.Reference()
end
# Whether a reverse rule computes its cotangents with the default level 2
# kernels directly: a call without an algorithm, or with `Fast`, which is
# the algorithm of such a call, on arrays of one BLAS type `T`. Other calls
# take the matrix pullbacks on one column.
function direct_cotangents(::Type{T}, rest::Tuple, arrays::AbstractArray...) where {T}
    explicit = !isempty(rest) && last(rest).val isa IB.Algorithm &&
               !(last(rest).val isa IB.Fast)
    return !explicit && IB.uniform_blas(T, arrays...)
end
# Ā[i, j] += a[i] b[j] on the triangle of Ā, without the diagonal for `unit`.
function triangle_rank_one!(Ā::AbstractMatrix, lower::Bool, unit::Bool, a::AbstractVector,
                            b::AbstractVector)
    n = length(a)
    for j in 1:n
        rows = lower ? ((j + unit):n) : (1:(j - unit))
        isempty(rows) || IB.axpy!(b[j], view(a, rows), view(Ā, rows, j))
    end
    return Ā
end
# The cotangents of x = op(A) x, trmv!, by the default kernels: the triangle
# of Ā takes the outer product of x̄ and the x before the call, and x̄
# becomes op(A)ᴴ x̄. `Ā === nothing` for a constant A.
function trmv_cotangents!(u::AbstractChar, t::AbstractChar, d::AbstractChar,
                          A::AbstractMatrix, xold, Ā, x̄::AbstractVector)
    lower, unit = is_lower(u), d == 'U' || d == 'u'
    plain, transposed = t == 'N' || t == 'n', t == 'T' || t == 't'
    if Ā !== nothing
        if plain
            triangle_rank_one!(Ā, lower, unit, x̄, conj(xold))
        elseif transposed
            triangle_rank_one!(Ā, lower, unit, conj(xold), x̄)
        else
            triangle_rank_one!(Ā, lower, unit, xold, conj(x̄))
        end
    end
    if transposed && eltype(x̄) <: Complex
        # op(A)ᴴ = conj(A): conj(A conj(x̄)).
        conj!(x̄)
        IB.trmv!(u, 'N', d, A, x̄)
        conj!(x̄)
    else
        IB.trmv!(u, plain ? 'C' : 'N', d, A, x̄)
    end
    return x̄
end

function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.gemv!)}, ::Type,
                             trans::Const{<:AbstractChar}, α, A, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    t = trans.val
    T, tangent_alg = pullback_algorithm(IB.gemv!, (value(A), value(x), y.val), rest)
    policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
    if y isa Dup
        dy = tangent_buffer(tangent_alg, T, y.dval, value(β))
        db, yold = output_tangent_term(:gemv!, T, β, y)
        s = value(β)
        if A isa Dup
            IB.gemv!(t, value(α), A.dval, value(x), s, dy, policy...)
            s = one(s)
        end
        if x isa Dup
            IB.gemv!(t, value(α), value(A), x.dval, s, dy, policy...)
            s = one(s)
        end
        if α isa Dup
            IB.gemv!(t, α.dval, value(A), value(x), s, dy, policy...)
            s = one(s)
        end
        !(A isa Dup) && !(x isa Dup) && !(α isa Dup) && IB.gemv!(t, zero(value(α)), value(A), value(x), s, dy, policy...)
        yold !== nothing && IB.axpy!(db, yold, dy, compute_policy(T, rest, yold, dy)...)
        store_tangent!(y.dval, dy)
    end
    primal_call() do
        IB.gemv!(t, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
    end
    return forward_return(config, y)
end
function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.gemv!)}, ::Type,
                                      trans::Const{<:AbstractChar}, α, A, x, β,
                                      y::Annotation{<:AbstractVector}, rest::Annotation...)
    ow = overwritten(config)
    keepA = ow[4] && (active_array(x) || α isa Active) ? copy(value(A)) : nothing
    keepx = ow[5] && (active_array(A) || α isa Active) ? copy(value(x)) : nothing
    yold = β isa Active && y isa Dup ? copy(y.val) : nothing
    IB.gemv!(trans.val, value(α), value(A), value(x), value(β), y.val, map(value, rest)...)
    primal = needs_primal(config) ? y.val : nothing
    shadow = needs_shadow(config) && y isa Dup ? y.dval : nothing
    return AugmentedReturn(primal, shadow, (keepA, keepx, yold))
end
function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.gemv!)}, dret, tape,
                             trans::Const{<:AbstractChar}, α, A, x, β,
                             y::Annotation{<:AbstractVector}, rest::Annotation...)
    keepA, keepx, yold = tape
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    y isa Dup || return (nothing, dα, nothing, nothing, dβ, nothing,
                                map(_ -> nothing, rest)...)
    Av = keepA === nothing ? value(A) : keepA
    xv = keepx === nothing ? value(x) : keepx
    t = uppercase(trans.val)
    ȳ = y.dval
    T, alg = pullback_algorithm(IB.gemv!, (Av, xv, y.val), rest)
    if α isa Active
        P = IB.gemv!(t, one(real(T)), Av, xv, zero(real(T)), zeros(T, length(ȳ)))
        dα = scalar_cotangent(α.val, IB.dotc(P, ȳ))
    end
    if β isa Active
        beta_inner = IB.dotc(yold, ȳ, compute_policy(T, rest, yold, ȳ)...)
        dβ = scalar_cotangent(β.val, beta_inner)
    end
    # The cotangents of A and x: those of gemm! with x and y as columns.
    m, n = length(ȳ), length(xv)
    if A isa Dup || x isa Dup
        ws = zeros(UInt8, IB.gemm_pullback_workspace_size(T, m, 1, n, alg))
        A isa Dup && pull_into!(T, A.dval) do Ā
            IB.gemm_pullback_a!(t, 'N', value(α), as_column(xv), as_column(ȳ), one(real(T)), Ā,
                                ws, alg)
        end
        x isa Dup && pull_into!(T, x.dval) do x̄
            IB.gemm_pullback_b!(t, 'N', value(α), Av, as_column(ȳ), one(real(T)),
                                as_column(x̄), ws, alg)
        end
    end
    scale_matrix!(T, reverse_beta(T, β), as_column(ȳ))
    return (nothing, dα, nothing, nothing, dβ, nothing, map(_ -> nothing, rest)...)
end

# The cotangents of A += α x op(y), op the conjugate for gerc!, for the
# cotangent Ā and α as the primal computes with it (`primal_scalar`): with
# q = op(y), x̄ += conj(α) Ā conj(q) and ȳ the cotangent of y through q,
# α Āᴴ x for gerc! and its conjugate otherwise, for the shadows that are not
# `nothing`; returns dotc(x, Ā conj(q)), the cotangent of α before its real
# part. α scales the products of Ā after them, so that `gemv!` does not
# convert it to a narrower type.
function rank_one_cotangents!(conj_y::Bool, α::Number, xv::AbstractVector, yv::AbstractVector,
                              Ā::AbstractMatrix, x̄, ȳ, alg::IB.Algorithm=IB.Reference())
    T = IB.compute_type(alg, xv, yv, Ā)
    policy = alg isa IB.Widened ? (alg,) : ()
    yq = conj_y ? yv : conj.(yv)
    u = IB.gemv!('N', one(real(T)), Ā, convert(Vector{T}, yq), zero(real(T)),
                 zeros(T, length(xv)), policy...)
    x̄ === nothing || accumulate!(x̄, conj(α), u, alg)
    if ȳ !== nothing
        w = IB.gemv!('C', one(real(T)), Ā, convert(Vector{T}, xv), zero(real(T)),
                     zeros(T, length(yv)), policy...)
        conj_y ? accumulate!(ȳ, α, w, alg) : add_scaled!(ȳ, conj(α), w, true, alg)
    end
    return IB.dotc(xv, u, policy...)
end

for (f, conj_y) in ((:ger!, false), (:geru!, false), (:gerc!, true))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type, α, x,
                                     y, A::Annotation{<:AbstractMatrix}, rest::Annotation...)
            if A isa Dup
                precision = precision_algorithm(rest)
                Tc = IB.compute_type(precision, value(x), value(y), A.val)
                dA = tangent_buffer(precision, Tc, A.dval, 1)
                # dA += dα x op(y) + α dx op(y) + α x op(dy).
                x isa Dup && IB.$f(value(α), x.dval, value(y), dA, precision_policy(rest)...)
                y isa Dup && IB.$f(value(α), value(x), y.dval, dA, precision_policy(rest)...)
                α isa Dup && IB.$f(α.dval, value(x), value(y), dA, precision_policy(rest)...)
                store_tangent!(A.dval, dA)
            end
            primal_call() do
                IB.$f(value(α), value(x), value(y), A.val, map(value, rest)...)
            end
            return forward_return(config, A)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, α, x, y,
                                              A::Annotation{<:AbstractMatrix},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepx = ow[3] && (active_array(y) || α isa Active) ? copy(value(x)) : nothing
            keepy = ow[4] && (active_array(x) || α isa Active) ? copy(value(y)) : nothing
            IB.$f(value(α), value(x), value(y), A.val, map(value, rest)...)
            primal = needs_primal(config) ? A.val : nothing
            shadow = needs_shadow(config) && A isa Dup ? A.dval : nothing
            return AugmentedReturn(primal, shadow, (keepx, keepy))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape, α,
                                     x, y, A::Annotation{<:AbstractMatrix},
                                     rest::Annotation...)
            keepx, keepy = tape
            dα = α isa Active ? zero(α.val) : nothing
            A isa Dup || return (dα, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            xv = keepx === nothing ? value(x) : keepx
            yv = keepy === nothing ? value(y) : keepy
            arrays = (value(x), value(y), A.val)
            αp = primal_scalar(IB.$f, value(α), arrays, arrays, rest)
            g = rank_one_cotangents!($conj_y, αp, xv, yv, A.dval, shadow_or_zero(x),
                                     shadow_or_zero(y), precision_algorithm(rest))
            α isa Active && (dα = scalar_cotangent(α.val, g))
            return (dα, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

# The tangent dx = op(A)⁻¹ (dx - op(dA) x) of the solution x of trsv!, with
# dA = nothing for a constant A. A shadow narrower than the compute type T
# takes the right-hand side and the solve in T and stores the result once: a
# narrower shadow would round, overflow or underflow the terms before the
# solve.
function trsv_tangent!(::Type{T}, u, t, d, A, dA, x, dx, policy) where {T}
    R = eltype(dx) === T ? dx : copyto!(similar(dx, T), dx)
    dA === nothing ||
        (R .-= IB.trmv!(u, t, 'N', triangle_copy(dA, is_lower(u), d == 'U' || d == 'u'),
                        copyto!(similar(x, T), x), policy...))
    IB.trsv!(u, t, d, A, R, policy...)
    R === dx || copyto!(dx, R)
    return dx
end

for (f, fm, pb) in ((:trsv!, :trsm!, :trsm_pullback!), (:trmv!, :trmm!, :trmm_pullback!))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     diag::Const{<:AbstractChar}, A,
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            u, t, d = uplo.val, trans.val, diag.val
            xold = $(f === :trmv!) && x isa Dup && A isa Dup ? copy(x.val) :
                   nothing
            primal_call(() -> IB.$f(u, t, d, value(A), x.val, map(value, rest)...))
            if x isa Dup
                dx = x.dval
                T, tangent_alg = pullback_algorithm(IB.$f, (value(A), x.val), rest)
                policy = tangent_alg isa IB.Widened ? (tangent_alg,) : ()
                lower, unit = is_lower(u), d == 'U' || d == 'u'
                if $(f === :trsv!)
                    # dx = op(A)⁻¹ (dx - op(dA) x).
                    trsv_tangent!(T, u, t, d, value(A), A isa Dup ? A.dval : nothing,
                                  x.val, dx, policy)
                else
                    # dx = op(A) dx + op(dA) x, with the x before the call.
                    work = tangent_buffer(tangent_alg, T, dx, 1)
                    IB.trmv!(u, t, d, value(A), work, policy...)
                    A isa Dup &&
                        (work .+= IB.trmv!(u, t, 'N', triangle_copy(A.dval, lower, unit),
                                          convert(Vector{T}, xold), policy...))
                    store_tangent!(dx, work)
                end
            end
            return forward_return(config, x)
        end
        function EnzymeRules.augmented_primal(config::Rev1, ::Const{typeof(IB.$f)},
                                              ::Type, uplo::Const{<:AbstractChar},
                                              trans::Const{<:AbstractChar},
                                              diag::Const{<:AbstractChar}, A,
                                              x::Annotation{<:AbstractVector},
                                              rest::Annotation...)
            ow = overwritten(config)
            keepA = ow[5] && x isa Dup ? copy(value(A)) : nothing
            # trmv! reads the x before the call, trsv! the solution.
            xold = $(f === :trmv!) && A isa Dup && x isa Dup ? copy(x.val) :
                   nothing
            IB.$f(uplo.val, trans.val, diag.val, value(A), x.val, map(value, rest)...)
            xsol = $(f === :trsv!) && ow[6] && A isa Dup && x isa Dup ?
                   copy(x.val) : nothing
            primal = needs_primal(config) ? x.val : nothing
            shadow = needs_shadow(config) && x isa Dup ? x.dval : nothing
            return AugmentedReturn(primal, shadow, (keepA, xold, xsol))
        end
        function EnzymeRules.reverse(config::Rev1, ::Const{typeof(IB.$f)}, dret, tape,
                                     uplo::Const{<:AbstractChar}, trans::Const{<:AbstractChar},
                                     diag::Const{<:AbstractChar}, A,
                                     x::Annotation{<:AbstractVector}, rest::Annotation...)
            keepA, xold, xsol = tape
            x isa Dup || return (nothing, nothing, nothing, nothing, nothing,
                                        map(_ -> nothing, rest)...)
            Av = keepA === nothing ? value(A) : keepA
            u, t, d = uplo.val, trans.val, diag.val
            if $(f === :trmv!) && direct_cotangents(eltype(x.dval), rest, Av, x.dval,
                                                    (A isa Dup ? (A.dval, xold) : ())...)
                trmv_cotangents!(u, t, d, Av, xold, A isa Dup ? A.dval : nothing, x.dval)
                return (nothing, nothing, nothing, nothing, nothing,
                        map(_ -> nothing, rest)...)
            end
            T, alg = pullback_algorithm(IB.$f, (Av, x.dval), rest)
            n = length(x.dval)
            x̄ = as_column(x.dval)
            if $(f === :trsv!)
                ws = zeros(UInt8, IB.trsm_pullback_workspace_size(T, 'L', n, 1, alg))
            else
                ws = zeros(UInt8, IB.trmm_pullback_workspace_size(T, 'L', n, 1, alg))
            end
            if A isa Dup
                # trmv! reads the x before the call, trsv! the solution.
                X = as_column($(f === :trsv!) ? (xsol === nothing ? x.val : xsol) :
                              (xold === nothing ? x.val : xold))
                pull_into!(T, A.dval) do Ā
                    IB.$pb('L', u, t, d, one(real(T)), Av, X, x̄, one(real(T)), Ā, ws, alg)
                end
            elseif $(f === :trsv!)
                # A constant A takes the cotangent of x alone.
                IB.trsm_cotangent_b!('L', u, t, d, one(real(T)), Av, x̄, ws, alg)
            else
                trmm_cotangent_b!(T, 'L', u, t, d, one(real(T)), Av, x̄,
                                  zeros(UInt8, IB.trmm_workspace_size(T, 'L', n, 1, alg)), alg)
            end
            return (nothing, nothing, nothing, nothing, nothing, map(_ -> nothing, rest)...)
        end
    end
end

