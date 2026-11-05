# The unpacked driver of `trsm!` (doc/design.md, section 12): the
# register tiles of `trsm_tile_left!` and `trsm_tile_right!` applied to the
# operands in the order of the substitution, without copying them.
#
# Evaluation: each tile subtracts all the terms of its elements, from the
# unknowns solved by earlier tiles and then from its own, in the order of the
# substitution, so every element receives the operations of the reference
# kernel and the results are its bits for every tile.
#
# Side 'L': groups of `NR` columns of `B`, then one group of the columns left
# (`column_groups`), or the column form for them (`remainder_columns`); in
# each, the blocks of `R W` rows in the order of the
# substitution, the last one with fewer rows by masks. A tile reads the
# columns of `op(A)` of the solved rows as vectors from the columns of `A` for
# `op(A) = A`, and one element at a time from its rows otherwise, as
# `transpose(A)*B` in the unpacked `gemm!`, except that tiles of every width
# over whole row blocks transpose `W × W` blocks in registers. Two or more columns
# with `op(A) = A` from the orders of `TRSM_COLUMN_ORDERS` take the column
# form of `trsv!` on groups of up to four of them instead.
# Side 'R': blocks of `R W` rows of `B`; in each, groups of `NR` columns in
# the order of the substitution, then an exact-width remainder group for
# selected tiles. Float32 three-column and wider complex tiles retain
# single-column tails because grouping has inconsistent measured gains. A
# backward substitution reads its panels from the last
# row or column, with negative strides. Other layouts run the loops of the
# reference kernel, with the same bits.
#
# One right-hand side: a `B` of one column on the left, and a `B` of one row
# on the right, with its elements `ldb` apart, is the vector of `trsv!`, whose
# elements receive the operations of `trsm!` for one column:
# `x^T op(A) = α b^T` is `op(A)^T x = α b` with the terms of each element in
# the same order. The vector is scaled by `α` (`scale`, the start of every
# element) unless `α == 1`, and solved by the vectorized kernel of `trsv!`
# with its default, which gives the same bits. On a Xeon W-2145 the tiles
# take about twice as long as `trsv!` for one column or row of 64 to 256
# elements, since a tile of `NR` columns solves its columns together. A real
# product is the same in either order of its factors, and a real row is
# solved by `trsv!` itself. The product of each term of a complex row has the
# unknown as its first factor, the other order from `trsv!`, which changes the
# order of the two products of its imaginary part; a complex row is solved by
# the kernels of `trsv!` with the swapped form of the products (`TileProduct`),
# conjugated for `op(A) = Aᴴ`, whose `op(A)^T` is `conj(A)`. For one row of
# `B` a tile fills one row of each vector, and takes 3 to 8 times as long on
# the Xeon at orders 64 to 1024.

@inline function trsm_kernel!(::Unpacked{W,R,NR,KU}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix{T},
                                B::AbstractMatrix, m::Int, n::Int,
                                ws=nothing) where {W,R,NR,KU,T}
    return trsm_unpacked!(RegisterTile{W,R,NR,KU}(), lay, flags, fa, α, A, B, m, n)
end

# TRSM does not use row-load blocks. Omit KB from the shared driver so that
# algorithms differing only in that GEMM parameter reuse its specialization.
@noinline function trsm_unpacked!(::RegisterTile{W,R,NR,KU}, lay::Layout,
                                  flags::TrsmFlags, fa::OpFlag, α::Number,
                                  A::AbstractMatrix{T}, B::AbstractMatrix,
                                  m::Int, n::Int) where {W,R,NR,KU,T}
    check_vectorized(:trsm!, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    if T <: BlasFloat && lay isa UnitStride
        trsm_vector!(flags, fa, α, A, B, m, n) && return nothing
        trsm_column_form!(Val(W), flags, fa, α, A, B, m, n) && return nothing
        w = remainder_columns(Val(W), Val(NR), flags, fa, T, m, n)
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, ldb = first_address(B), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, ldb, m, n - w)
            elseif wide_right(Val(W), Val(R), Val(NR), T, flags.unit, n)
                trsm_right!(Val(2W), Val(1), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            else
                trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            end
        end
        w > 0 && trsm_columns_solve!(default_triangular(T), flags, α, A, B, m, n, n - w + 1)
    elseif T <: BlasFloat && strided_rows(A, B)
        trsm_vector!(flags, fa, α, A, B, m, n, NonUnitStride()) && return nothing
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, rs, cs = first_address(B), stride(B, 1), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, cs, m, n, Nothing, rs)
            else
                # `X op(A) = α B` is `op(A)^T X^T = α B^T`, whose products
                # have the unknown as their first factor (`trsm_vector!`).
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa isa ConjTrans ? fa : NoTrans(), NoTrans(),
                                        Val(true)),
                           flags.unit, fa isa NoTrans ? Trans() : NoTrans(),
                           tile_scalar(T, α), pa, lda, pb, rs, n, m, Nothing, cs)
            end
        end
    elseif T <: BlasFloat && strided_right(flags, A, B)
        GC.@preserve A B trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                                     tile_product(T, NoTrans(), fa, Val(false)), flags.unit,
                                     fa, tile_scalar(T, α), first_address(A), stride(A, 2),
                                     first_address(B), stride(B, 2), m, n, Nothing,
                                     stride(A, 1))
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

"""
    TRSM_RIGHT_WIDE_ORDER = 48

The order of `A` from which the unpacked `trsm!` on the right solves the
rows of a complex tile of two vectors of 32 bytes, at most 3 columns and
unit-stride arrays, the default right tile of the complex types, as one
vector of 64 bytes, with the same rows and columns: each column then divides
by one vector of twice the width. A unit diagonal, without divisions, takes
the wide vector at every order. Every element receives the same operations,
so the order changes the speed only. On a Xeon W-2145 with AVX-512 code the
wide vector took 0.46 to 0.81 times the time of the two vectors with a unit
diagonal at orders 16 to 128, and otherwise from order 48 0.61 to 1.01
times; below order 48 it took up to 1.28 times as long.
"""
const TRSM_RIGHT_WIDE_ORDER = 48
@inline wide_right(::Val{W}, ::Val{R}, ::Val{NR}, ::Type{T}, unit::Bool,
                   n::Int) where {W,R,NR,T} =
    T <: Complex && W * sizeof(real(T)) == 32 && R == 2 && NR <= 3 &&
    (unit || n >= TRSM_RIGHT_WIDE_ORDER)

# The solve of one right-hand side by the kernel of `trsv!`; returns whether
# `B` is one.
# `lay` is the layout of the columns of `B`.
@inline function trsm_vector!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{T},
                              B::AbstractMatrix, m::Int, n::Int,
                              lay::Layout=UnitStride()) where {T}
    if is_left(flags)
        n == 1 || return false
        trsm_vector_solve!(TrsmFlags(Val(true), flags.forward, flags.unit), fa, α, A,
                           view(B, :, 1), m, lay)
    else
        m == 1 || return false
        # op(A)^T is lower triangular, a forward substitution, when op(A) is
        # upper triangular, as on the right side.
        f = TrsmFlags(Val(true), flags.forward, flags.unit)
        ft = fa isa NoTrans ? Trans() : NoTrans()
        x = view(B, 1, :)
        if stride(B, 2) == 1
            trsm_vector_solve!(f, ft, α, A, x, n, UnitStride(), Val(fa isa ConjTrans))
        else
            trsm_vector_solve!(f, ft, α, A, x, n, NonUnitStride(), Val(fa isa ConjTrans))
        end
    end
    return true
end
# `lay` is the layout of `x`; `A` has unit stride.
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector, k::Int,
                                      lay::Layout) where {T}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), lay, α, x, k)
    trsv_kernel!(default_triangular(T), lay, flags, fa, A, x, k)
    return nothing
end
# A row on the right: `op(A)^T y = x` with `fa` the flag of `op(A)^T`, which
# conjugates `A` with `Val(true)`, for `fa = NoTrans` only.
@inline trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{<:Real},
                           x::AbstractVector, k::Int, lay::Layout, ::Val) =
    trsm_vector_solve!(flags, fa, α, A, x, k, lay)
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector, k::Int,
                                      lay::Layout, ::Val{C}) where {T<:Complex,C}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), lay, α, x, k)
    trsm_row_solve!(default_triangular(T), lay, flags, fa, TileProduct{C,false,true}(), A, x,
                    k)
    return nothing
end
@inline function trsm_row_solve!(::Vectorized{W,U}, lay::Layout, flags::TrsmFlags,
                                 fa::OpFlag, form::TileProduct, A::AbstractMatrix{T},
                                 x::AbstractVector, k::Int) where {W,U,T}
    GC.@preserve A x begin
        if fa isa NoTrans
            trsv_columns!(Val(W), Val(U), T, flags.forward, flags.unit, ColumnAddress(A),
                          vector_address(lay, x), k, T, form)
        else
            # Blocks of one vector, as `trsv!` with op(A) transposed.
            trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1), flags.forward,
                       form, flags.unit, fa,
                       tile_scalar(T, one(real(T))), first_address(A), stride(A, 2),
                       first_address(x), k, k, 1, Nothing, row_stride(lay, x))
        end
    end
    return nothing
end

"""
    TRSM_COLUMN_ORDERS

The orders of `A` from which the unpacked `trsm!` solves a `B` of two or
more columns of unit stride on the left with `op(A) = A` by the column form
of `trsv!`, for each BLAS type as `(two, three, four, more)`: two to four
columns at once, and five or more in groups of four, the last group of the
columns left, one column by `trsv!` itself. A smaller order, and every other
`B`, takes the tiles. The column form loads each vector of a column of `A`
once for all the columns of a group and reads `A` as streams, where a tile
reads 64 bytes of each earlier column per block of rows and solves its
columns together; every element receives the operations of `trsv!` on its
column, the operations of `trsm!`, so the orders change the speed only. On a
Xeon W-2145, from the orders of the table the column form takes at most
about 95 percent of the time of the tiles in both triangles, and one third
to one half of it for a complex type at orders 1024 to 2048; at smaller
orders it takes up to 1.9 times as long, most for four columns and for
ComplexF32. Five or more Float32 columns take the tiles at every order: the
column form gains at most a quarter from order 2048 and loses as much with
five or six columns.

The entries of `wide` replace those of a complex type for a tile of 64-byte
vectors, the tiles of the `:avx512` profile ([`TRSM_LEFT_TILES`](@ref)),
whose blocks of rows are twice as long: with AVX-512 code on the Xeon, below
these orders the column form took up to 2.9 times as long as these tiles,
and from them at most 1.05 times as long. Real tiles of every width take the
entries of their type: the tiles of 16 columns of the `:avx512` profile gave
orders within the measurement noise of those of the default tiles.
"""
const TRSM_COLUMN_ORDERS = (Float32=(1024, 2048, 2048, typemax(Int)),
                            Float64=(1, 320, 448, 2048), ComplexF32=(256, 128, 384, 512),
                            ComplexF64=(1, 1, 96, 256),
                            wide=(ComplexF32=(1536, 512, 768, 1536),
                                  ComplexF64=(1024, 256, 384, 1024)))

# The orders of `TRSM_COLUMN_ORDERS` for a tile of vectors of W elements of
# real(T).
@inline column_orders(::Type{T}, ::Val{W}) where {T,W} =
    T <: Complex && W * sizeof(real(T)) >= 64 ? type_entry(TRSM_COLUMN_ORDERS.wide, T) :
    type_entry(TRSM_COLUMN_ORDERS, T)

# Whether the unpacked driver with a tile of vectors of W elements of real(T)
# solves B of m × n elements of T on the left with op(A) of the flag `fa` by
# the column form (`TRSM_COLUMN_ORDERS`).
@inline column_form_applies(::Val{W}, fa::OpFlag, ::Type{T}, m::Integer,
                            n::Integer) where {W,T} =
    fa isa NoTrans && n >= 2 && m >= column_orders(T, Val(W))[min(n, 5) - 1]

# The solve by the column form; returns whether `B` is one.
@inline function trsm_column_form!(::Val{W}, flags::TrsmFlags, fa::OpFlag, α::Number,
                                   A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                   n::Int) where {W,T}
    (is_left(flags) && column_form_applies(Val(W), fa, T, m, n)) || return false
    trsm_columns_solve!(default_triangular(T), flags, α, A, B, m, n, 1)
    return true
end

# The columns of the last group of the left tiles, `n mod NR`, that the
# column form of `trsv!` solves instead with `op(A) = A` and more than `NR`
# columns: one column, or the columns from the orders of
# `TRSM_COLUMN_ORDERS` for a `B` of that many columns. The tile of a few
# columns has as few arithmetic chains: on a Xeon W-2145 one column took
# 0.7 times the time of a group of six. There the column form took 0.79 to
# 0.96 times the time of the whole solve for Float64 and Float32 with one
# column left and orders 64 to 512, and 0.86 to 0.95 for ComplexF64 at
# orders 32 to 128; with `op(A)` transposed it gained nothing. Below order
# `TRSM_REMAINDER_ORDER` the tile was faster for more than one column of a
# real type or of a unit diagonal, by up to a fifth for two Float64 columns
# and an eighth for two ComplexF64 columns with a unit diagonal at orders 4
# to 32, and for one column of a real type with a unit diagonal, by up to a
# tenth at orders 8 to 48; from order 64 the column form took 0.88 to 1.02
# times the time of the tiles in these cases.
const TRSM_REMAINDER_ORDER = 64
@inline function remainder_columns(::Val{W}, ::Val{NR}, flags::TrsmFlags, fa::OpFlag,
                                   ::Type{T}, m::Int, n::Int) where {W,NR,T}
    w = n % NR
    (is_left(flags) && fa isa NoTrans && n > NR && w > 0) || return 0
    m >= TRSM_REMAINDER_ORDER ||
        (T <: Complex ? (w == 1 || !flags.unit) : (w == 1 && !flags.unit)) || return 0
    return w == 1 || column_form_applies(Val(W), fa, T, m, w) ? w : 0
end

# The columns j0, ..., n of B by the column form.
@noinline function trsm_columns_solve!(::Vectorized{W,U}, flags::TrsmFlags, α::Number,
                                       A::AbstractMatrix{T}, B::AbstractMatrix, m::Int,
                                       n::Int, j0::Int) where {W,U,T}
    if !exact_one(α)
        for j in j0:n
            x = view(B, :, j)
            scal_kernel!(default_algorithm(scal!, x), UnitStride(), α, x, m)
        end
    end
    GC.@preserve A B begin
        a = ColumnAddress(A)
        j = j0
        while j <= n
            c = min(4, n - j + 1)
            if c == 4
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(4), B, j), m)
            elseif c == 3
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(3), B, j), m)
            elseif c == 2
                trsm_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              column_addresses(Val(2), B, j), m)
            else
                trsv_columns!(Val(W), Val(U), T, flags.forward, flags.unit, a,
                              Contiguous(view(B, :, j)), m, T)
            end
            j += c
        end
    end
    return nothing
end

# The column form of trsv! for op(A) = A on the columns `xs` of B at once:
# groups of C columns of A in the order of the substitution, then single
# columns, as `trsv_columns!`.
@inline function trsm_columns!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool, unit::Bool,
                               a::ColumnAddress, xs::Tuple, n::Int) where {W,C,S}
    s = 1
    while s + C - 1 <= n
        trsm_columns_group!(Val(W), Val(C), S, forward, unit, a, xs, n, s)
        s += C
    end
    while s <= n
        trsm_columns_group!(Val(W), Val(1), S, forward, unit, a, xs, n, s)
        s += 1
    end
    return nothing
end

# The group at positions s, ..., s + C - 1 for each column of `xs`, with the
# operations of `trsv_columns_group!` on it; each vector of A loads once for
# all the columns in the update of the later elements.
@inline function trsm_columns_group!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool,
                                     unit::Bool, a::ColumnAddress, xs::NTuple{NR,Any},
                                     n::Int, s::Int) where {W,C,S,NR}
    F = real(S)
    cols = ntuple(@inline(q -> forward ? s + q - 1 : n - s - q + 2), Val(C))
    solved = ntuple(@inline(r -> trsm_columns_solved(Val(C), F, unit, a, xs[r], cols)),
                    Val(NR))
    first, last = forward ? (cols[C] + 1, n) : (1, cols[C] - 1)
    columns_update!(Val(W), a, solved, cols, xs, first, last)
    return nothing
end
# The unknowns of the group in the column x, solved and stored one after the
# other; returns them negated, the broadcasts of the update.
@inline function trsm_columns_solved(::Val{C}, ::Type{F}, unit::Bool, a::ColumnAddress, x,
                                     cols::NTuple{C,Int}) where {C,F}
    return ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = widen_to(F, @inbounds x[c])
        for r in 1:(q - 1)
            t = fma_dot(t, -widen_to(F, a[c, cols[r]]), @inbounds(x[cols[r]]))
        end
        v = unit ? t : divide(t, widen_to(F, a[c, c]))
        @inbounds x[c] = v
        return -v
    end
end

# `S` is the storage type to which a widened solve rounds its unknowns, or
# `Nothing` (`solve_panel`). `A` may have a narrower element type than `B`
# only with `op(A)` transposed, whose panels the tiles read converted to the
# element type of `B` (`read_as`), as the widened `trsv!` reads it. `rs` is
# the row stride of `B`, `nothing` for unit stride; the tiles solve a `B` of
# other strides by lanes (`lane_solve_panel`), for `S = Nothing`.
function trsm_left!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                    unit::Bool, fa::OpFlag, α, pa::Ptr, lda::Int, pb::Ptr{T}, ldb::Int,
                    m::Int, n::Int, ::Type{S}=Nothing,
                    rs::Union{Nothing,Int}=nothing) where {W,R,NR,KU,T,S}
    column_groups(RegisterTile{W,R,NR,KU}(), 1, n) do tile, j
        trsm_left_columns!(tile, fwd, form, unit, fa, α, pa, lda, pb, ldb, m, j, S, rs)
    end
    return nothing
end

# Handle the remaining columns as one tile of their width. Independent columns
# provide arithmetic chains for the left solve; one-column passes would repeat
# panel reads and serialize the divisions.
@inline function column_groups(f::F, tile::RegisterTile{W,R,NR,KU}, j0::Int,
                               n::Int) where {F,W,R,NR,KU}
    j = j0
    while j + NR - 1 <= n
        f(tile, j)
        j += NR
    end
    NR > 1 && j <= n && last_group(f, RegisterTile{W,R,NR - 1,KU}(), j, n)
    return nothing
end
# The group of the columns j, ..., n, fewer than w + 1, by the tile of their
# width.
@inline function last_group(f::F, tile::RegisterTile{W,R,w,KU}, j::Int,
                            n::Int) where {F,W,R,w,KU}
    if n - j + 1 == w
        f(tile, j)
    else
        last_group(f, RegisterTile{W,R,w - 1,KU}(), j, n)
    end
    return nothing
end
@inline last_group(f::F, tile::RegisterTile{W,R,1,KU}, j::Int, n::Int) where {F,W,R,KU} =
    f(tile, j)

# The blocks of rows of the columns j0, ... of the tile, in the order of the
# substitution: block i0, ..., i1 subtracts the k rows solved before it, the
# rows above it (forward) or below it (backward), read from the nearest.
@inline function trsm_left_columns!(tile::RegisterTile{W,R}, fwd::Bool,
                                    form::TileProduct, unit::Bool, fa::OpFlag, α,
                                    pa::Ptr, lda::Int, pb::Ptr{T}, ldb::Int, m::Int,
                                    j0::Int, ::Type{S}=Nothing,
                                    rs::Union{Nothing,Int}=nothing) where {W,R,T,S}
    RW = R * W
    blocks = cld(m, RW)
    u = something(rs, 1)
    for t in 1:blocks
        i0 = ((fwd ? t : blocks - t + 1) - 1) * RW + 1
        i1 = min(i0 + RW - 1, m)
        k = fwd ? i0 - 1 : m - i1
        first, step = fwd ? (1, 1) : (m, -1)
        a = read_as(T, op_vector_panel(fa, pa, lda, i0, first, step))
        b = StridedPanel{T}(pb + ((first - 1) * u + (j0 - 1) * ldb) * sizeof(T), step * u,
                            ldb)
        d = read_as(T, op_vector_panel(fa, pa, lda, i0, i0, 1))
        c = lane_solve_panel(S, pb + ((i0 - 1) * u + (j0 - 1) * ldb) * sizeof(T), rs, ldb)
        trsm_tile_left!(tile, form, fwd, unit, k, α, a, b, d, c, i1 - i0 + 1)
    end
    return nothing
end

# `ra` is the row stride of `A`, whose elements the tiles of side 'R' read one
# at a time (`op_panel`).
function trsm_right!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                     unit::Bool, fa::OpFlag, α, pa::Ptr{T}, lda::Int, pb::Ptr{T}, ldb::Int,
                     m::Int, n::Int, ::Type{S}=Nothing, ra::Int=1) where {W,R,NR,KU,T,S}
    RW = R * W
    for i0 in 1:RW:m
        rows = min(RW, m - i0 + 1)
        if (T === Float32 && NR == 3) || (T <: Complex && NR > 3)
            s0 = 1
            while s0 + NR - 1 <= n
                trsm_right_tile!(RegisterTile{W,R,NR,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S, ra)
                s0 += NR
            end
            while s0 <= n
                trsm_right_tile!(RegisterTile{W,R,1,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S, ra)
                s0 += 1
            end
        else
            column_groups(RegisterTile{W,R,NR,KU}(), 1, n) do tile, j
                trsm_right_tile!(tile, fwd, form, unit, fa, α, pa, lda, pb,
                                 ldb, n, i0, j, rows, S, ra)
            end
        end
    end
    return nothing
end

# The tile of rows i0, ... and of the columns s0, ... in the order of the
# substitution, which are the columns s0, ... forward and n - s0 + 1, ...
# backward; it subtracts the k = s0 - 1 columns solved before them.
@inline function trsm_right_tile!(tile::RegisterTile, fwd::Bool, form::TileProduct,
                                  unit::Bool, fa::OpFlag, α, pa::Ptr{T}, lda::Int,
                                  pb::Ptr{T}, ldb::Int, n::Int, i0::Int, s0::Int,
                                  rows::Int, ::Type{S}=Nothing, ra::Int=1) where {T,S}
    step = fwd ? 1 : -1
    first = fwd ? 1 : n
    j0 = fwd ? s0 : n - s0 + 1
    a = ColumnPanel{T}(pb + ((i0 - 1) + (first - 1) * ldb) * sizeof(T), step * ldb)
    b = op_panel(fa, pa, lda, first, j0, step, step, ra)
    d = op_panel(fa, pa, lda, j0, j0, step, step, ra)
    c = solve_panel(S, pb + ((i0 - 1) + (j0 - 1) * ldb) * sizeof(T), step * ldb)
    trsm_tile_right!(tile, form, unit, s0 - 1, α, a, b, d, c, rows)
    return nothing
end

# The panel whose element (i, j) is op(A)[u0 + si (i - 1), v0 + sj (j - 1)],
# for A at `pa` with rows ra and columns lda elements apart.
@inline function op_panel(::NoTrans, pa::Ptr{T}, lda::Int, u0::Int, v0::Int, si::Int,
                          sj::Int, ra::Int=1) where {T}
    return StridedPanel{T}(pa + ((u0 - 1) * ra + (v0 - 1) * lda) * sizeof(T), si * ra,
                           sj * lda)
end
@inline function op_panel(::Union{Trans,ConjTrans}, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                          si::Int, sj::Int, ra::Int=1) where {T}
    return StridedPanel{T}(pa + ((v0 - 1) * ra + (u0 - 1) * lda) * sizeof(T), si * lda,
                           sj * ra)
end

# The panel whose element (i, p) is op(A)[u0 + i - 1, v0 + sv (p - 1)], read
# by vectors from the columns of A for op(A) = A.
@inline op_vector_panel(::NoTrans, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                        sv::Int) where {T} =
    ColumnPanel{T}(pa + ((u0 - 1) + (v0 - 1) * lda) * sizeof(T), sv * lda)
@inline op_vector_panel(::Union{Trans,ConjTrans}, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                        sv::Int) where {T} =
    TransposedPanel{T}(pa + ((v0 - 1) + (u0 - 1) * lda) * sizeof(T), lda, sv)
# A panel read in the compute type `T`: itself, or a transposed panel of
# another element type converted.
@inline read_as(::Type{T}, a::ColumnPanel{T}) where {T} = a
@inline read_as(::Type{T}, a::TransposedPanel{E}) where {T,E} =
    E === T ? a : ConvertedPanel{T}(a)

default_algorithm(::typeof(trsm!), A::AbstractMatrix{T},
                  B::AbstractMatrix{T}) where {T<:BlasFloat} = default_trsm(T)

rounding_depth(f::typeof(trsm!), ::Union{Unpacked,Packed,BySize,Sided}, ::Type{T},
               k::Integer) where {T<:Number} = rounding_depth(f, Reference(), T, k)
underflow_weight(f::typeof(trsm!), ::Union{Unpacked,Packed,BySize,Sided}, ::Type{T},
                 α::Number, k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, k)
