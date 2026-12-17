# The tiles of the small congruences of `Fast` (`tiled_congruence!` in
# `src/level3/congruence/small.jl`): `C = α*V*S*op(V) + β*C` on the triangle of `C`,
# for `V` of `n × m` with columns with unit stride and `S` the dense symmetric or
# Hermitian matrix of order `m`. `sycong!` and `hecong!` with `trans = 'N'`
# take `V = U`, and with `'T'` or `'C'` a copy of `op(U)`, `transpose(U)` or
# `adjoint(U)`, for which `op(V)` is `U`.
#
# Evaluation: `Y = V*S`, each element from zero over the steps `p = 1, ..., m`
# in increasing order and stored exactly (`α = 1`, `β = 0`); then each element
# of the triangle of `C` is `Y[i, :]*op(V)[:, j]` from zero in the same order,
# stored with α and β as `gemm!` stores. These are the operations of the two
# products of `gemm3!` with the order `'L'` and the dense matrix of `A`.
#
# The product reads `S` as the broadcast operand, one element at a time, so
# that both triangles cost the same: from the stored triangle of `A` for the
# steps of a group of `NR` columns that lie in it (its columns), from the rows
# of `A` for the steps that lie in the other triangle, conjugated for a
# Hermitian `S`, and for the `NR` steps of the diagonal block of the group
# each element from the triangle that holds it, a choice fixed when the tile
# is compiled. The other triangle of `A` is never read. A last group of fewer
# than `NR` columns takes the `NR` columns that end at the last one, which it
# computes again with the same operations and stores with the same values;
# for `m < NR`, one group takes the diagonal block of order `m` and zero
# columns after it. A dense matrix of `S` (`dense`), with zero columns after
# `m`, takes all steps from its columns.
#
# The triangle takes the tiles of `gemm!` (`gemm_tile!`, `gemm_tile_edge!`,
# `gemm_tile_lanes!`) on the groups of `NR` columns of `C` and a last group of
# its own width, over the rows of the triangle in each: the tiles that cross
# the diagonal store, in each column, the rows of the triangle only.

# Steps `p0, ..., p1` of a tile of one vector by `NR` columns.
@inline function congruence_steps(::Val{W}, ::Val{NR}, form::TileProduct, accs::Tuple, a, b,
                                  p0::Int, p1::Int, rows) where {W,NR}
    p = p0
    while p <= p1
        accs = gemm_tile_step(Val(W), Val(1), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end

# The diagonal block of `S` at the address `base` of its first element in the
# stored triangle `UP` of `A`, with the column stride `cs`: element `(s, c)`
# from the column `c` of `A` in the stored triangle and from its row `c`
# otherwise, conjugated for a Hermitian `S`, whose diagonal is real, for the
# `M` steps and columns of the block, and zero in the columns after `M`.
struct CongruenceDiagonal{T,H,UP,M}
    base::Ptr{T}
    cs::Int
end
@inline function Base.getindex(d::CongruenceDiagonal{T,H,UP,M}, s::Int,
                               c::Int) where {T,H,UP,M}
    c > M && return zero(T)
    stored = UP ? s <= c : s >= c
    x = stored ? unsafe_load(d.base, s + (c - 1) * d.cs) :
        unsafe_load(d.base, c + (s - 1) * d.cs)
    H || return x
    s == c && return T(real(x))
    return stored ? x : conj(x)
end

# The `M` steps of the diagonal block `d`, with `a` at its first step: the
# step indices are constants, so each element's triangle is chosen once.
@generated function congruence_diagonal_steps(::Val{W}, ::Val{NR}, form::TileProduct,
                                              accs::Tuple, a,
                                              d::CongruenceDiagonal{T,H,UP,M},
                                              rows) where {W,NR,T,H,UP,M}
    steps = [:(accs = gemm_tile_step(Val(W), Val(1), Val(NR), form, accs, a, d, $s, rows))
             for s in 1:M]
    return quote
        $(Expr(:meta, :inline))
        $(steps...)
        return accs
    end
end

# The accumulators of the tile of the rows `a` and of the columns
# `j0, ..., j0 + NR - 1` of `Y = V*S`.
@inline function congruence_product_tile(::Val{W}, ::Val{NR}, ::Val{H}, upper::Bool,
                                         dense::Bool, a::ColumnPanel{T}, s::ColumnPanel{T},
                                         j0::Int, m::Int, rows) where {W,NR,H,T}
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    mform = T <: Complex && H ? conj_broadcast(form) : form
    accs = tile_zeros(Val(W), Val(1), Val(NR), T)
    col = broadcast_operand(Val(NR), panel_at(s, 1, j0))
    dense && return congruence_steps(Val(W), Val(NR), form, accs, a, col, 1, m, rows)
    # Element (p, c) of the rows of `A` is A[j0 + c - 1, p].
    row = RowPanel{T,1}(pointer(s, j0, 1), s.cs)
    diagonal = panel_at(a, 1, j0)
    if upper
        accs = congruence_steps(Val(W), Val(NR), form, accs, a, col, 1, j0 - 1, rows)
        accs = congruence_diagonal_steps(Val(W), Val(NR), form, accs, diagonal,
                                         CongruenceDiagonal{T,H,true,NR}(pointer(s, j0, j0),
                                                                         s.cs), rows)
        return congruence_steps(Val(W), Val(NR), mform, accs, a, row, j0 + NR, m, rows)
    end
    accs = congruence_steps(Val(W), Val(NR), mform, accs, a, row, 1, j0 - 1, rows)
    accs = congruence_diagonal_steps(Val(W), Val(NR), form, accs, diagonal,
                                     CongruenceDiagonal{T,H,false,NR}(pointer(s, j0, j0), s.cs),
                                     rows)
    return congruence_steps(Val(W), Val(NR), form, accs, a, col, j0 + NR, m, rows)
end

"""
    congruence_product!(Val(W), Val(NR), Val(H), upper, dense, y, v, s, n, m)

Store `Y = V*S` (`src/level3/congruence/tiles.jl`) into the columns
`1, ..., max(m, NR)` of `y`, for `V` of `n × m` at `v` and `S` given by the
triangle `upper` of `A` at `s`, or with `dense` by its dense matrix at `s`
with `max(m, NR)` columns, zero after `m`. `H` states a Hermitian `S` of a
complex type. Nothing is checked: the caller holds the arrays and the
workspace.
"""
@noinline function congruence_product!(::Val{W}, ::Val{NR}, ::Val{H}, upper::Bool,
                                       dense::Bool, y::ColumnPanel{T}, v::ColumnPanel{T},
                                       s::ColumnPanel{T}, n::Int, m::Int) where {W,NR,H,T}
    o, z = tile_scalar(T, one(real(T))), tile_scalar(T, zero(real(T)))
    !dense && m < NR &&
        return congruence_small!(Val(W), Val(NR), Val(NR - 1), Val(H), upper, y, v, s, n, m)
    cols = max(m, NR)
    j0 = 1
    while true
        j0 = min(j0, cols - NR + 1)
        i0 = 1
        while i0 <= n
            a = panel_at(v, i0, 1)
            c = panel_at(y, i0, j0)
            if n - i0 + 1 >= W
                accs = congruence_product_tile(Val(W), Val(NR), Val(H), upper, dense, a, s,
                                               j0, m, nothing)
                gemm_tile_store!(Val(W), Val(1), Val(NR), o, z, c, accs, nothing)
            else
                rows = n - i0 + 1
                accs = congruence_product_tile(Val(W), Val(NR), Val(H), upper, dense, a, s,
                                               j0, m, rows)
                gemm_tile_store!(Val(W), Val(1), Val(NR), o, z, c, accs, rows)
            end
            i0 += W
        end
        j0 + NR > cols && break
        j0 += NR
    end
    return nothing
end

# Y = V*S for m < NR: the diagonal block of the order `M = m` of S, with
# zero columns after it, by tiles of `M` steps.
@inline function congruence_small!(::Val{W}, ::Val{NR}, ::Val{M}, ::Val{H}, upper::Bool,
                                   y::ColumnPanel{T}, v::ColumnPanel{T}, s::ColumnPanel{T},
                                   n::Int, m::Int) where {W,NR,M,H,T}
    if m == M || M == 1
        if upper
            congruence_small_rows!(Val(W), Val(NR), y, v,
                                   CongruenceDiagonal{T,H,true,M}(pointer(s, 1, 1), s.cs), n)
        else
            congruence_small_rows!(Val(W), Val(NR), y, v,
                                   CongruenceDiagonal{T,H,false,M}(pointer(s, 1, 1), s.cs), n)
        end
    else
        congruence_small!(Val(W), Val(NR), Val(M - 1), Val(H), upper, y, v, s, n, m)
    end
    return nothing
end
@inline function congruence_small_rows!(::Val{W}, ::Val{NR}, y::ColumnPanel{T},
                                        v::ColumnPanel{T}, d::CongruenceDiagonal,
                                        n::Int) where {W,NR,T}
    o, z = tile_scalar(T, one(real(T))), tile_scalar(T, zero(real(T)))
    form = tile_product(T, NoTrans(), NoTrans(), Val(false))
    i0 = 1
    while i0 <= n
        a = panel_at(v, i0, 1)
        c = panel_at(y, i0, 1)
        accs = tile_zeros(Val(W), Val(1), Val(NR), T)
        if n - i0 + 1 >= W
            accs = congruence_diagonal_steps(Val(W), Val(NR), form, accs, a, d, nothing)
            gemm_tile_store!(Val(W), Val(1), Val(NR), o, z, c, accs, nothing)
        else
            rows = n - i0 + 1
            accs = congruence_diagonal_steps(Val(W), Val(NR), form, accs, a, d, rows)
            gemm_tile_store!(Val(W), Val(1), Val(NR), o, z, c, accs, rows)
        end
        i0 += W
    end
    return nothing
end

"""
    congruence_triangle!(Val(W), Val(NR), Val(KU), form, upper, α, β, c, y, b, n, m)

Store the triangle `upper` of `α*Y*B + β*C` (`src/level3/congruence/tiles.jl`)
into `c`, a `ColumnPanel` or a `ColumnAddress` of `C` of order `n`, for `Y`
of `n × m` at `y` and the `m × n` operand `B` at `b`, which the tiles of
`gemm!` read with the form `form`. `α` and `β` are the scalars of the tile;
`β == 0` does not read `C`. Nothing is checked.
"""
@noinline function congruence_triangle!(::Val{W}, ::Val{NR}, ::Val{KU}, form::TileProduct,
                                        upper::Bool, α, β, c, y::ColumnPanel, b, n::Int,
                                        m::Int) where {W,NR,KU}
    j = 1
    while j + NR - 1 <= n
        congruence_group!(Val(W), Val(NR), Val(KU), form, upper, α, β, c, y, b, n, m, j)
        j += NR
    end
    j <= n &&
        congruence_narrow!(Val(W), Val(NR - 1), Val(KU), form, upper, α, β, c, y, b, n, m, j)
    return nothing
end

# The last group, of n - j + 1 < NR columns, by tiles of its width.
@inline function congruence_narrow!(::Val{W}, ::Val{w}, ::Val{KU}, form::TileProduct,
                                    upper::Bool, α, β, c, y, b, n::Int, m::Int,
                                    j::Int) where {W,w,KU}
    if n - j + 1 == w || w == 1
        congruence_group!(Val(W), Val(w), Val(KU), form, upper, α, β, c, y, b, n, m, j)
    else
        congruence_narrow!(Val(W), Val(w - 1), Val(KU), form, upper, α, β, c, y, b, n, m, j)
    end
    return nothing
end

# The rows of the triangle in the columns j, ..., j + w - 1: whole tiles away
# from the diagonal, and the tiles that cross it with the rows of each column
# that the triangle holds (`congruence_lanes`).
@inline function congruence_group!(::Val{W}, ::Val{w}, ::Val{KU}, form::TileProduct,
                                   upper::Bool, α, β, c, y, b, n::Int, m::Int,
                                   j::Int) where {W,w,KU}
    tile = RegisterTile{W,1,w,KU}()
    bj = panel_at(b, 1, j)
    if upper
        i = 1
        while i + W - 1 <= j
            gemm_tile!(tile, form, m, α, panel_at(y, i, 1), bj, β, panel_at(c, i, j))
            i += W
        end
        while i < j + w
            congruence_lanes!(tile, form, upper, α, β, c, y, bj, n, m, i, j)
            i += W
        end
        return nothing
    end
    i = j
    while i < j + w - 1
        congruence_lanes!(tile, form, upper, α, β, c, y, bj, n, m, i, j)
        i += W
    end
    while i + W - 1 <= n
        gemm_tile!(tile, form, m, α, panel_at(y, i, 1), bj, β, panel_at(c, i, j))
        i += W
    end
    i <= n &&
        gemm_tile_edge!(tile, form, m, α, panel_at(y, i, 1), bj, β, panel_at(c, i, j), n - i + 1)
    return nothing
end

# The tile at row i of the columns j, ... that crosses the diagonal.
@inline function congruence_lanes!(tile::RegisterTile{W,1,w}, form::TileProduct, upper::Bool,
                                   α, β, c, y, bj, n::Int, m::Int, i::Int,
                                   j::Int) where {W,w}
    lanes = congruence_lanes(Val(w), upper, W, i, j, n)
    if n - i + 1 >= W
        gemm_tile_lanes!(tile, form, m, α, panel_at(y, i, 1), bj, β, panel_at(c, i, j), lanes)
    else
        gemm_tile_lanes!(tile, form, m, α, panel_at(y, i, 1), bj, β, panel_at(c, i, j), lanes,
                         n - i + 1)
    end
    return nothing
end

# The rows of each column j + q - 1 of the tile at row i that the triangle
# holds, as lanes of its vector: rows i, ..., j + q - 1 of the upper triangle
# and j + q - 1, ..., n of the lower one.
@inline congruence_lanes(::Val{w}, upper::Bool, W::Int, i::Int, j::Int, n::Int) where {w} =
    ntuple(Val(w)) do q
        @inline
        upper ? (1, min(W, j + q - i)) : (max(1, j + q - i), min(W, n - i + 1))
    end

# The column form (`column_congruence!` in `src/level3/congruence/small.jl`), for a
# real type and C of order `w` of at most `CONGRUENCE_COLUMN_ORDER`:
# `Yt = S*B` with `B = op(V)` of `m × w`, the transpose of `Y`, by vectors of
# the rows of S, then each element of the triangle of C as
# `Y[i, :]*B[:, j]`. The operations are those of the two products above, so
# the bits are the same: each element of Y from zero over the steps
# `q = 1, ..., m` in increasing order, one `fma` per step with the product of
# the same two elements, and each element of C likewise over its m steps,
# stored as `gemm!` stores. A tile of `Yt` holds `w` columns and four vectors
# of rows, where the tiles above hold one vector of the `w` rows of `V`: the
# column form reads each element of A in a vector load, where the tiles above
# broadcast it.
#
# The product reads S by blocks of `P × P` elements, `P` lanes of
# `DEFAULT_VECTOR_BYTES`, at the rows `pr, ...` and the steps `q0, ...`,
# both from 1 by `P`: a block in the stored triangle by its columns, a block
# in the other triangle by the columns of its mirror in the stored one,
# transposed in registers, and a diagonal block by the stored elements of
# each, the lanes of each column taken from the column or from the
# transpose. The other triangle of A is never read; a dense matrix of `S`
# (`dense`) is read by its columns.

# The vectors of the steps `q0, ..., q0 + P - 1` of the rows `pr, ...` of S,
# with zeros after the `ni` rows and the `np` steps of the block.
@inline function congruence_column_block(::Val{P}, upper::Bool, dense::Bool,
                                         s::ColumnAddress{T}, pr::Int, q0::Int, ni::Int,
                                         np::Int) where {P,T<:Real}
    (dense || (upper ? q0 > pr : q0 < pr)) && return block_columns(Val(P), s, pr, q0, ni, np)
    (upper ? q0 < pr : q0 > pr) &&
        return block_transpose(Val(P), block_columns(Val(P), s, q0, pr, np, ni))
    lanes = block_lanes(Val(P), T)
    cols = ntuple(Val(P)) do c
        @inline
        stored = upper ? lanes <= c - 1 : lanes >= c - 1
        block_load(Val(P), s, pr, q0 + c - 1, block_mask(c <= np, stored & (lanes < ni)))
    end
    ts = block_transpose(Val(P), cols)
    return ntuple(Val(P)) do c
        @inline
        vifelse(upper ? lanes <= c - 1 : lanes >= c - 1, cols[c], ts[c])
    end
end

# The steps of a block, `np` of them with `G` and all `P` otherwise, into the
# accumulators of the `w` columns: `fma(S[p, q], B[q, j], acc)`.
@generated function congruence_column_steps(::Val{P}, ::Val{w}, ::Val{G}, acc::Tuple,
                                            vs::Tuple, b, q0::Int,
                                            np::Int) where {P,w,G}
    body = Expr[]
    for c in 1:P
        terms = [:(fma(vs[$c], V(b[q0 + $(c - 1), $j]), acc[$j])) for j in 1:w]
        step = :(acc = ($(terms...),))
        push!(body, G ? :($c <= np && $step) : step)
    end
    return quote
        $(Expr(:meta, :inline))
        V = typeof(vs[1])
        $(body...)
        return acc
    end
end

# The accumulators `acc` of the rows `pr, ...` after the block of the steps
# `q0, ...`; rows from `m + 1` on are not computed.
@inline function congruence_column_chunk(::Val{P}, ::Val{w}, upper::Bool, dense::Bool,
                                         acc::Tuple, s::ColumnAddress{T}, b, pr::Int, q0::Int,
                                         m::Int) where {P,w,T}
    ni = min(P, m - pr + 1)
    ni <= 0 && return acc
    np = min(P, m - q0 + 1)
    vs = congruence_column_block(Val(P), upper, dense, s, pr, q0, ni, np)
    np == P && return congruence_column_steps(Val(P), Val(w), Val(false), acc, vs, b, q0, np)
    return congruence_column_steps(Val(P), Val(w), Val(true), acc, vs, b, q0, np)
end
@inline function congruence_column_store!(::Val{P}, acc::Tuple, yt::ColumnPanel{T}, pr::Int,
                                          m::Int) where {P,T}
    ni = min(P, m - pr + 1)
    ni <= 0 && return nothing
    mask = block_lanes(Val(P), T) < ni
    for j in 1:length(acc)
        vstore(acc[j], pointer(yt, pr, j), mask)
    end
    return nothing
end

"""
    congruence_columns!(Val(P), Val(w), upper, dense, yt, s, b, m)

Store `Yt = S*B` (the column form of `src/level3/congruence/tiles.jl`) into
the first `w` columns of `yt`, `m × w`, for a real `S` of order `m` given
by the triangle `upper` of `A` at `s`, or with `dense` by its dense matrix,
and `B` of `m × w` read by `b[q, j]`. The rows go by four vectors of `P`
lanes, whose accumulators are independent. Nothing is checked.
"""
@noinline function congruence_columns!(::Val{P}, ::Val{w}, upper::Bool, dense::Bool,
                                       yt::ColumnPanel{T}, s::ColumnAddress{T}, b,
                                       m::Int) where {P,w,T<:Real}
    z = ntuple(_ -> zero(Vec{P,T}), Val(w))
    i0 = 1
    while i0 <= m
        a1 = a2 = a3 = a4 = z
        q0 = 1
        while q0 <= m
            a1 = congruence_column_chunk(Val(P), Val(w), upper, dense, a1, s, b, i0, q0, m)
            a2 = congruence_column_chunk(Val(P), Val(w), upper, dense, a2, s, b, i0 + P, q0, m)
            a3 = congruence_column_chunk(Val(P), Val(w), upper, dense, a3, s, b, i0 + 2P, q0,
                                         m)
            a4 = congruence_column_chunk(Val(P), Val(w), upper, dense, a4, s, b, i0 + 3P, q0,
                                         m)
            q0 += P
        end
        congruence_column_store!(Val(P), a1, yt, i0, m)
        congruence_column_store!(Val(P), a2, yt, i0 + P, m)
        congruence_column_store!(Val(P), a3, yt, i0 + 2P, m)
        congruence_column_store!(Val(P), a4, yt, i0 + 3P, m)
        i0 += 4P
    end
    return nothing
end

"""
    congruence_column_triangle!(Val(w), Val(upper), α, β, C, yt, b, m)

Store the triangle `upper` of `α*Y*B + β*C` into `C` of order `w`, for `Y`
the transpose of `yt`, `m × w`, and `B` of `m × w` read by `b[q, j]`: each
element from zero over the `m` steps, then `fma_axpy(α, s, β*C[i, j])`,
with -0.0 in place of `β*C[i, j]` for `β == 0`, which does not read C. The
sums of the triangle advance together, one step at a time. Nothing is
checked.
"""
@generated function congruence_column_triangle!(::Val{w}, ::Val{UP}, αT, βT,
                                                C::AbstractMatrix{T}, yt::ColumnPanel{T}, b,
                                                m::Int) where {w,UP,T}
    pairs = [(i, j) for j in 1:w for i in (UP ? (1:j) : (j:w))]
    sums = [:(fma(ys[$i], bs[$j], sums[$k])) for (k, (i, j)) in enumerate(pairs)]
    stores = [:(C[$i, $j] = fma_axpy(αT, sums[$k],
                                     exact_zero(βT) ? negzero : scale(βT, C[$i, $j])))
              for (k, (i, j)) in enumerate(pairs)]
    return quote
        sums = ($([:(zero(T)) for _ in pairs]...),)
        for p in 1:m
            ys = ($([:(yt[p, $i]) for i in 1:w]...),)
            bs = ($([:(b[p, $j]) for j in 1:w]...),)
            sums = ($(sums...),)
        end
        negzero = beta_zero_term(αT, T, T)
        @inbounds begin
            $(stores...)
        end
        return nothing
    end
end
