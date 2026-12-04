# The register tiles of `trsm!` (doc/design.md, section 12): a tile of
# `R W` rows by `NR` columns of `B` that starts from `α` times its elements,
# subtracts the products of the unknowns solved before it, and then solves its
# own unknowns.
#
# Evaluation: the accumulators are loaded from `B` and multiplied by `α`
# (`α == 1` multiplies nothing), as the reference kernel starts each element.
# Step `p` subtracts the product of the vector operand and the broadcast
# operand by `fma` with the vector operand negated, which is the operation of
# `fma_dot(t, -f, g)` for the first factor `f`: a negation is exact, and for a
# complex product either factor may carry it. The steps follow the order of the
# substitution, as the panels give them. Then the tile solves its unknowns in
# the order of the substitution: each one is its accumulator divided by the
# diagonal element (`divide`), and is subtracted from the accumulators of the
# later unknowns of the tile. Every element thus receives the operations of the
# reference kernel in its order, so the results are its bits for every tile,
# except for the sign and payload of NaN results.
#
# Side 'L' (`trsm_tile_left!`): the vector operand is a part of a column of
# `op(A)`, the broadcast operand an element of a solved row of `X`, and the
# unknowns of the tile are its rows. With more than one column and at most
# 64 bytes per real-component vector, each vector is transposed in registers
# into its rows of the `NR` columns: row
# `g` is divided by `op(A)[g, g]` by vectors and subtracted with the broadcast
# elements of column `g` of the diagonal block from the later rows of the
# vector; the solved rows are stored by columns and subtracted from the later
# vectors by lanes. One-column tiles and wider vectors solve one lane at a
# time: the lane
# is divided, stored, broadcast and subtracted with column `g` of the diagonal
# block from the later lanes, which a mask selects.
#
# Side 'R' (`trsm_tile_right!`): the vector operand is a part of a solved
# column of `X`, the broadcast operand an element of `op(A)`, and the
# unknowns of the tile are its columns: each is one vector division per
# vector, and is subtracted with the broadcast elements of a row of the
# diagonal block from the later columns. A complex division by one broadcast
# element takes the branch of Smith's algorithm once, so that every lane
# gets the operations of the scalar `divide`.

"""
    TransposedPanel{T}(p, ld, step)

The address of `op(A)` transposed, read by rows: element `(i, p)` is at
`p + ((i - 1) ld + (p - 1) step) sizeof(T)` with `step` 1 or -1, so that the
steps of a row are contiguous, increasing or decreasing. A tile over whole
blocks of rows reads `W` steps of `W` rows as `W` vectors along the steps and
transposes them in registers (`transposed_rows`); partial blocks and leftover
steps read one element at a time.
"""
struct TransposedPanel{T}
    p::Ptr{T}
    ld::Int
    step::Int
end
@inline Base.pointer(a::TransposedPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.ld + (j - 1) * a.step) * sizeof(T)
@inline Base.getindex(a::TransposedPanel, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

# A transposed panel read in the compute type `T`: of `T` itself, or of a
# narrower storage type through a `ConvertedPanel`, whose loads convert the
# stored elements exactly, as the widened `trsv!` reads `A`.
const TransposedRead{T} = Union{TransposedPanel{T},ConvertedPanel{T,<:TransposedPanel}}
@inline transposed_base(a::TransposedPanel) = a
@inline transposed_base(a::ConvertedPanel) = a.panel

# The panels read one element at a time where a tile needs single elements.
const ElementPanel{T} = Union{StridedPanel{T},TransposedRead{T}}

# The panels of the vector operand: a `ColumnPanel`, possibly with a negative
# column stride, read by vectors, a `TransposedPanel`, possibly converted,
# read by transposed blocks in tiles over whole row blocks and one
# element at a time otherwise, or a `StridedPanel` read one element at a time.
const TrsmPanel{T} = Union{ColumnPanel{T},ElementPanel{T}}

"""
    RoundingPanel{T,S}(p, cs)

The tile of `B` of a widened solve, `T` elements by columns `cs` apart in a
copy of `B` in the compute type `T` (`ColumnPanel`), whose unknowns the
tiles round to the storage type `S` of `B` as they solve them
(`storage_round`): each solved unknown is stored, and used in the later
terms, with the value that the widened reference stores into `B` and reads
back.
"""
struct RoundingPanel{T,S}
    p::Ptr{T}
    cs::Int
end
@inline Base.pointer(a::RoundingPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) + (j - 1) * a.cs) * sizeof(T)
# The panel of the unknowns of a tile: of `B` itself, or of a widened solve.
const SolvePanel{T} = Union{ColumnPanel{T},RoundingPanel{T}}
@inline column_panel(c::RoundingPanel{T}) where {T} = ColumnPanel{T}(c.p, c.cs)
# The panel of `B` from `p` with columns `ld` elements apart: of `B` itself
# for `S = Nothing`, and a rounding panel to the storage type `S` otherwise.
@inline solve_panel(::Type{Nothing}, p::Ptr{T}, ld::Int) where {T} = ColumnPanel{T}(p, ld)
@inline solve_panel(::Type{S}, p::Ptr{T}, ld::Int) where {S,T} = RoundingPanel{T,S}(p, ld)
# The panel of `B` from `p` with rows `rs` and columns `ld` elements apart:
# `solve_panel` for `rs = nothing`, unit stride, and a `StridedPanel`
# otherwise, which the tiles solve by lanes (`trsm_left_lanes!`), loading and
# storing one element at a time.
@inline lane_solve_panel(::Type{S}, p::Ptr, ::Nothing, ld::Int) where {S} =
    solve_panel(S, p, ld)
@inline lane_solve_panel(::Type{Nothing}, p::Ptr{T}, rs::Int, ld::Int) where {T} =
    StridedPanel{T}(p, rs, ld)
# The panels of the unknowns of a tile that solves by lanes.
const LanePanel{T} = Union{SolvePanel{T},StridedPanel{T}}

"""
    storage_round(c, x)

A solved unknown `x`, a vector, a pair of vectors of parts or a scalar,
rounded to the storage type of a `RoundingPanel` and converted back, which
is exact; `x` itself for a `ColumnPanel` or a `StridedPanel`.
"""
@inline storage_round(::Union{ColumnPanel,StridedPanel}, x) = x
@inline storage_round(::RoundingPanel{T,S}, x::Vec{N,F}) where {T,S,N,F} =
    lanes(Vec{N,F}, lanes(Vec{N,real(S)}, x))
@inline storage_round(::RoundingPanel{T,Core.BFloat16}, x::Vec{N,Float32}) where {T,N} =
    bfloat16_widen(bfloat16_round(x))
@inline storage_round(c::RoundingPanel, (xr, xi)::Tuple{Vec,Vec}) =
    (storage_round(c, xr), storage_round(c, xi))
@inline storage_round(::RoundingPanel{T,S}, x::Real) where {T,S} =
    typeof(x)(convert(real(S), store_value(real(S), x)))
@inline storage_round(::RoundingPanel{T,S}, x::Complex) where {T,S} =
    typeof(x)(convert(Complex{real(S)}, store_value(Complex{real(S)}, x)))

"""
    trsm_tile_left!(tile::RegisterTile{W,R,NR,KU}, form, fwd, unit, k, α, a, b, d, c, rows)

Solve the tile of `R W` rows and `NR` columns of `B` at `c` for side 'L':
start from `α` times its elements, subtract the products of column `p` of the
vector operand `a` (`R W` rows of `op(A)`) and row `p` of the broadcast
operand `b` (solved rows of `X`) for `p = 1, ..., k`, then solve the rows of
the tile with the diagonal block `d` of `op(A)`, from the first row with
`fwd` and from the last otherwise, dividing by its diagonal unless `unit`.
Only the first `rows <= R W` rows exist. `α` is of the real type, or
`ScalarParts` for a complex one; `form` states the conjugation of `op(A)`.

A tile of `rows <= (R - 1) W` rows is solved by the tile of `R - 1` vectors,
as `trsm_tile_right!`, `trsm_tile_update!` and `trmm_tile!` do. Every tile
of `R` vectors therefore has whole vectors before its last, whose rows are
the constant `W` (`vector_rows` with `Val(R)`): plain loads and stores, not
masked ones, which NEON emulates with a branch per lane. The rows of each
element take the same operations in every tile, so the bits do not change.

The direction, the diagonal and the rows are run-time values, so that one
compiled tile serves every triangle and flag with the same panels. The row
solve is unrolled over W rows for both directions when the real-component
vector is at most 64 bytes wide. Wider vectors and one-column tiles use a
loop over lanes to avoid quadratic growth of generated code.
"""
@noinline function trsm_tile_left!(::RegisterTile{W,R,NR,KU}, form::TileProduct, fwd::Bool,
                                   unit::Bool, k::Int, α, a::TrsmPanel{T},
                                   b::StridedPanel{T}, d::TrsmPanel{T}, c::LanePanel{T},
                                   rows::Int) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trsm_tile_left!(RegisterTile{W,R - 1,NR,KU}(), form, fwd, unit, k, α, a, b, d, c,
                        rows)
        return nothing
    end
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, c, rows)
    trsm_solve_left!(Val(W), Val(R), Val(NR), fwd, form, unit, d, c, accs, rows)
    return nothing
end

# Solve side L by rows: transpose each vector into W rows of NR columns,
# divide a row by its diagonal with vector arithmetic, and subtract it from
# later rows. Store solved rows by columns and update later vectors by lanes.
# The operations match trsm_left_lane. A single generated function holds
# both substitution directions so inference sees the complete solve.
@generated function trsm_solve_left!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool,
                                     form::TileProduct, unit::Bool, d::TrsmPanel{T},
                                     c::SolvePanel{T}, accs::Tuple,
                                     rows::Int) where {W,R,NR,T<:Real}
    (NR == 1 || W * sizeof(T) > 64) && return quote
        $(Expr(:meta, :inline))
        trsm_left_lanes!(Val($W), Val($R), Val($NR), fwd, form, unit, d, c, accs, rows)
    end
    # Divide one solved row in 32-byte chunks. The next row depends on
    # these quotients, so keep the divisions short.
    cw = min(NR, 32 ÷ sizeof(T))
    chunks = [(o + 1):min(o + cw, NR) for o in 0:cw:(NR - 1)]
    acc(q, s) = Symbol(:a_, q, :_, s)
    row(l, h) = Symbol(:x_, l, :_, h)
    function solve(fwd)
        code = Expr[]
        blocks = fwd ? collect(1:R) : collect(R:-1:1)
        lanes = fwd ? collect(1:W) : collect(W:-1:1)
        for (t, r) in enumerate(blocks)
            body = Expr[]
            push!(body, :(i = $((r - 1) * W)))
            for l in 1:W, (h, qs) in enumerate(chunks)
                push!(body, :($(row(l, h)) = Vec{$(length(qs)),$T}($(Expr(:tuple, (:($(acc(q, r))[$l]) for q in qs)...)))))
            end
            for (k, l) in enumerate(lanes)
                step = Expr[]
                for (h, qs) in enumerate(chunks)
                    U = :(Vec{$(length(qs)),$T})
                    push!(step, :(unit || ($(row(l, h)) = $(row(l, h)) / $U(dl))))
                    push!(step, :($(row(l, h)) = storage_round(c, $(row(l, h)))))
                end
                for g in lanes[(k + 1):end]
                    upd = [:($(row(g, h)) = fma(Vec{$(length(qs)),$T}(e), $(row(l, h)), $(row(g, h))))
                           for (h, qs) in enumerate(chunks)]
                    push!(step, :(if $g <= n
                                      e = -d[i + $g, i + $l]
                                      $(upd...)
                                  end))
                end
                push!(body, :(if $l <= n
                                  dl = unit ? one($T) : d[i + $l, i + $l]
                                  $(step...)
                              end))
            end
            for (h, qs) in enumerate(chunks), (j, q) in enumerate(qs)
                push!(body, :(trsm_store!(V, c, i + 1, $q,
                                          V($(Expr(:tuple, (:($(row(l, h))[$j]) for l in 1:W)...))),
                                          n)))
            end
            for l in lanes, s in blocks[(t + 1):end]
                update = [:($(acc(q, s)) = fma(col, V($(row(l, h))[$j]), $(acc(q, s))))
                          for (h, qs) in enumerate(chunks) for (j, q) in enumerate(qs)]
                push!(body, :(if $l <= n
                                  col = -later_lanes(V, d, $s, i + $l, $fwd, rows)
                                  $(update...)
                              end))
            end
            push!(code, :(n = vector_rows(rows, Val($R), $r, $W)))
            push!(code, :(if n > 0
                              $(body...)
                          end))
        end
        return code
    end
    unpack = [:($(acc(q, s)) = accs[$q][$s]) for q in 1:NR for s in 1:R]
    return quote
        $(Expr(:meta, :inline))
        V = Vec{$W,$T}
        $(unpack...)
        if fwd
            $(solve(true)...)
        else
            $(solve(false)...)
        end
        return nothing
    end
end
# The same for a complex type: the rows hold the real and imaginary parts of
# the columns; `left_divide` divides them as `divide` divides each element,
# and `tile_fma` subtracts with the roles of the operands exchanged, which the
# form exchanges too, so that each element receives the operations of
# `trsm_left_lane`.
@generated function trsm_solve_left!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool,
                                     form::TileProduct{CV,CU,SWAP}, unit::Bool,
                                     d::TrsmPanel{Complex{F}}, c::SolvePanel{Complex{F}},
                                     accs::Tuple, rows::Int) where {W,R,NR,CV,CU,SWAP,F}
    (NR == 1 || W * sizeof(F) > 64) && return quote
        $(Expr(:meta, :inline))
        trsm_left_lanes!(Val($W), Val($R), Val($NR), fwd, form, unit, d, c, accs, rows)
    end
    # Use power-of-two lane counts for complex division, padding the
    # last group instead of generating an irregular vector width.
    cw = min(NR, 32 ÷ sizeof(F))
    chunks = UnitRange{Int}[]
    o = 0
    while o < NR
        w = prevpow(2, min(cw, NR - o))
        push!(chunks, (o + 1):(o + w))
        o += w
    end
    re(q, s) = Symbol(:r_, q, :_, s)
    im(q, s) = Symbol(:i_, q, :_, s)
    xre(l, h) = Symbol(:xr_, l, :_, h)
    xim(l, h) = Symbol(:xi_, l, :_, h)
    rows_form = :(exchanged(form))
    function solve(fwd)
        code = Expr[]
        blocks = fwd ? collect(1:R) : collect(R:-1:1)
        lanes = fwd ? collect(1:W) : collect(W:-1:1)
        for (t, r) in enumerate(blocks)
            body = Expr[]
            push!(body, :(i = $((r - 1) * W)))
            for l in 1:W, (h, qs) in enumerate(chunks)
                U = :(Vec{$(length(qs)),$F})
                push!(body, :($(xre(l, h)) = $U($(Expr(:tuple, (:($(re(q, r))[$l]) for q in qs)...)))))
                push!(body, :($(xim(l, h)) = $U($(Expr(:tuple, (:($(im(q, r))[$l]) for q in qs)...)))))
            end
            for (k, l) in enumerate(lanes)
                step = Expr[]
                for h in eachindex(chunks)
                    push!(step, :(unit || (($(xre(l, h)), $(xim(l, h))) =
                                               left_divide($(xre(l, h)), $(xim(l, h)), dl))))
                    push!(step, :(($(xre(l, h)), $(xim(l, h))) =
                                      storage_round(c, ($(xre(l, h)), $(xim(l, h))))))
                end
                for g in lanes[(k + 1):end]
                    upd = Expr[]
                    for (h, qs) in enumerate(chunks)
                        U = :(Vec{$(length(qs)),$F})
                        push!(upd, :(($(xre(g, h)), $(xim(g, h))) =
                                         tile_fma($rows_form, $(xre(g, h)), $(xim(g, h)),
                                                  $(xre(l, h)), $(xim(l, h)), $U(er), $U(ei))))
                    end
                    push!(step, :(if $g <= n
                                      er, ei = reim(-d[i + $g, i + $l])
                                      $(upd...)
                                  end))
                end
                push!(body, :(if $l <= n
                                  dl = vector_conj(form, complex(parts_or_zero(!unit,
                                       pointer(d, i + $l, i + $l))...))
                                  $(step...)
                              end))
            end
            for (h, qs) in enumerate(chunks), (j, q) in enumerate(qs)
                xr = :(V($(Expr(:tuple, (:($(xre(l, h))[$j]) for l in 1:W)...))))
                xi = :(V($(Expr(:tuple, (:($(xim(l, h))[$j]) for l in 1:W)...))))
                push!(body, :(trsm_store!(V, c, i + 1, $q, ($xr, $xi), n)))
            end
            for l in lanes, s in blocks[(t + 1):end]
                update = Expr[]
                for (h, qs) in enumerate(chunks), (j, q) in enumerate(qs)
                    push!(update, :(($(re(q, s)), $(im(q, s))) =
                                        tile_fma(form, $(re(q, s)), $(im(q, s)), col[1], col[2],
                                                 V($(xre(l, h))[$j]), V($(xim(l, h))[$j]))))
                end
                push!(body, :(if $l <= n
                                  col = tuple_map(-, later_parts(V, d, $s, i + $l, $fwd, rows))
                                  $(update...)
                              end))
            end
            push!(code, :(n = vector_rows(rows, Val($R), $r, $W)))
            push!(code, :(if n > 0
                              $(body...)
                          end))
        end
        return code
    end
    unpack = [:($(f(q, s)) = accs[$k][$q][$s]) for (k, f) in ((1, re), (2, im))
              for q in 1:NR for s in 1:R]
    return quote
        $(Expr(:meta, :inline))
        V = Vec{$W,$F}
        $(unpack...)
        if fwd
            $(solve(true)...)
        else
            $(solve(false)...)
        end
        return nothing
    end
end

# A strided `B`, solved by lanes.
@inline trsm_solve_left!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool, form::TileProduct,
                         unit::Bool, d::TrsmPanel, c::StridedPanel, accs::Tuple,
                         rows::Int) where {W,R,NR} =
    trsm_left_lanes!(Val(W), Val(R), Val(NR), fwd, form, unit, d, c, accs, rows)

# One-column tiles solve by lanes: a row would hold just one element. Wide
# custom tiles use this loop to keep generated code from growing quadratically
# with the lane count. The arithmetic order is the same as the row solve.
@inline function trsm_left_lanes!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool,
                                  form::TileProduct, unit::Bool, d::TrsmPanel,
                                  c::LanePanel, accs::Tuple, rows::Int) where {W,R,NR}
    for s in 1:rows
        g = fwd ? s : rows - s + 1
        accs = trsm_left_lane(Val(W), Val(R), Val(NR), g, fwd, form, unit, d, c, accs,
                              rows)
    end
    return nothing
end



"""
    trsm_tile_right!(tile::RegisterTile{W,R,NR,KU}, form, unit, k, α, a, b, d, c, rows)

Solve the tile of `R W` rows and `NR` columns of `B` at `c` for side 'R':
start from `α` times its elements, subtract the products of column `p` of the
vector operand `a` (solved columns of `X`) and row `p` of the broadcast
operand `b` (`op(A)`) for `p = 1, ..., k`, then solve the columns of the tile
in their order with the diagonal block `d`, dividing by its diagonal unless
`unit`. The panels list the columns in the order of the substitution. Only
the first `rows <= R W` rows exist. `form` states the conjugation of `op(A)`,
the broadcast operand.
"""
@noinline function trsm_tile_right!(::RegisterTile{W,R,NR,KU}, form::TileProduct,
                                    unit::Bool, k::Int, α, a::ColumnPanel{T},
                                    b::StridedPanel{T}, d::StridedPanel{T}, c::SolvePanel{T},
                                    rows::Int) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trsm_tile_right!(RegisterTile{W,R - 1,NR,KU}(), form, unit, k, α, a, b, d, c, rows)
        return nothing
    end
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, c, rows)
    trsm_solve_right!(Val(W), Val(R), Val(NR), form, unit, d, c, accs, rows)
    return nothing
end

"""
    trsm_tile_update!(tile::RegisterTile{W,R,NR,KU}, k, α, a, b, c, rows[, form])

Overwrite the tile of `R W` rows and `NR` columns of `B` at `c` with `α`
times its elements minus the products of column `p` of the panel `a` and
row `p` of the panel `b` for
`p = 1, ..., k`, each subtracted by `fma` in the order of `p` as in
`trsm_tile_left!`, and then stored as they are: the update of the packed
driver of `trsm!`, which continues the substitution of every element where
the solves of earlier blocks left it. Only the first `rows <= R W` rows
exist. The packed driver of `trsm!` packs the operands with their
conjugations and takes the default plain `form`; the blocks in place of the
unpacked driver and the packed `trmm!` pass the form of their products.
"""
@noinline function trsm_tile_update!(::RegisterTile{W,R,NR,KU}, k::Int, α,
                                     a::Union{ColumnPanel{T},SplitPanel},
                                     b::Union{StridedPanel{T},RowPanel{T}},
                                     c::ColumnPanel{T}, rows::Int,
                                     form::TileProduct=TileProduct{false,false,false}()
                                     ) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trsm_tile_update!(RegisterTile{W,R - 1,NR,KU}(), k, α, a, b, c, rows, form)
        return nothing
    end
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, c, rows)
    trsm_tile_store!(Val(W), Val(R), Val(NR), c, accs, rows)
    return nothing
end

# Store the accumulators of a tile, the first `rows` rows of each column.
@inline function trsm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, c::ColumnPanel{T},
                                  accs::Tuple, rows::Int) where {W,R,NR,T<:Real}
    ntuple(Val(NR)) do q
        @inline
        ntuple(@inline(r -> trsm_store!(Vec{W,T}, c, (r - 1) * W + 1, q, accs[q][r],
                                        vector_rows(rows, Val(R), r, W))), Val(R))
        return nothing
    end
    return nothing
end
@inline function trsm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, c::ColumnPanel{Complex{F}},
                                  accs::Tuple, rows::Int) where {W,R,NR,F}
    res, ims = accs
    ntuple(Val(NR)) do q
        @inline
        ntuple(@inline(r -> trsm_store!(Vec{W,F}, c, (r - 1) * W + 1, q,
                                        (res[q][r], ims[q][r]),
                                        vector_rows(rows, Val(R), r, W))),
               Val(R))
        return nothing
    end
    return nothing
end

# The accumulators after the start and the k steps: with every row of the
# tile, by whole vectors, or with the first `rows`, by masks.
@inline function trsm_tile_sum(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, form::TileProduct,
                               k::Int, α, a, b, c, rows::Int) where {W,R,NR,KU}
    if rows >= R * W
        accs = trsm_tile_start(Val(W), Val(R), Val(NR), α, c, nothing)
        return trsm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, k, a, b,
                                            accs, nothing)
    else
        accs = trsm_tile_start(Val(W), Val(R), Val(NR), α, c, rows)
        return trsm_tile_accumulate(Val(W), Val(R), Val(NR), Val(KU), form, k, a, b,
                                            accs, rows)
    end
end

# W elements of column p of a panel from row i, the first `rows` of them and
# zeros after them with `rows::Int`: one vector load from a column panel, one
# load per element otherwise.
@inline trsm_column(::Type{V}, a::ColumnPanel, i::Int, p::Int, ::Nothing) where {V<:Vec} =
    vload(V, pointer(a, i, p))
@inline trsm_column(::Type{Vec{W,T}}, a::ColumnPanel{T}, i::Int, p::Int,
                    rows::Int) where {W,T} =
    vload(Vec{W,T}, pointer(a, i, p), lane_mask(Val(W), rows))
@inline trsm_column(::Type{Vec{W,T}}, a::ElementPanel{T}, i::Int, p::Int,
                    rows::Union{Nothing,Int}) where {W,T<:Real} =
    Vec{W,T}(ntuple(@inline(l -> rows === nothing || l <= rows ? a[i + l - 1, p] : zero(T)),
                    Val(W)))

@inline trsm_column(::Type{V}, c::RoundingPanel, i::Int, p::Int, rows) where {V<:Vec} =
    trsm_column(V, column_panel(c), i, p, rows)

# The parts of W complex elements of column p from row i, as `trsm_column`.
@inline trsm_parts(::Type{V}, a::Union{ColumnPanel,SplitPanel}, i::Int, p::Int,
                    rows) where {V<:Vec} =
    panel_parts(V, a, i, p, rows)
@inline function trsm_parts(::Type{Vec{W,F}}, a::ElementPanel{Complex{F}}, i::Int, p::Int,
                            rows::Union{Nothing,Int}) where {W,F}
    z = ntuple(@inline(l -> element_parts(rows === nothing || l <= rows, a, i + l - 1, p)),
               Val(W))
    return (Vec{W,F}(tuple_map(t -> t[1], z)), Vec{W,F}(tuple_map(t -> t[2], z)))
end

@inline trsm_parts(::Type{V}, c::RoundingPanel, i::Int, p::Int, rows) where {V<:Vec} =
    trsm_parts(V, column_panel(c), i, p, rows)

# Choose each real component independently between its load and zero, without
# reading when load is false. Avoid a composite complex constant: constant
# folding across package-image partitions can otherwise change the load path.
@inline function parts_or_zero(load::Bool, p::Ptr{Complex{F}}) where {F}
    q = Ptr{F}(p)
    return (load ? unsafe_load(q) : zero(F), load ? unsafe_load(q + sizeof(F)) : zero(F))
end
# The parts of element (i, j) of a complex panel in its compute type, or
# zeros without reading when load is false.
@inline element_parts(load::Bool, a, i::Int, j::Int) = parts_or_zero(load, pointer(a, i, j))
@inline element_parts(load::Bool, a::ConvertedPanel{Complex{F}}, i::Int, j::Int) where {F} =
    map(F, element_parts(load, a.panel, i, j))

# The accumulators at the start: α times the elements of the tile, with
# zeros in the rows that do not exist.
@inline function trsm_tile_start(::Val{W}, ::Val{R}, ::Val{NR}, α::T, c::LanePanel{T},
                                 rows) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    one_α = alpha_one(α)
    return ntuple(@inline(q -> ntuple(@inline(r -> begin
                                                  v = trsm_column(V, c, (r - 1) * W + 1, q,
                                                                  vector_rows(rows, Val(R),
                                                                              r, W))
                                                  one_α ? v : V(α) * v
                                              end), Val(R))), Val(NR))
end
@inline function trsm_tile_start(::Val{W}, ::Val{R}, ::Val{NR}, α::ScalarParts{F},
                                 c::LanePanel{Complex{F}}, rows) where {W,R,NR,F}
    if alpha_one(α)
        return trsm_tile_start_parts(Val(W), Val(R), Val(NR), nothing, c, rows)
    elseif α.complex
        return trsm_tile_start_parts(Val(W), Val(R), Val(NR), complex(α.re, α.im), c,
                                             rows)
    else
        return trsm_tile_start_parts(Val(W), Val(R), Val(NR), α.re, c, rows)
    end
end
@inline function trsm_tile_start_parts(::Val{W}, ::Val{R}, ::Val{NR}, α,
                                       c::LanePanel{Complex{F}}, rows) where {W,R,NR,F}
    V = Vec{W,F}
    cols = ntuple(@inline(q -> begin
                              parts = ntuple(@inline(r -> begin
                                                         re, im = trsm_parts(V, c,
                                                                             (r - 1) * W + 1,
                                                                             q,
                                                                             vector_rows(rows,
                                                                                         Val(R),
                                                                                         r,
                                                                                         W))
                                                         α === nothing ? (re, im) :
                                                         split_scale(α, re, im)
                                                     end), Val(R))
                              (tuple_map(first, parts), tuple_map(last, parts))
                          end), Val(NR))
    return (tuple_map(first, cols), tuple_map(last, cols))
end

# The k steps: KU per iteration, then the rest one at a time.
@inline function trsm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, k::Int, a, b, accs,
                                      rows) where {W,R,NR,KU}
    p = 1
    while p + KU - 1 <= k
        for u in 0:(KU - 1)
            accs = trsm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p + u,
                                          rows)
        end
        p += KU
    end
    while p <= k
        accs = trsm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, rows)
        p += 1
    end
    return accs
end

# Load W inner steps of W rows and transpose them in registers.
# Handle remaining steps individually. This replaces strided scalar loads
# without changing substitution order.
@inline function trsm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                      form::TileProduct, k::Int, a::TransposedRead, b,
                                      accs, ::Nothing) where {W,R,NR,KU}
    p = 1
    while p + W - 1 <= k
        accs = trsm_transposed_steps(Val(W), Val(R), Val(NR), form, accs, a, b, p)
        p += W
    end
    while p <= k
        accs = trsm_tile_step(Val(W), Val(R), Val(NR), form, accs, a, b, p, nothing)
        p += 1
    end
    return accs
end

# Steps p, ..., p + W - 1 of every vector of the tile, from the transposed
# blocks of the rows of each vector.
@inline function trsm_transposed_steps(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                       accs::Tuple, a::TransposedRead{T}, b,
                                       p::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    news = ntuple(Val(R)) do r
        @inline
        rows = transposed_rows(V, a, r, p)
        return transposed_apply(Val(W), Val(NR), form, rows, b, p, tuple_map(acc -> acc[r], accs))
    end
    return ntuple(@inline(j -> ntuple(@inline(r -> news[r][j]), Val(R))), Val(NR))
end

# The W steps of a transposed block, one after the other, onto the
# accumulators `cols` of the NR columns of one vector, as straight-line code.
@generated function transposed_apply(::Val{W}, ::Val{NR}, form::TileProduct, rows::Tuple,
                                     b, p::Int, cols::Tuple) where {W,NR}
    body = Expr[]
    for q in 1:W
        step = Expr(:tuple, (:(transposed_step(form, rows, $q, b, p, cols, $j)) for j in 1:NR)...)
        push!(body, :(cols = $step))
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return cols
    end
end
@inline function transposed_step(::TileProduct, rows::Tuple{Vararg{Vec}}, q::Int, b, p::Int,
                                 cols::Tuple, j::Int)
    V = typeof(rows[q])
    return fma(-rows[q], V(b[p + q - 1, j]), cols[j])
end
@inline function transposed_step(form::TileProduct, (rre, rim)::Tuple{Tuple,Tuple}, q::Int,
                                 b, p::Int, cols::Tuple, j::Int)
    V = typeof(rre[1])
    u = b[p + q - 1, j]
    return tile_fma(form, cols[j][1], cols[j][2], -rre[q], -rim[q], V(real(u)), V(imag(u)))
end
@inline function trsm_transposed_steps(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                       accs::Tuple, a::TransposedRead{Complex{F}}, b,
                                       p::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    news = ntuple(Val(R)) do r
        @inline
        rre, rim = transposed_row_parts(V, a, r, p)
        cols = ntuple(@inline(j -> (res[j][r], ims[j][r])), Val(NR))
        cols = transposed_apply(Val(W), Val(NR), form, (rre, rim), b, p, cols)
        return (tuple_map(first, cols), tuple_map(last, cols))
    end
    return (ntuple(@inline(j -> ntuple(@inline(r -> news[r][1][j]), Val(R))), Val(NR)),
            ntuple(@inline(j -> ntuple(@inline(r -> news[r][2][j]), Val(R))), Val(NR)))
end

# The W vectors of the rows of vector r of a tile at steps p, ..., p + W - 1, in
# the order of the steps: W vectors along the steps, one per row, from the
# lowest address of the block, with the lanes converted to the compute type
# (`load_lanes`), transposed, and reversed when the steps decrease in memory.
@inline function transposed_rows(::Type{Vec{W,T}}, a::TransposedRead{T}, r::Int,
                                 p::Int) where {W,T}
    s = transposed_base(a)
    low = s.step == 1 ? p : p + W - 1
    cols = ntuple(@inline(c -> load_lanes(Vec{W,T}, pointer(s, (r - 1) * W + c, low))),
                  Val(W))
    rows = transpose_square(Val(W), cols)
    return s.step == 1 ? rows : reverse(rows)
end
@inline function transposed_row_parts(::Type{Vec{W,F}}, a::TransposedRead{Complex{F}},
                                      r::Int, p::Int) where {W,F}
    s = transposed_base(a)
    low = s.step == 1 ? p : p + W - 1
    cols = ntuple(@inline(c -> deinterleave(load_lanes(Vec{2W,F},
                                                       parts_pointer(pointer(s,
                                                                             (r - 1) * W + c,
                                                                             low))))), Val(W))
    rre = transpose_square(Val(W), tuple_map(first, cols))
    rim = transpose_square(Val(W), tuple_map(last, cols))
    return s.step == 1 ? (rre, rim) : (reverse(rre), reverse(rim))
end
@inline parts_pointer(p::Ptr{Complex{R}}) where {R} = Ptr{R}(p)

# Step p: the negated column p of the vector operand times each element of
# row p of the broadcast operand, subtracted from the accumulators of its
# column.
@inline function trsm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, ::TileProduct, accs::Tuple,
                                a::TrsmPanel{T}, b, p::Int, rows) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    as = ntuple(@inline(r -> -trsm_column(V, a, (r - 1) * W + 1, p,
                                          vector_rows(rows, Val(R), r, W))), Val(R))
    return ntuple(@inline(j -> gemm_tile_column(accs[j], as, V(b[p, j]))), Val(NR))
end
@inline function trsm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                accs::Tuple,
                                a::Union{TrsmPanel{Complex{F}},SplitPanel{F}}, b, p::Int,
                                rows) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    as = ntuple(@inline(r -> tuple_map(-, trsm_parts(V, a, (r - 1) * W + 1, p,
                                               vector_rows(rows, Val(R), r, W)))), Val(R))
    cols = ntuple(@inline(j -> begin
                              u = b[p, j]
                              gemm_tile_column(form, res[j], ims[j], as, V(real(u)),
                                               V(imag(u)))
                          end), Val(NR))
    return (tuple_map(first, cols), tuple_map(last, cols))
end

# Row g: the unknowns of row g in each column, stored, and subtracted with
# column g of the diagonal block from the rows after g in the order of the
# substitution, which a mask selects; the accumulators of row g and of the
# rows before it are not used again.
@inline function trsm_left_lane(::Val{W}, ::Val{R}, ::Val{NR}, g::Int, fwd::Bool,
                                form::TileProduct, unit::Bool, d::TrsmPanel{T},
                                c::LanePanel{T}, accs::Tuple, rows::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    r, l = (g - 1) ÷ W + 1, (g - 1) % W + 1
    dg = unit ? zero(T) : d[g, g]
    xs = ntuple(@inline(q -> begin
                            x = storage_round(c, trsm_divide(unit, tile_lane(accs[q], r, l),
                                                             dg))
                            unsafe_store!(pointer(c, g, q), x)
                            V(x)
                        end), Val(NR))
    col = ntuple(@inline(s -> later_lanes(V, d, s, g, fwd, rows)), Val(R))
    return ntuple(@inline(q -> ntuple(@inline(s -> fma(-col[s], xs[q], accs[q][s])), Val(R))),
                  Val(NR))
end
@inline function trsm_left_lane(::Val{W}, ::Val{R}, ::Val{NR}, g::Int, fwd::Bool,
                                form::TileProduct, unit::Bool, d::TrsmPanel{Complex{F}},
                                c::LanePanel{Complex{F}}, accs::Tuple,
                                rows::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    r, l = (g - 1) ÷ W + 1, (g - 1) % W + 1
    dg = vector_conj(form, complex(element_parts(!unit, d, g, g)...))
    xs = ntuple(@inline(q -> begin
                            t = complex(tile_lane(res[q], r, l), tile_lane(ims[q], r, l))
                            x = storage_round(c, trsm_divide(unit, t, dg))
                            unsafe_store!(pointer(c, g, q), x)
                            (V(real(x)), V(imag(x)))
                        end), Val(NR))
    col = ntuple(@inline(s -> tuple_map(-, later_parts(V, d, s, g, fwd, rows))), Val(R))
    cols = ntuple(@inline(q -> begin
                              parts = ntuple(@inline(s -> tile_fma(form, res[q][s], ims[q][s],
                                                                   col[s][1], col[s][2],
                                                                   xs[q][1], xs[q][2])),
                                             Val(R))
                              (tuple_map(first, parts), tuple_map(last, parts))
                          end), Val(NR))
    return (tuple_map(first, cols), tuple_map(last, cols))
end

# Lane l of vector r of the accumulators `vs` of a column, for run-time r and l.
@inline function tile_lane(vs::Tuple, r::Int, l::Int)
    x = @inbounds vs[1][l]
    for s in 2:length(vs)
        x = ifelse(s == r, (@inbounds vs[s][l]), x)
    end
    return x
end

# The lanes of column g of the diagonal block in vector s that come after g in
# the order of the substitution and exist, and zeros in the others, by a
# masked load from a column panel and by single loads otherwise.
@inline function later_lanes(::Type{Vec{W,T}}, d::ColumnPanel{T}, s::Int, g::Int,
                             fwd::Bool, rows::Int) where {W,T}
    first, last = later_range(Val(W), s, g, fwd, rows)
    return vload(Vec{W,T}, pointer(d, (s - 1) * W + 1, g), lane_range(Val(W), first, last))
end
@inline function later_lanes(::Type{Vec{W,T}}, d::ElementPanel{T}, s::Int, g::Int,
                             fwd::Bool, rows::Int) where {W,T}
    first, last = later_range(Val(W), s, g, fwd, rows)
    i = (s - 1) * W
    return Vec{W,T}(ntuple(@inline(l -> first <= l <= last ? d[i + l, g] : zero(T)), Val(W)))
end
@inline function later_parts(::Type{Vec{W,F}}, d::ColumnPanel{Complex{F}}, s::Int, g::Int,
                             fwd::Bool, rows::Int) where {W,F}
    first, last = later_range(Val(W), s, g, fwd, rows)
    v = vload(Vec{2W,F}, Ptr{F}(pointer(d, (s - 1) * W + 1, g)),
              lane_range(Val(2W), 2first - 1, 2last))
    return deinterleave(v)
end
@inline function later_parts(::Type{Vec{W,F}}, d::ElementPanel{Complex{F}}, s::Int, g::Int,
                             fwd::Bool, rows::Int) where {W,F}
    first, last = later_range(Val(W), s, g, fwd, rows)
    i = (s - 1) * W
    z = ntuple(@inline(l -> element_parts(first <= l <= last, d, i + l, g)), Val(W))
    return (Vec{W,F}(tuple_map(t -> t[1], z)), Vec{W,F}(tuple_map(t -> t[2], z)))
end

# The lanes of vector s, from 1 to W, after g in the order of the substitution
# and within the rows that exist; `first > last` for none.
@inline function later_range(::Val{W}, s::Int, g::Int, fwd::Bool, rows::Int) where {W}
    i = (s - 1) * W
    last = min(W, rows - i)
    return fwd ? (max(1, g - i + 1), last) : (1, min(last, g - i - 1))
end

# t divided by the diagonal element, or t itself for a unit diagonal.
@inline trsm_divide(unit::Bool, t, a) = unit ? t : divide(t, a)

# The solve of side 'R': the columns q of the tile in their order, as
# straight-line code.
@generated function trsm_solve_right!(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                      unit::Bool, d, c, accs, rows) where {W,R,NR}
    steps = [:(accs = trsm_right_column(Val($W), Val($R), Val($NR), Val($q), form, unit, d,
                                        c, accs, rows)) for q in 1:NR]
    return quote
        $(Expr(:meta, :inline))
        $(steps...)
        return nothing
    end
end

# Column q: its vectors divided by the diagonal element, stored, and
# subtracted with the elements of row q of the diagonal block from the later
# columns.
@inline function trsm_right_column(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{q},
                                   form::TileProduct, unit::Bool, d::StridedPanel{T},
                                   c::SolvePanel{T}, accs::Tuple,
                                   rows) where {W,R,NR,q,T<:Real}
    V = Vec{W,T}
    dq = unit ? zero(V) : V(d[q, q])
    xs = ntuple(@inline(r -> storage_round(c, unit ? accs[q][r] : accs[q][r] / dq)), Val(R))
    ntuple(Val(R)) do r
        @inline
        trsm_store!(V, c, (r - 1) * W + 1, q, xs[r], vector_rows(rows, Val(R), r, W))
        return nothing
    end
    nx = tuple_map(-, xs)
    return ntuple(@inline(j -> j > q ? gemm_tile_column(accs[j], nx, V(d[q, j])) : accs[j]),
                  Val(NR))
end
@inline function trsm_right_column(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{q},
                                   form::TileProduct, unit::Bool,
                                   d::StridedPanel{Complex{F}}, c::SolvePanel{Complex{F}},
                                   accs::Tuple, rows) where {W,R,NR,q,F}
    V = Vec{W,F}
    res, ims = accs
    solved = unit ? ntuple(@inline(r -> (res[q][r], ims[q][r])), Val(R)) :
             divide_parts(V, res[q], ims[q], broadcast_conj(form, d[q, q]))
    xs = ntuple(@inline(r -> storage_round(c, solved[r])), Val(R))
    ntuple(Val(R)) do r
        @inline
        trsm_store!(V, c, (r - 1) * W + 1, q, xs[r], vector_rows(rows, Val(R), r, W))
        return nothing
    end
    nx = tuple_map(x -> tuple_map(-, x), xs)
    cols = ntuple(@inline(j -> begin
                              j > q || return (res[j], ims[j])
                              u = d[q, j]
                              ur, ui = V(real(u)), V(imag(u))
                              parts = ntuple(@inline(r -> tile_fma(form, res[j][r], ims[j][r],
                                                                   nx[r][1], nx[r][2], ur,
                                                                   ui)), Val(R))
                              (tuple_map(first, parts), tuple_map(last, parts))
                          end), Val(NR))
    return (tuple_map(first, cols), tuple_map(last, cols))
end

# Store a vector of the tile, or its first `rows < W` elements by a mask,
# converted to the element type of `c` when the register type differs.
@inline function trsm_store!(::Type{Vec{W,F}}, c::SolvePanel{T}, i::Int, q::Int, x::Vec,
                             rows::Int) where {W,F,T<:Real}
    v = lanes(Vec{W,T}, x)
    rows >= W ? vstore(v, pointer(c, i, q)) :
    vstore(v, pointer(c, i, q), lane_mask(Val(W), rows))
    return nothing
end
@inline function trsm_store!(::Type{Vec{W,F}}, c::SolvePanel{Complex{R}}, i::Int, q::Int,
                             (xr, xi)::Tuple, rows::Int) where {W,F,R}
    v = lanes(Vec{2W,R}, interleave(xr, xi))
    p = Ptr{R}(pointer(c, i, q))
    rows >= W ? vstore(v, p) : vstore(v, p, lane_mask(Val(2W), 2rows))
    return nothing
end
