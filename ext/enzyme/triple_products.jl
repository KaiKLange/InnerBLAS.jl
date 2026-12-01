# Composition derivatives retain structured factors and apply the product rule.

# The triple products update a region of C, all of it or a triangle, with
# α P + β C, where P is a sum of chains: products of up to four factors,
# each a matrix of an argument under the flag op ('N', 'T' or 'C'). The
# kind of a factor gives its matrix: :plain the argument, :sym and :herm
# the symmetric and Hermitian matrices of its triangle, :diag the diagonal
# matrix of a vector, :tri its triangle and :invtri the inverse of its
# triangle. A chain carries α or, for he2cong!, conj(α). The rules form
# snapshots of the factors, retaining diagonals and triangular inverses as
# weighting and solve operations, and differentiate the chains by the
# product rule; their bits do not depend on the association
# of the triple product, which a derivative does not need to reproduce.
struct ChainFactor{A}
    op::Char
    kind::Symbol
    src::A
    lower::Bool
end
ChainFactor(op::Char, kind::Symbol, src) = ChainFactor(op, kind, src, false)

struct Region
    full::Bool
    lower::Bool
    herm::Bool
end

function symmetric_of(::Type{T}, M::AbstractMatrix, lower::Bool) where {T}
    n = size(M, 1)
    return [(lower ? i >= j : i <= j) ? convert(T, M[i, j]) : convert(T, M[j, i])
            for i in 1:n, j in 1:n]
end

# An inverse is saved as its triangular factor and applied by a solve.
# No element access is defined: products must use chain_multiply.
struct InverseTriangle{T,M<:AbstractMatrix{T}} <: AbstractMatrix{T}
    matrix::M
    lower::Bool
    op::Char
end
Base.size(V::InverseTriangle) = size(V.matrix)
Base.size(V::InverseTriangle, d::Integer) = size(V.matrix, d)

function factor_matrix(::Type{T}, kind::Symbol, M, lower::Bool) where {T}
    kind === :plain && return Matrix{T}(M)
    kind === :sym && return symmetric_of(T, M, lower)
    kind === :herm && return hermitian_of(T, M, lower)
    kind === :diag && return Diagonal(Vector{T}(M))
    W = Matrix{T}(triangle_copy(M, lower, false))
    return kind === :tri ? W : InverseTriangle(W, lower, 'N')
end

# Transpose and conjugation commute; XOR composes their two flags.
operation_bits(op::Char) = op == 'N' ? 0 : op == 'T' ? 1 : op == 'C' ? 3 : 2
compose_operation(a::Char, b::Char) =
    ('N', 'T', 'J', 'C')[xor(operation_bits(a), operation_bits(b)) + 1]
op_copy(op::Char, V::InverseTriangle) =
    InverseTriangle(V.matrix, V.lower, compose_operation(op, V.op))
op_copy(op::Char, D::Diagonal) = Diagonal(op == 'C' ? conj.(D.diag) : copy(D.diag))
op_view(op::Char, M::AbstractMatrix) =
    op == 'N' ? M : op == 'T' ? transpose(M) : adjoint(M)

function inverse_apply!(side::Char, V::InverseTriangle, op::Char, X::AbstractMatrix)
    flag = compose_operation(op, V.op)
    # A conjugate-only solve is conjugate(solve(A, conjugate(X))).
    flag == 'J' && (X .= conj.(X))
    IB.trsm!(side, V.lower ? 'L' : 'U', flag == 'J' ? 'N' : flag,
             'N', one(real(eltype(X))), V.matrix, X)
    flag == 'J' && (X .= conj.(X))
    return X
end

# Retain structure until a product needs a dense result. Diagonal weighting
# uses the same converted element operation as the weighted primal kernels.
function chain_multiply(fa::Char, A::AbstractMatrix, fb::Char, B::AbstractMatrix)
    T = promote_type(eltype(A), eltype(B))
    if A isa InverseTriangle && B isa InverseTriangle
        # Two inverse factors have no elements to read: the solve of B on the
        # identity gives op(B), then the solve of A.
        E = zeros(T, size(B))
        for i in axes(E, 1)
            E[i, i] = one(T)
        end
        return inverse_apply!('L', A, fa, inverse_apply!('L', B, fb, E))
    elseif A isa InverseTriangle
        return inverse_apply!('L', A, fa, Matrix{T}(op_view(fb, B)))
    elseif B isa InverseTriangle
        return inverse_apply!('R', B, fb, Matrix{T}(op_view(fa, A)))
    elseif A isa Diagonal
        d = fa == 'C' ? conj.(A.diag) : A.diag
        V = op_view(fb, B)
        P = Matrix{T}(undef, size(V))
        IB.weighted_copy!(P, d, IB.NoTrans(), V, size(P, 1), size(P, 2))
        return P
    elseif B isa Diagonal
        d = fb == 'C' ? conj.(B.diag) : B.diag
        V = op_view(fa, A)
        P = Matrix{T}(undef, size(V))
        IB.weighted_copy!(transpose(P), d, IB.Trans(), V, size(P, 2), size(P, 1))
        return P
    end
    return ibmul(fa, A, fb, B)
end

# The tangent of the matrix V of a factor for the tangent dM of its array.
function factor_tangent(::Type{T}, f::ChainFactor, V::AbstractMatrix) where {T}
    f.src isa Dup || return nothing
    dM = f.src.dval
    f.kind === :invtri || return factor_matrix(T, f.kind, dM, f.lower)
    # d(W⁻¹) = -W⁻¹ dW W⁻¹.
    dW = factor_matrix(T, :tri, dM, f.lower)
    return -chain_multiply('N', chain_multiply('N', V, 'N', dW), 'N', V)
end

# Add x to S[i] in the element type of S, its real part for a real S.
add_to!(S::AbstractArray, i, x) = (S[i] += eltype(S) <: Real ? real(x) : x; S)

# Add the cotangent M̄ of the factor represented by V to its array shadow.
function factor_pullback!(f::ChainFactor, V::AbstractMatrix, M̄::AbstractMatrix)
    f.src isa Dup || return nothing
    S = f.src.dval
    k = f.kind
    if k === :plain
        for j in axes(M̄, 2), i in axes(M̄, 1)
            add_to!(S, CartesianIndex(i, j), M̄[i, j])
        end
    elseif k === :diag
        for p in eachindex(S)
            add_to!(S, p, M̄[p, p])
        end
    else
        G = k === :invtri ? -chain_multiply('N', chain_multiply('C', V, 'N', M̄), 'C', V) : M̄
        n = size(G, 1)
        for j in 1:n, i in triangle_rows(f.lower, j, n)
            g = G[i, j]
            if i != j
                k === :sym && (g += G[j, i])
                k === :herm && (g += conj(G[j, i]))
            elseif k === :herm
                g = real(g)
            end
            add_to!(S, CartesianIndex(i, j), g)
        end
    end
    return nothing
end

op_copy(op::Char, M::AbstractMatrix) =
    op == 'N' ? copy(M) : op == 'T' ? Matrix(transpose(M)) : Matrix(adjoint(M))

# The product of factors lo:hi under their flags. A single structured
# factor stays structured until another multiplication needs its values.
function chain_product(vals, fs, lo::Int, hi::Int)
    P = op_copy(fs[lo].op, vals[lo])
    for k in (lo + 1):hi
        P = chain_multiply('N', P, fs[k].op, vals[k])
    end
    return P
end
chain_product(vals, fs) = chain_product(vals, fs, 1, length(fs))

# A Gram chain Uᴴ W⁻ᴴ W⁻¹ U, with W the triangle of one array under the flag
# of the third factor (`pocong!`), is YᴴY for Y = W⁻¹ U. Its derivatives
# take two solves and three products through Y, where the product rule over
# the four factors forms each inverse as a dense matrix.
is_gram_chain(fs) =
    length(fs) == 4 && fs[1].kind === :plain && fs[4].kind === :plain &&
    fs[1].op == 'C' && fs[4].op == 'N' && fs[1].src === fs[4].src &&
    fs[2].kind === :invtri && fs[3].kind === :invtri && fs[2].src === fs[3].src &&
    fs[2].lower == fs[3].lower && fs[2].op == compose_operation('C', fs[3].op)

# dP = dYᴴ Y + Yᴴ dY with dY = W⁻¹ (dU - dW Y), or nothing for constant
# factors.
function gram_chain_tangent(::Type{T}, vals, fs) where {T}
    f, u = fs[3], fs[4]
    f.src isa Dup || u.src isa Dup || return nothing
    Y = chain_multiply(f.op, vals[3], 'N', vals[4])
    R = u.src isa Dup ? Matrix{T}(u.src.dval) : zeros(T, size(Y))
    if f.src isa Dup
        dW = op_copy(f.op, factor_matrix(T, :tri, f.src.dval, f.lower))
        R .-= ibmul('N', dW, 'N', Y)
    end
    dY = chain_multiply(f.op, vals[3], 'N', R)
    dP = ibmul('C', dY, 'N', Y)
    return dP .+ adjoint(dP)
end

# Ȳ = Y (G + Gᴴ), Ū = W⁻ᴴ Ȳ and W̄ = -Ū Yᴴ, mapped back through the flag.
function gram_chain_pullback!(vals, fs, G::AbstractMatrix)
    f, u = fs[3], fs[4]
    f.src isa Dup || u.src isa Dup || return nothing
    Y = chain_multiply(f.op, vals[3], 'N', vals[4])
    Ū = chain_multiply('C', op_copy(f.op, vals[3]), 'N', ibmul('N', Y, 'N', G .+ adjoint(G)))
    factor_pullback!(u, vals[4], Ū)
    if f.src isa Dup
        X = ibmul('N', Ū, 'C', Y)
        X .= .-X
        factor_pullback!(ChainFactor('N', :tri, f.src, f.lower), vals[3],
                         f.op == 'N' ? X : f.op == 'T' ? Matrix(transpose(X)) :
                         Matrix(adjoint(X)))
    end
    return nothing
end

# The tangent of a chain, the sum over its factors of the chain with the
# tangent of that factor, or nothing for constant factors.
function chain_tangent(::Type{T}, vals, fs, product=nothing) where {T}
    is_gram_chain(fs) && return gram_chain_tangent(T, vals, fs)
    dP = nothing
    for k in eachindex(fs)
        f = fs[k]
        # For Y = W⁻¹ R, dY = -W⁻¹ dW Y; the right endpoint is analogous.
        if f.src isa Dup && f.kind === :invtri && (k == 1 || k == length(fs))
            product === nothing && (product = chain_product(vals, fs))
            dW = op_copy(f.op, factor_matrix(T, :tri, f.src.dval, f.lower))
            term = if k == 1
                -chain_multiply(f.op, vals[k], 'N', ibmul('N', dW, 'N', product))
            else
                -chain_multiply('N', ibmul('N', product, 'N', dW), f.op, vals[k])
            end
            dP === nothing ? (dP = term) : (dP .+= term)
            continue
        end
        dV = factor_tangent(T, fs[k], vals[k])
        dV === nothing && continue
        tv = Any[vals...]
        tv[k] = dV
        term = chain_product(tv, fs)
        dP === nothing ? (dP = term) : (dP .+= term)
    end
    return dP
end

# Specialize the row loop on the saved matrices, whose types differ across
# factors in a chain. The arithmetic is the diagonal of Lᴴ G Rᴴ.
function diagonal_chain_pullback!(S, op::Char, R, H)
    for p in eachindex(S)
        g = IB.dotc(view(R, p, :), view(H, p, :))
        add_to!(S, p, op == 'C' ? conj(g) : g)
    end
    return nothing
end

# Add the cotangents of the factors of a chain whose product has the
# cotangent G: that of op_k(V_k) is Lᴴ G Rᴴ, with L and R the products of
# the factors before and after it, mapped back through op_k.
function chain_pullback!(vals, fs, G::AbstractMatrix, product=nothing)
    is_gram_chain(fs) && return gram_chain_pullback!(vals, fs, G)
    n = length(fs)
    for k in 1:n
        fs[k].src isa Dup || continue
        f = fs[k]
        # For Y = W⁻¹ R, W̄ = -W⁻ᴴ G Yᴴ; reuse Y for both endpoints.
        if f.kind === :invtri && (k == 1 || k == n)
            product === nothing && (product = chain_product(vals, fs))
            V = op_copy(f.op, vals[k])
            X = if k == 1
                -ibmul('N', chain_multiply('C', V, 'N', G), 'C', product)
            else
                -chain_multiply('N', ibmul('C', product, 'N', G), 'C', V)
            end
            X = f.op == 'N' ? X : f.op == 'T' ? Matrix(transpose(X)) : Matrix(adjoint(X))
            factor_pullback!(ChainFactor('N', :tri, f.src, f.lower), vals[k], X)
            continue
        end
        if fs[k].kind === :diag && 1 < k < n
            # Only the diagonal of Lᴴ G Rᴴ is needed. Avoid its k × k
            # matrix: each diagonal entry is a dot of two rows.
            L = chain_product(vals, fs, 1, k - 1)
            R = chain_product(vals, fs, k + 1, n)
            H = chain_multiply('C', L, 'N', G)
            diagonal_chain_pullback!(fs[k].src.dval, fs[k].op, R, H)
            continue
        end

        X = k == 1 ? copy(G) : chain_multiply('C', chain_product(vals, fs, 1, k - 1), 'N', G)
        k == n || (X = chain_multiply('N', X, 'C', chain_product(vals, fs, k + 1, n)))
        factor_pullback!(fs[k], vals[k], fs[k].op == 'N' ? X :
                                          fs[k].op == 'T' ? Matrix(transpose(X)) :
                                          Matrix(adjoint(X)))
    end
    return nothing
end

chain_scalar(kind::Symbol, a) = kind === :alpha ? a : conj(a)
chain_type(chains, C) =
    promote_type(eltype(value(C)),
                 (eltype(value(f.src)) for (_, fs) in chains for f in fs)...)
# Repeated factors share one read-only snapshot within this rule invocation.
# Identity, structure and triangle all matter; equal data in distinct arrays
# are still distinct inputs.
function chain_values(::Type{T}, chains) where {T}
    saved = Tuple{Any,Symbol,Bool,Any}[]
    return [[begin
        source = value(f.src)
        match = findfirst(x -> x[1] === source && x[2] === f.kind && x[3] == f.lower, saved)
        if match === nothing
            V = factor_matrix(T, f.kind, source, f.lower)
            push!(saved, (source, f.kind, f.lower, V))
            V
        else
            saved[match][4]
        end
    end for f in fs] for (_, fs) in chains]
end

# The region of M as a dense matrix of T with zeros elsewhere, the real part
# on a Hermitian diagonal.
region_matrix(::Type{T}, r::Region, M::AbstractMatrix) where {T} =
    r.full ? Matrix{T}(M) : triangle_cotangent(T, M, r.lower, r.herm)

function store_region!(D::AbstractMatrix, r::Region, W::AbstractMatrix)
    r.herm && real_diagonal!(W)
    return r.full ? copyto!(D, W) : store_triangle!(D, W, r.lower)
end

# The tangent of the region of C: Σ (dsᵢ Pᵢ + sᵢ dPᵢ) + dβ C₀ + β dC₀, before
# the call writes C.
function triple_tangent!(kernel, region::Region, chains, α, β, C, alg=IB.Reference())
    C isa Dup || return nothing
    T = IB.widened(alg, chain_type(chains, C))
    a = IB.product_scalar(kernel, :α, T, value(α))
    b = IB.product_scalar(kernel, :β, T, value(β))
    da = α isa Dup ? IB.product_scalar(kernel, :α, T, α.dval) : zero(a)
    db = β isa Dup ? IB.product_scalar(kernel, :β, T, β.dval) : zero(b)
    vals = chain_values(T, chains)
    out = zeros(T, size(C.val))
    for (c, (kind, fs)) in enumerate(chains)
        P = !IB.exact_zero(da) ? chain_product(vals[c], fs) : nothing
        dP = chain_tangent(T, vals[c], fs, P)
        dP === nothing || IB.exact_zero(a) || (out .+= chain_scalar(kind, a) .* dP)
        P === nothing || (out .+= chain_scalar(kind, da) .* P)
    end
    IB.exact_zero(b) || (out .+= b .* region_matrix(T, region, C.dval))
    IB.exact_zero(db) || (out .+= db .* region_matrix(T, region, C.val))
    store_region!(C.dval, region, out)
    return nothing
end

# The cotangents of a triple product from that of the region of C, with the
# saved factors and the C before the call that the forward pass saved.
function triple_cotangents!(kernel, region::Region, chains, vals, Cold, α, β, C, alg=IB.Reference())
    dα = α isa Active ? zero(α.val) : nothing
    dβ = β isa Active ? zero(β.val) : nothing
    C isa Dup || return (dα, dβ)
    T = IB.widened(alg, chain_type(chains, C))
    Ḡ = region_matrix(T, region, C.dval)
    products = α isa Active ? [chain_product(vals[c], fs) for (c, (_, fs)) in enumerate(chains)] : nothing
    if α isa Active
        g = zero(T)
        for (c, (kind, fs)) in enumerate(chains)
            P = products[c]
            g += kind === :alpha ? inner(P, Ḡ) : inner(Ḡ, P)
        end
        dα = scalar_cotangent(α.val, IB.scalar_role(kernel, :α, T) <: Real ? real(g) : g)
    end
    if β isa Active
        g = inner(region_matrix(T, region, Cold), Ḡ)
        dβ = scalar_cotangent(β.val, IB.scalar_role(kernel, :β, T) <: Real ? real(g) : g)
    end
    a = IB.product_scalar(kernel, :α, T, value(α))
    for (c, (kind, fs)) in enumerate(chains)
        chain_pullback!(vals[c], fs, conj(chain_scalar(kind, a)) .* Ḡ,
                        products === nothing ? nothing : products[c])
    end
    b = IB.product_scalar(kernel, :β, T, value(β))
    if region.full
        b̄ = conj(convert(T, b))
        C.dval .= IB.exact_zero(b̄) ? zero(T) : b̄ .* C.dval
    else
        scale_triangle_cotangent!(T, b, C.dval, region.lower, region.herm)
    end
    return (dα, dβ)
end

# The chains and the region of each kernel from its flags and arrays.
function triple_chains(::typeof(IB.gemm3!), flags, arrays)
    _, tV, tU = map(c -> uppercase(value(c)), flags)
    V, A, U = arrays
    fs = (ChainFactor(tV, :plain, V), ChainFactor('N', :plain, A), ChainFactor(tU, :plain, U))
    return ((:alpha, fs),), Region(true, false, false)
end
function triple_chains(::typeof(IB.gemmw!), flags, arrays)
    tA, tB = map(c -> uppercase(value(c)), flags)
    A, d, B = arrays
    fs = (ChainFactor(tA, :plain, A), ChainFactor('N', :diag, d), ChainFactor(tB, :plain, B))
    return ((:alpha, fs),), Region(true, false, false)
end
function weighted_chains(herm::Bool, flags, arrays)
    u, t = map(c -> uppercase(value(c)), flags)
    A, d = arrays
    tt = herm ? 'C' : 'T'
    D = ChainFactor('N', :diag, d)
    fs = t == 'N' ? (ChainFactor('N', :plain, A), D, ChainFactor(tt, :plain, A)) :
         (ChainFactor(tt, :plain, A), D, ChainFactor('N', :plain, A))
    return ((:alpha, fs),), Region(false, u == 'L', herm)
end
triple_chains(::typeof(IB.syrkw!), flags, arrays) = weighted_chains(false, flags, arrays)
triple_chains(::typeof(IB.herkw!), flags, arrays) = weighted_chains(true, flags, arrays)
function congruence_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    fs = t == 'N' ? (ChainFactor('N', :plain, U), Â, ChainFactor(tt, :plain, U)) :
         (ChainFactor(tt, :plain, U), Â, ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sycong!), flags, arrays) = congruence_chains(false, flags, arrays)
triple_chains(::typeof(IB.hecong!), flags, arrays) = congruence_chains(true, flags, arrays)
function paired_chains(herm::Bool, flags, arrays)
    uC, t, uA = map(c -> uppercase(value(c)), flags)
    A, U, V = arrays
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, uA == 'L')
    P(x) = ChainFactor('N', :plain, x)
    Q(x) = ChainFactor(tt, :plain, x)
    c1, c2 = t == 'N' ? ((P(V), Â, Q(U)), (P(U), Â, Q(V))) : ((Q(V), Â, P(U)), (Q(U), Â, P(V)))
    return ((:alpha, c1), (herm ? :conj : :alpha, c2)), Region(false, uC == 'L', herm)
end
triple_chains(::typeof(IB.sy2cong!), flags, arrays) = paired_chains(false, flags, arrays)
triple_chains(::typeof(IB.he2cong!), flags, arrays) = paired_chains(true, flags, arrays)
function triple_chains(::typeof(IB.pocong!), flags, arrays)
    uC, uF = map(c -> uppercase(value(c)), flags)
    F, U = arrays
    lower = uF == 'L'
    # Uᴴ A⁻¹ U with A⁻¹ = F⁻ᴴ F⁻¹ ('L') or F⁻¹ F⁻ᴴ ('U').
    i1, i2 = lower ? ('C', 'N') : ('N', 'C')
    fs = (ChainFactor('C', :plain, U), ChainFactor(i1, :invtri, F, lower),
          ChainFactor(i2, :invtri, F, lower), ChainFactor('N', :plain, U))
    return ((:alpha, fs),), Region(false, uC == 'L', true)
end

for (f, nflags, narrays) in ((:gemm3!, 3, 3), (:gemmw!, 2, 3), (:syrkw!, 2, 2),
                             (:herkw!, 2, 2), (:sycong!, 3, 2), (:hecong!, 3, 2),
                             (:sy2cong!, 3, 3), (:he2cong!, 3, 3), (:pocong!, 2, 2))
    @eval begin
        function EnzymeRules.forward(config::Fwd1, ::Const{typeof(IB.$f)}, ::Type,
                                     args::Annotation...)
            flags, α = args[1:$nflags], args[$nflags + 1]
            arrays = args[($nflags + 2):($nflags + 1 + $narrays)]
            β, C = args[$nflags + 2 + $narrays], args[$nflags + 3 + $narrays]
            chains, region = triple_chains(IB.$f, flags, arrays)
            triple_tangent!($(QuoteNode(f)), region, chains, α, β, C, precision_algorithm(args))
            primal_call(() -> IB.$f(map(value, args)...))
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

# sygst! and hegst!: the triangle of A becomes the congruence of the matrix
# of its triangle by the factor in B, with no scalars.
function reduction_chains(herm::Bool, itype::Int, u::Char, A, B)
    lower = u == 'L'
    tt = herm ? 'C' : 'T'
    Â = ChainFactor('N', herm ? :herm : :sym, A, lower)
    if itype == 1
        # inv(L) A inv(L)ᴴ or inv(U)ᴴ A inv(U).
        fs = lower ? (ChainFactor('N', :invtri, B, true), Â, ChainFactor(tt, :invtri, B, true)) :
             (ChainFactor(tt, :invtri, B, false), Â, ChainFactor('N', :invtri, B, false))
    else
        # Lᴴ A L or U A Uᴴ.
        fs = lower ? (ChainFactor(tt, :tri, B, true), Â, ChainFactor('N', :tri, B, true)) :
             (ChainFactor('N', :tri, B, false), Â, ChainFactor(tt, :tri, B, false))
    end
    return ((:alpha, fs),), Region(false, lower, herm)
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
            primal_call() do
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


