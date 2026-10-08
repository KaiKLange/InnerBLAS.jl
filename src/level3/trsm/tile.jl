# The register tiles of `trsm!` (implementation plan, section 3.12): a tile of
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
# unknowns of the tile are its rows. With more than one column, each vector of
# the tile is transposed in registers into its rows of the `NR` columns: row
# `g` is divided by `op(A)[g, g]` by vectors and subtracted with the broadcast
# elements of column `g` of the diagonal block from the later rows of the
# vector; the solved rows are stored by columns and subtracted from the later
# vectors by lanes. A tile of one column solves one lane at a time: the lane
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
    StridedPanel{T}(p, rs, cs)

The address of a matrix whose rows and columns are `rs` and `cs` elements
apart, either of which may be negative: element `(i, j)` is at
`p + ((i - 1) rs + (j - 1) cs) sizeof(T)`. `trsm!` reads a panel of
`op(A)` or of `X` in the order of the substitution with it, from the last row or
column when the substitution runs backward. The caller keeps the array alive
with `GC.@preserve` while the address is used.
"""
struct StridedPanel{T}
    p::Ptr{T}
    rs::Int
    cs::Int
end
@inline Base.pointer(a::StridedPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::StridedPanel, i::Integer, j::Integer) = unsafe_load(pointer(a, i, j))

"""
    TransposedPanel{T}(p, ld, step)

The address of `op(A)` transposed, read by rows: element `(i, p)` is at
`p + ((i - 1) ld + (p - 1) step) sizeof(T)` with `step` 1 or -1, so that the
steps of a row are contiguous, increasing or decreasing. A tile reads `W`
steps of `W` rows as `W` vectors along the steps and transposes them in
registers (`transposed_rows`), where the rows of `A` would take one load per
element.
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

# The panels read one element at a time where a tile needs single elements.
const ElementPanel{T} = Union{StridedPanel{T},TransposedPanel{T}}

# The panels of the vector operand: a `ColumnPanel`, possibly with a negative
# column stride, read by vectors, a `TransposedPanel`, read by transposed
# blocks, or a `StridedPanel` read one element at a time.
const TrsmPanel{T} = Union{ColumnPanel{T},ElementPanel{T}}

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

The direction, the diagonal and the rows are run-time values, so that one
compiled tile serves every triangle and flag with the same panels: with these
as types, the tiles added 48 MB to the package image of 56 MB, against 7 MB.
The solve by rows is unrolled over the `W` rows of a vector for both
directions, which added 4.8 MB to an image of 76 MB; a tile of one column
solves by a loop over the lanes.
"""
@noinline function trsm_tile_left!(::RegisterTile{W,R,NR,KU}, form::TileProduct, fwd::Bool,
                                   unit::Bool, k::Int, α, a::TrsmPanel{T},
                                   b::StridedPanel{T}, d::TrsmPanel{T}, c::ColumnPanel{T},
                                   rows::Int) where {W,R,NR,KU,T}
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, c, rows)
    trsm_solve_left!(Val(W), Val(R), Val(NR), fwd, form, unit, d, c, accs, rows)
    return nothing
end

# The solve of side 'L' for a real type, by rows: each vector of the tile in
# the order of the substitution, transposed in registers into W rows of the NR
# columns, so that each row is divided by its diagonal element with one vector
# division and subtracted from the later rows of the vector with one vector
# `fma` per row; the rows of a solved vector are then stored by columns and
# subtracted from the later vectors by lanes. Each element receives the
# operations of `trsm_left_lane`, which took 3 to 4 times the time of MKL on a
# Xeon W-2145 for its scalar divisions, one lane of every column at a time.
# One generated function holds the whole solve for both directions: the
# generated helpers that it replaced were not inferred when called from
# another generated function.
@generated function trsm_solve_left!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool,
                                     form::TileProduct, unit::Bool, d::TrsmPanel{T},
                                     c::ColumnPanel{T}, accs::Tuple,
                                     rows::Int) where {W,R,NR,T<:Real}
    NR == 1 && return quote
        $(Expr(:meta, :inline))
        trsm_left_lanes!(Val($W), Val($R), Val(1), fwd, form, unit, d, c, accs, rows)
    end
    # The columns of a row in chunks of 32 bytes: a division of 32 bytes has
    # about half the latency of one of 64 bytes on a Xeon W-2145, and the rows
    # of a vector are solved one after the other.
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
            push!(code, :(n = vector_rows(rows, $r, $W)))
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
                                     d::TrsmPanel{Complex{F}}, c::ColumnPanel{Complex{F}},
                                     accs::Tuple, rows::Int) where {W,R,NR,CV,CU,SWAP,F}
    NR == 1 && return quote
        $(Expr(:meta, :inline))
        trsm_left_lanes!(Val($W), Val($R), Val(1), fwd, form, unit, d, c, accs, rows)
    end
    cw = min(NR, 32 ÷ sizeof(F))
    chunks = [(o + 1):min(o + cw, NR) for o in 0:cw:(NR - 1)]
    re(q, s) = Symbol(:r_, q, :_, s)
    im(q, s) = Symbol(:i_, q, :_, s)
    xre(l, h) = Symbol(:xr_, l, :_, h)
    xim(l, h) = Symbol(:xi_, l, :_, h)
    rows_form = :(TileProduct{$CU,$CV,$(!SWAP)}())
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
                                  dl = unit ? one(Complex{$F}) :
                                       vector_conj(form, d[i + $l, i + $l])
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
                                  col = map(-, later_parts(V, d, $s, i + $l, $fwd, rows))
                                  $(update...)
                              end))
            end
            push!(code, :(n = vector_rows(rows, $r, $W)))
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

# The vectors of parts (tr, ti) divided by the complex `a` as `divide` divides
# each element: the branch of Smith's algorithm, the ratio and the
# denominator are those of the scalar `a`, the rest is done by lanes.
@inline function left_divide(tr::V, ti::V, a::Complex) where {V<:Vec}
    ar, ai = reim(a)
    s = abs(ar) >= abs(ai)
    c, d = s ? (ar, ai) : (ai, ar)
    r = d / c
    e = V(fma(d, r, c))
    rv = V(r)
    p, q = s ? (tr, ti) : (ti, tr)
    v = fma(-p, rv, q) / e
    return (fma(q, rv, p) / e, s ? v : -v)
end
# A tile of one column, for the last columns of `B` and for `trsv!`, solves
# by lanes: by rows, each row would hold one element, and the unrolled solve
# would add to the package image without a gain.
@inline function trsm_left_lanes!(::Val{W}, ::Val{R}, ::Val{NR}, fwd::Bool,
                                  form::TileProduct, unit::Bool, d::TrsmPanel,
                                  c::ColumnPanel, accs::Tuple, rows::Int) where {W,R,NR}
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
                                    b::StridedPanel{T}, d::StridedPanel{T}, c::ColumnPanel{T},
                                    rows::Int) where {W,R,NR,KU,T}
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), form, k, α, a, b, c, rows)
    trsm_solve_right!(Val(W), Val(R), Val(NR), form, unit, d, c, accs, rows)
    return nothing
end

"""
    trsm_tile_update!(tile::RegisterTile{W,R,NR,KU}, k, α, a, b, c, rows)

Overwrite the tile of `R W` rows and `NR` columns of `B` at `c` with `α`
times its elements minus the products of column `p` of the packed
micro-panel `a` and row `p` of the packed micro-panel `b` for
`p = 1, ..., k`, each subtracted by `fma` in the order of `p` as in
`trsm_tile_left!`, and then stored as they are: the update of the packed
driver of `trsm!`, which continues the substitution of every element where
the solves of earlier blocks left it. Only the first `rows <= R W` rows
exist. The operands are packed with their conjugations, so the products have
the plain form.
"""
@noinline function trsm_tile_update!(::RegisterTile{W,R,NR,KU}, k::Int, α,
                                     a::Union{ColumnPanel{T},SplitPanel},
                                     b::StridedPanel{T}, c::ColumnPanel{T},
                                     rows::Int) where {W,R,NR,KU,T}
    accs = trsm_tile_sum(Val(W), Val(R), Val(NR), Val(KU), TileProduct{false,false,false}(),
                         k, α, a, b, c, rows)
    trsm_tile_store!(Val(W), Val(R), Val(NR), c, accs, rows)
    return nothing
end

# Store the accumulators of a tile, the first `rows` rows of each column.
@inline function trsm_tile_store!(::Val{W}, ::Val{R}, ::Val{NR}, c::ColumnPanel{T},
                                  accs::Tuple, rows::Int) where {W,R,NR,T<:Real}
    ntuple(Val(NR)) do q
        @inline
        ntuple(@inline(r -> trsm_store!(Vec{W,T}, c, (r - 1) * W + 1, q, accs[q][r],
                                        vector_rows(rows, r, W))), Val(R))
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
                                        (res[q][r], ims[q][r]), vector_rows(rows, r, W))),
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

# The rows of vector `r` of a tile that exist: all, or of the first `rows` rows
# of the tile those in this vector, between 0 and W.
@inline vector_rows(::Nothing, r::Int, W::Int) = nothing
@inline vector_rows(rows::Int, r::Int, W::Int) = clamp(rows - (r - 1) * W, 0, W)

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
    Vec{W,T}(ntuple(@inline(l -> rows === nothing || l <= rows ?
                                 unsafe_load(pointer(a, i + l - 1, p)) : zero(T)), Val(W)))

# The parts of W complex elements of column p from row i, as `trsm_column`.
@inline trsm_parts(::Type{V}, a::Union{ColumnPanel,SplitPanel}, i::Int, p::Int,
                    rows) where {V<:Vec} =
    panel_parts(V, a, i, p, rows)
@inline function trsm_parts(::Type{Vec{W,F}}, a::ElementPanel{Complex{F}}, i::Int, p::Int,
                            rows::Union{Nothing,Int}) where {W,F}
    z = ntuple(@inline(l -> parts_or_zero(rows === nothing || l <= rows,
                                          pointer(a, i + l - 1, p))), Val(W))
    return (Vec{W,F}(map(t -> t[1], z)), Vec{W,F}(map(t -> t[2], z)))
end

# The real and imaginary parts of the complex element at `p`, or two zeros
# without a read if `load` is false. The parts are chosen one at a time: a
# choice between a loaded complex value and `zero(Complex{F})` compiles to a
# load from a choice of two addresses, one of them a constant in memory, which
# LLVM folds only if that constant is in the same partition of the package
# image (implementation plan, section 1.5); in an image of 8 partitions the
# tiles of the transposed `trsv!` took 1.3 times as long.
@inline function parts_or_zero(load::Bool, p::Ptr{Complex{F}}) where {F}
    q = Ptr{F}(p)
    return (load ? unsafe_load(q) : zero(F), load ? unsafe_load(q + sizeof(F)) : zero(F))
end

# Whether α multiplies nothing: a real 1, or a complex 1 + 0im, as `isone`
# decides in the reference kernel.
@inline alpha_one(α::Real) = isone(α)
@inline alpha_one(α::ScalarParts) = isone(α.re) && iszero(α.im)

# The accumulators at the start: α times the elements of the tile, with
# zeros in the rows that do not exist.
@inline function trsm_tile_start(::Val{W}, ::Val{R}, ::Val{NR}, α::T, c::ColumnPanel{T},
                                 rows) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    one_α = alpha_one(α)
    return ntuple(@inline(q -> ntuple(@inline(r -> begin
                                                  v = trsm_column(V, c, (r - 1) * W + 1, q,
                                                                  vector_rows(rows, r, W))
                                                  one_α ? v : V(α) * v
                                              end), Val(R))), Val(NR))
end
@inline function trsm_tile_start(::Val{W}, ::Val{R}, ::Val{NR}, α::ScalarParts{F},
                                 c::ColumnPanel{Complex{F}}, rows) where {W,R,NR,F}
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
                                       c::ColumnPanel{Complex{F}}, rows) where {W,R,NR,F}
    V = Vec{W,F}
    cols = ntuple(@inline(q -> begin
                              parts = ntuple(@inline(r -> begin
                                                         re, im = trsm_parts(V, c,
                                                                             (r - 1) * W + 1,
                                                                             q,
                                                                             vector_rows(rows,
                                                                                         r,
                                                                                         W))
                                                         α === nothing ? (re, im) :
                                                         split_scale(α, re, im)
                                                     end), Val(R))
                              (map(first, parts), map(last, parts))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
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

# The k steps of a transposed panel for a tile of one column with all its
# rows, the tile of `trsv!` and `trmv!`: blocks of W steps, each read as W
# vectors along the steps of W rows and transposed in registers, then the
# steps left one element at a time. The steps of a block are applied in their
# order, so the operations are those of the steps one at a time. The tiles of
# more columns, those of `trsm!`, load single elements: there the blocks took
# 0.79 of the time of 256 × 256 Float64 on a Xeon W-2145, but their unrolled
# code, inlined into every tile, added 4.2 MB to the package image, and
# `trsm!` with a workspace packs the larger of these problems
# (`TRSM_THRESHOLDS`).
@inline function trsm_tile_accumulate(::Val{W}, ::Val{R}, ::Val{1}, ::Val{KU},
                                      form::TileProduct, k::Int, a::TransposedPanel, b,
                                      accs, ::Nothing) where {W,R,KU}
    NR = 1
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
                                       accs::Tuple, a::TransposedPanel{T}, b,
                                       p::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    news = ntuple(Val(R)) do r
        @inline
        rows = transposed_rows(V, a, r, p)
        return transposed_apply(Val(W), Val(NR), form, rows, b, p, map(acc -> acc[r], accs))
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
                                       accs::Tuple, a::TransposedPanel{Complex{F}}, b,
                                       p::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    news = ntuple(Val(R)) do r
        @inline
        rre, rim = transposed_row_parts(V, a, r, p)
        cols = ntuple(@inline(j -> (res[j][r], ims[j][r])), Val(NR))
        cols = transposed_apply(Val(W), Val(NR), form, (rre, rim), b, p, cols)
        return (map(first, cols), map(last, cols))
    end
    return (ntuple(@inline(j -> ntuple(@inline(r -> news[r][1][j]), Val(R))), Val(NR)),
            ntuple(@inline(j -> ntuple(@inline(r -> news[r][2][j]), Val(R))), Val(NR)))
end

# The W vectors of the rows of vector r of a tile at steps p, ..., p + W - 1, in
# the order of the steps: W vectors along the steps, one per row, from the
# lowest address of the block, transposed, and reversed when the steps
# decrease in memory.
@inline function transposed_rows(::Type{Vec{W,T}}, a::TransposedPanel{T}, r::Int,
                                 p::Int) where {W,T}
    low = a.step == 1 ? p : p + W - 1
    cols = ntuple(@inline(c -> vload(Vec{W,T}, pointer(a, (r - 1) * W + c, low))), Val(W))
    rows = transpose_square(Val(W), cols)
    return a.step == 1 ? rows : reverse(rows)
end
@inline function transposed_row_parts(::Type{Vec{W,F}}, a::TransposedPanel{Complex{F}},
                                      r::Int, p::Int) where {W,F}
    low = a.step == 1 ? p : p + W - 1
    cols = ntuple(@inline(c -> deinterleave(vload(Vec{2W,F},
                                                  Ptr{F}(pointer(a, (r - 1) * W + c,
                                                                 low))))), Val(W))
    rre = transpose_square(Val(W), map(first, cols))
    rim = transpose_square(Val(W), map(last, cols))
    return a.step == 1 ? (rre, rim) : (reverse(rre), reverse(rim))
end

# Step p: the negated column p of the vector operand times each element of
# row p of the broadcast operand, subtracted from the accumulators of its
# column.
@inline function trsm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, ::TileProduct, accs::Tuple,
                                a::TrsmPanel{T}, b, p::Int, rows) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    as = ntuple(@inline(r -> -trsm_column(V, a, (r - 1) * W + 1, p, vector_rows(rows, r, W))),
                Val(R))
    return ntuple(@inline(j -> gemm_tile_column(accs[j], as, V(b[p, j]))), Val(NR))
end
@inline function trsm_tile_step(::Val{W}, ::Val{R}, ::Val{NR}, form::TileProduct,
                                accs::Tuple,
                                a::Union{TrsmPanel{Complex{F}},SplitPanel{F}}, b, p::Int,
                                rows) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    as = ntuple(@inline(r -> map(-, trsm_parts(V, a, (r - 1) * W + 1, p,
                                               vector_rows(rows, r, W)))), Val(R))
    cols = ntuple(@inline(j -> begin
                              u = b[p, j]
                              gemm_tile_column(form, res[j], ims[j], as, V(real(u)),
                                               V(imag(u)))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
end

# Row g: the unknowns of row g in each column, stored, and subtracted with
# column g of the diagonal block from the rows after g in the order of the
# substitution, which a mask selects; the accumulators of row g and of the
# rows before it are not used again.
@inline function trsm_left_lane(::Val{W}, ::Val{R}, ::Val{NR}, g::Int, fwd::Bool,
                                form::TileProduct, unit::Bool, d::TrsmPanel{T},
                                c::ColumnPanel{T}, accs::Tuple, rows::Int) where {W,R,NR,T<:Real}
    V = Vec{W,T}
    r, l = (g - 1) ÷ W + 1, (g - 1) % W + 1
    dg = unit ? zero(T) : d[g, g]
    xs = ntuple(@inline(q -> begin
                            x = trsm_divide(unit, tile_lane(accs[q], r, l), dg)
                            unsafe_store!(pointer(c, g, q), x)
                            V(x)
                        end), Val(NR))
    col = ntuple(@inline(s -> later_lanes(V, d, s, g, fwd, rows)), Val(R))
    return ntuple(@inline(q -> ntuple(@inline(s -> fma(-col[s], xs[q], accs[q][s])), Val(R))),
                  Val(NR))
end
@inline function trsm_left_lane(::Val{W}, ::Val{R}, ::Val{NR}, g::Int, fwd::Bool,
                                form::TileProduct, unit::Bool, d::TrsmPanel{Complex{F}},
                                c::ColumnPanel{Complex{F}}, accs::Tuple,
                                rows::Int) where {W,R,NR,F}
    V = Vec{W,F}
    res, ims = accs
    r, l = (g - 1) ÷ W + 1, (g - 1) % W + 1
    dg = vector_conj(form, complex(parts_or_zero(!unit, pointer(d, g, g))...))
    xs = ntuple(@inline(q -> begin
                            t = complex(tile_lane(res[q], r, l), tile_lane(ims[q], r, l))
                            x = trsm_divide(unit, t, dg)
                            unsafe_store!(pointer(c, g, q), x)
                            (V(real(x)), V(imag(x)))
                        end), Val(NR))
    col = ntuple(@inline(s -> map(-, later_parts(V, d, s, g, fwd, rows))), Val(R))
    cols = ntuple(@inline(q -> begin
                              parts = ntuple(@inline(s -> tile_fma(form, res[q][s], ims[q][s],
                                                                   col[s][1], col[s][2],
                                                                   xs[q][1], xs[q][2])),
                                             Val(R))
                              (map(first, parts), map(last, parts))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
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
    return Vec{W,T}(ntuple(@inline(l -> first <= l <= last ?
                                        unsafe_load(pointer(d, i + l, g)) : zero(T)), Val(W)))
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
    z = ntuple(@inline(l -> parts_or_zero(first <= l <= last, pointer(d, i + l, g))), Val(W))
    return (Vec{W,F}(map(t -> t[1], z)), Vec{W,F}(map(t -> t[2], z)))
end

# The lanes of vector s, from 1 to W, after g in the order of the substitution
# and within the rows that exist; `first > last` for none.
@inline function later_range(::Val{W}, s::Int, g::Int, fwd::Bool, rows::Int) where {W}
    i = (s - 1) * W
    last = min(W, rows - i)
    return fwd ? (max(1, g - i + 1), last) : (1, min(last, g - i - 1))
end

# The conjugate of a diagonal element of the vector operand when the form
# conjugates it, and of the broadcast operand when it conjugates that one.
@inline vector_conj(::TileProduct{CV}, a) where {CV} = CV ? conj(a) : a
@inline broadcast_conj(::TileProduct{CV,CU}, a) where {CV,CU} = CU ? conj(a) : a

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
                                   c::ColumnPanel{T}, accs::Tuple,
                                   rows) where {W,R,NR,q,T<:Real}
    V = Vec{W,T}
    dq = unit ? zero(V) : V(d[q, q])
    xs = ntuple(@inline(r -> unit ? accs[q][r] : accs[q][r] / dq), Val(R))
    ntuple(Val(R)) do r
        @inline
        trsm_store!(V, c, (r - 1) * W + 1, q, xs[r], vector_rows(rows, r, W))
        return nothing
    end
    nx = map(-, xs)
    return ntuple(@inline(j -> j > q ? gemm_tile_column(accs[j], nx, V(d[q, j])) : accs[j]),
                  Val(NR))
end
@inline function trsm_right_column(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{q},
                                   form::TileProduct, unit::Bool,
                                   d::StridedPanel{Complex{F}}, c::ColumnPanel{Complex{F}},
                                   accs::Tuple, rows) where {W,R,NR,q,F}
    V = Vec{W,F}
    res, ims = accs
    xs = unit ? ntuple(@inline(r -> (res[q][r], ims[q][r])), Val(R)) :
         divide_parts(V, res[q], ims[q], broadcast_conj(form, d[q, q]))
    ntuple(Val(R)) do r
        @inline
        trsm_store!(V, c, (r - 1) * W + 1, q, xs[r], vector_rows(rows, r, W))
        return nothing
    end
    nx = map(x -> map(-, x), xs)
    cols = ntuple(@inline(j -> begin
                              j > q || return (res[j], ims[j])
                              u = d[q, j]
                              ur, ui = V(real(u)), V(imag(u))
                              parts = ntuple(@inline(r -> tile_fma(form, res[j][r], ims[j][r],
                                                                   nx[r][1], nx[r][2], ur,
                                                                   ui)), Val(R))
                              (map(first, parts), map(last, parts))
                          end), Val(NR))
    return (map(first, cols), map(last, cols))
end

# The R vectors of parts (tr, ti) divided by the complex `a` as `divide`
# divides each element: the branch of Smith's algorithm and the ratio and
# denominator are those of the scalar `a`, and the rest is done by lanes.
@inline function divide_parts(::Type{V}, trs::Tuple, tis::Tuple, a::Complex) where {V<:Vec}
    ar, ai = reim(a)
    s = abs(ar) >= abs(ai)
    c, d = s ? (ar, ai) : (ai, ar)
    r = d / c
    e = V(fma(d, r, c))
    rv = V(r)
    return map(trs, tis) do tr, ti
        p, q = s ? (tr, ti) : (ti, tr)
        v = fma(-p, rv, q) / e
        return (fma(q, rv, p) / e, s ? v : -v)
    end
end

# Store a vector of the tile, or its first `rows < W` elements by a mask.
@inline function trsm_store!(::Type{Vec{W,T}}, c::ColumnPanel{T}, i::Int, q::Int, x::Vec,
                             rows::Int) where {W,T}
    rows >= W ? vstore(x, pointer(c, i, q)) :
    vstore(x, pointer(c, i, q), lane_mask(Val(W), rows))
    return nothing
end
@inline function trsm_store!(::Type{Vec{W,F}}, c::ColumnPanel{Complex{F}}, i::Int, q::Int,
                             (xr, xi)::Tuple, rows::Int) where {W,F}
    v = interleave(xr, xi)
    p = Ptr{F}(pointer(c, i, q))
    rows >= W ? vstore(v, p) : vstore(v, p, lane_mask(Val(2W), 2rows))
    return nothing
end
