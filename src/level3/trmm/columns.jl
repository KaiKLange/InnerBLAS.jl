# The groups of NR columns of B by the inner products of trmv! with op(A)
# transposed, in blocks of elements of the columns, each for all the groups,
# so that the columns of A of a block stay in cache across the groups; returns
# the first column after them.
function trmm_column_groups!(::Val{W}, ::Val{NR}, lower::Bool, unit::Bool, fa::OpFlag,
                             A::AbstractMatrix, B::AbstractMatrix{S}, m::Int,
                             n::Int) where {W,NR,S}
    groups = (n ÷ NR) * NR
    rows = trmm_dot_rows(S, m)
    GC.@preserve A B for s0 in 1:rows:m
        s1 = min(s0 + rows - 1, m)
        for j in 1:NR:groups
            trmm_dots!(Val(W), Val(2), S, lower, unit, fa, ColumnAddress(A),
                       column_addresses(Val(NR), B, j), m, s0, s1)
        end
    end
    return groups + 1
end

# The elements of a block of the inner products: columns of A of at most
# `TRMM_DOT_BYTES` together, at least 8.
trmm_dot_rows(::Type{S}, m::Int) where {S} = max(8, TRMM_DOT_BYTES ÷ (max(m, 1) * sizeof(S)))
const TRMM_DOT_BYTES = 512 * 1024

# Evaluate real transposed TRMV sums for several columns of B together.
# Each vector of A serves every column in the group. Lane reduction and
# scalar remainders still follow `dot_finish` separately for each output,
# so grouping does not change the result of TRMV on that column.
@inline function trmm_dots!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                            fa::OpFlag, a::ColumnAddress, xs::Tuple, n::Int, s0::Int,
                            s1::Int) where {W,C,S}
    s = s0
    while s + C - 1 <= s1
        trmm_dot_group!(Val(W), Val(C), S, lower, unit, fa, a, xs, n, s)
        s += C
    end
    while s <= s1
        trmm_dot_group!(Val(W), Val(1), S, lower, unit, fa, a, xs, n, s)
        s += 1
    end
    return nothing
end
@inline function trmm_dot_group!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                                 fa::OpFlag, a::ColumnAddress,
                                 xs::Tuple{Contiguous,Vararg{Contiguous}}, n::Int,
                                 s::Int) where {W,C,S}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    firsts = map(c -> lower ? 1 : c + 1, cols)
    lengths = map(c -> lower ? c - 1 : n - c, cols)
    sums = trmm_dot_sums(Val(W), fa, a, xs, cols, firsts, lengths, S)
    for r in 1:length(xs)
        trmv_dot_store!(fa, unit, a, xs[r], cols, sums[r])
    end
    return nothing
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T}) where {W,T<:Real}
    V = Vec{W,T}
    vectors = map(m -> m ÷ W, lengths)
    accs = map(_ -> map(_ -> zero(V), cols), xs)
    k = 0
    kmax = minimum(vectors)
    # Parts that start at one row, those of a lower op(A), share the vectors
    # of each column of B.
    if all(==(first(firsts)), firsts)
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(true), a, xs, cols, firsts, k, accs)
            k += 1
        end
    else
        @inbounds while k < kmax
            accs = trmm_dot_step(Val(W), Val(false), a, xs, cols, firsts, k, accs)
            k += 1
        end
    end
    return trmm_dot_finish(Val(W), a, xs, cols, firsts, lengths, vectors, k, accs)
end
# Step k of the accumulators of the columns `cols` of A and the columns `xs`
# of B, as straight-line code: each vector of A loaded once for all the
# columns of B, and with `shared` each vector of B once for all the columns
# of A.
@generated function trmm_dot_step(::Val{W}, ::Val{shared}, a::ColumnAddress{T},
                                  xs::NTuple{R,Any}, cols::NTuple{C,Int},
                                  firsts::NTuple{C,Int}, k::Int,
                                  accs::NTuple{R,NTuple{C,Vec{W,T}}}) where {W,shared,T<:Real,
                                                                           R,C}
    body = Expr[]
    av = [Symbol(:a, c) for c in 1:C]
    for c in 1:C
        push!(body, :($(av[c]) = aget(UnitStride(), Vec{W,T}, a, firsts[$c] + k * W,
                                      cols[$c])))
    end
    rows = Expr[]
    for r in 1:R
        if shared
            xv = Symbol(:x, r)
            push!(body, :($xv = vget(UnitStride(), Vec{W,T}, xs[$r], firsts[1] + k * W)))
            push!(rows, :(($([:(fma($(av[c]), $xv, accs[$r][$c])) for c in 1:C]...),)))
        else
            push!(rows, :(($([:(fma($(av[c]),
                                    vget(UnitStride(), Vec{W,T}, xs[$r], firsts[$c] + k * W),
                                    accs[$r][$c])) for c in 1:C]...),)))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(rows...),)
    end
end
# Finish each output as `dot_finish` does: consume the remaining vectors,
# reduce its lanes, then add its scalar remainder. `trmm_dot_tails` groups
# the independent scalar remainders without changing their order.
@inline function trmm_dot_finish(::Val{W}, a::ColumnAddress, xs::Tuple, cols::Tuple,
                                 firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                                 accs::Tuple) where {W}
    if tail_lanes(Val(length(xs) * length(cols))) > W
        return map((x, acc) -> dot_finish(Val(W), UnitStride(), a, x, cols, firsts, lengths,
                                          vectors, k, acc), xs, accs)
    end
    sums = map((x, acc) -> dot_lane_sums(Val(W), UnitStride(), a, x, cols, firsts, vectors,
                                         k, acc), xs, accs)
    tails = trmm_dot_tails(Val(W), a, xs, cols, firsts, lengths, vectors)
    return map((s, t) -> map(+, s, t), sums, tails)
end
# Accumulate each scalar remainder from zero in increasing inner-index
# order. Masked loads and register transposes put one step of each output
# in separate lanes. Padding A with -0.0 makes unused steps add -0.0,
# preserving even a negative-zero accumulator.
@inline function trmm_dot_tails(::Val{W}, a::ColumnAddress{T}, xs::NTuple{R,Contiguous},
                                cols::NTuple{C,Int}, firsts::NTuple{C,Int},
                                lengths::NTuple{C,Int},
                                vectors::NTuple{C,Int}) where {W,T,R,C}
    E = tail_lanes(Val(R * C))
    V = Vec{W,T}
    lanes = Vec{W,Int}(ntuple(identity, Val(W)))
    parts = ntuple(Val(E)) do e
        @inline
        e > R * C && return (V(-zero(T)), zero(V))
        r, q = (e - 1) ÷ C + 1, (e - 1) % C + 1
        i = firsts[q] + vectors[q] * W
        mask = lanes <= lengths[q] - vectors[q] * W
        av = vload(V, pointer(a, i, cols[q]), mask)
        return (vifelse(mask, av, V(-zero(T))), vload(V, pointer(xs[r], i), mask))
    end
    t = tail_chain(Val(W), transpose_square(Val(E), map(first, parts)),
                   transpose_square(Val(E), map(last, parts)))
    return ntuple(@inline(r -> ntuple(@inline(q -> t[(r - 1) * C + q]), Val(C))), Val(R))
end
@inline tail_lanes(::Val{E}) where {E} = nextpow(2, E)
# The W - 1 steps of the transposed parts: step s = j + E b in lanes
# E b, ..., E b + E - 1 of vector j + 1.
@generated function tail_chain(::Val{W}, as::Tuple{Vec{W,T},Vararg{Vec{W,T}}},
                               xs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T}
    E = fieldcount(as)
    body = Expr[:(t = zero(Vec{$E,$T}))]
    for s in 0:(W - 2)
        j, b = s % E, s ÷ E
        lanes = Tuple((b * E):(b * E + E - 1))
        push!(body, :(t = fma(shufflevector(as[$(j + 1)], Val($lanes)),
                              shufflevector(xs[$(j + 1)], Val($lanes)), t)))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end
@inline function trmm_dot_sums(::Val{W}, fa::OpFlag, a::ColumnAddress,
                               xs::Tuple{Contiguous,Vararg{Contiguous}}, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{Complex{F}}) where {W,F}
    V = Vec{W,F}
    conj_a = Val(fa isa ConjTrans)
    vectors = map(m -> m ÷ W, lengths)
    parts = map(_ -> (map(_ -> zero(V), cols), map(_ -> zero(V), cols)), xs)
    k = 0
    @inbounds while k < minimum(vectors)
        parts = trmm_dot_step(Val(W), conj_a, a, xs, cols, firsts, k, parts)
        k += 1
    end
    return trmm_dot_finish(Val(W), fa, a, xs, cols, firsts, lengths, vectors, k, parts)
end
# A function of its own: a closure over the loop's k would box it.
@inline trmm_dot_finish(::Val{W}, fa::OpFlag, a::ColumnAddress, xs::Tuple, cols::Tuple,
                        firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                        parts::Tuple) where {W} =
    map((x, p) -> dot_finish(Val(W), UnitStride(), fa, a, x, cols, firsts, lengths, vectors,
                             k, p[1], p[2]), xs, parts)
@inline function trmm_dot_step(::Val{W}, conj_a::Val, a::ColumnAddress{Complex{F}},
                               xs::Tuple, cols::Tuple, firsts::Tuple, k::Int,
                               parts::Tuple) where {W,F}
    V = Vec{W,F}
    as = map((c, f) -> asget(UnitStride(), V, a, f + k * W, c), cols, firsts)
    return map((x, p) -> trmm_dot_parts(conj_a, V, x, as, firsts, k, p[1], p[2]), xs, parts)
end
@inline function trmm_dot_parts(conj_a::Val, ::Type{Vec{W,F}}, x::Contiguous, as::Tuple,
                                firsts::Tuple, k::Int, res::Tuple, ims::Tuple) where {W,F}
    new = map((ap, f, sr, si) -> trmm_dot_part(conj_a, Vec{W,F}, x, ap[1], ap[2],
                                               f + k * W, sr, si), as, firsts, res, ims)
    return (map(first, new), map(last, new))
end
@inline function trmm_dot_part(conj_a::Val, ::Type{V}, x::Contiguous, ar::V, ai::V, i::Int,
                               sr::V, si::V) where {V<:Vec}
    xr, xi = sget(UnitStride(), V, x, i)
    return split_fma(conj_a, sr, si, ar, ai, xr, xi)
end
# The addresses of the NR columns of B from column j; a function of its own,
# since a closure over the loop's j would box it.
@inline column_addresses(::Val{NR}, B::AbstractMatrix, j::Int) where {NR} =
    ntuple(@inline(r -> Contiguous(view(B, :, j + r - 1))), Val(NR))

# Rows first, ..., last of each column of `xs` plus the columns cols of A
# times its values `vals`, as `columns_update!` for one column: each vector
# of A loads once for all the columns of `xs`.
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Real},
                                 vals::Tuple{Tuple{S,Vararg{S}},Vararg{Tuple{S,Vararg{S}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,S<:Real}
    NR = length(xs)
    V = Vec{W,S}
    lay = UnitStride()
    bs = map(v -> map(V, v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        accs = columns_step(lay, a, i, cols, bs, column_vectors(V, xs, i))
        for r in 1:NR
            yput!(lay, xs[r], i, accs[r])
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(S, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(S, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Complex},
                                 vals::Tuple{Tuple{Complex{F},Vararg{Complex{F}}},
                                             Vararg{Tuple{Complex{F},Vararg{Complex{F}}}}},
                                 cols::NTuple{C,Int}, xs::Tuple{Contiguous,Vararg{Contiguous}},
                                 first::Int, last::Int) where {W,C,F}
    NR = length(xs)
    V = Vec{W,F}
    lay = UnitStride()
    brs = map(v -> map(z -> V(real(z)), v), vals)
    bis = map(v -> map(z -> V(imag(z)), v), vals)
    i = first
    @inbounds while i + W - 1 <= last
        parts = columns_step(lay, a, i, cols, brs, bis, column_parts(V, xs, i))
        for r in 1:NR
            ysput!(lay, xs[r], i, parts[r]...)
        end
        i += W
    end
    @inbounds while i <= last
        for r in 1:NR
            t = widen_to(F, xs[r][i])
            for q in 1:C
                t = fma_dot(t, widen_to(F, a[i, cols[q]]), vals[r][q])
            end
            xs[r][i] = t
        end
        i += 1
    end
    return nothing
end

# The vectors, or the vectors of parts, of the columns `xs` at row i;
# functions of their own, since a closure over the loop's i would box it.
@inline column_vectors(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> vget(UnitStride(), V, xs[r], i)), Val(NR))
@inline column_parts(::Type{V}, xs::NTuple{NR,Contiguous}, i::Int) where {V,NR} =
    ntuple(@inline(r -> sget(UnitStride(), V, xs[r], i)), Val(NR))

# A vector of each column of `xs` at row i plus the columns cols of A at row
# i times the broadcasts of that column, by the columns in their order, each
# vector of A loaded once, as straight-line code.
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, bs::Tuple,
                                 accs::Tuple{V,Vararg{V,M}}) where {C,M,V<:Vec}
    NR = M + 1
    acc(r) = Symbol(:acc_, r)
    body = Expr[:($(acc(r)) = accs[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :(av = aget(lay, V, a, i, cols[$q])))
        append!(body, [:($(acc(r)) = fma(av, bs[$r][$q], $(acc(r)))) for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($((acc(r) for r in 1:NR)...),)
    end
end
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, brs::Tuple, bis::Tuple,
                                 parts::Tuple{Tuple{V,V},Vararg{Tuple{V,V},M}}) where {C,M,
                                                                                    V<:Vec}
    NR = M + 1
    re(r) = Symbol(:re_, r)
    im(r) = Symbol(:im_, r)
    body = Expr[:(($(re(r)), $(im(r))) = parts[$r]) for r in 1:NR]
    for q in 1:C
        push!(body, :((ar, ai) = asget(lay, V, a, i, cols[$q])))
        append!(body, [:(($(re(r)), $(im(r))) = split_fma(Val(false), $(re(r)), $(im(r)), ar,
                                                         ai, brs[$r][$q], bis[$r][$q]))
                       for r in 1:NR])
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return ($(((:(($(re(r)), $(im(r))))) for r in 1:NR)...),)
    end
end
