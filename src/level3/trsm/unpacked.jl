# The unpacked driver of `trsm!` (implementation plan, section 3.12): the
# register tiles of `trsm_tile_left!` and `trsm_tile_right!` applied to the
# operands in the order of the substitution, without copying them.
#
# Evaluation: each tile subtracts all the terms of its elements, from the
# unknowns solved by earlier tiles and then from its own, in the order of the
# substitution, so every element receives the operations of the reference
# kernel and the results are its bits for every tile.
#
# Side 'L': groups of `NR` columns of `B`, then one group of the columns left
# (`column_groups`); in each, the blocks of `R W` rows in the order of the
# substitution, the last one with fewer rows by masks. A tile reads the
# columns of `op(A)` of the solved rows as vectors from the columns of `A` for
# `op(A) = A`, and one element at a time from its rows otherwise, as
# `transpose(A)*B` in the unpacked `gemm!`, except that one-column tiles over
# whole row blocks transpose `W × W` blocks in registers.
# Side 'R': blocks of `R W` rows of `B`; in each, groups of `NR` columns in
# the order of the substitution, then an exact-width remainder group for
# selected tiles. Float32 three-column and wider complex tiles retain
# single-column tails because grouping has inconsistent measured gains. A
# backward substitution reads its panels from the last
# row or column, with negative strides. Other layouts run the loops of the
# reference kernel, with the same bits.
#
# One right-hand side: a `B` of one column on the left, and a `B` of one row
# with unit-stride elements on the right, is the vector of `trsv!`, whose
# elements receive the operations of `trsm!` for one column:
# `x^T op(A) = α b^T` is `op(A)^T x = α b` with the terms of each element in
# the same order. The vector is scaled by `α` (`scale`, the start of every
# element) unless `α == 1`, and solved by the vectorized kernel of `trsv!`
# with its default, which gives the same bits. On a Xeon W-2145 the tiles
# took about twice as long as `trsv!` for one column or row of 64 to 256
# elements, since a tile of `NR` columns solves its columns together. A real
# product is the same in either order of its factors, and a real row is
# solved by `trsv!` itself. The product of each term of a complex row has the
# unknown as its first factor, the other order from `trsv!`, which changes the
# order of the two products of its imaginary part; a complex row is solved by
# the kernels of `trsv!` with the swapped form of the products (`TileProduct`),
# conjugated for `op(A) = Aᴴ`, whose `op(A)^T` is `conj(A)`. With one row of
# `B` the tiles used one row of each vector, and took 3 to 8 times as long on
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
        GC.@preserve A B begin
            pa, lda = first_address(A), stride(A, 2)
            pb, ldb = first_address(B), stride(B, 2)
            if is_left(flags)
                trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                           tile_product(T, fa, NoTrans(), Val(false)), flags.unit, fa,
                           tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            else
                trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                            tile_product(T, NoTrans(), fa, Val(false)), flags.unit, fa,
                            tile_scalar(T, α), pa, lda, pb, ldb, m, n)
            end
        end
    else
        trsm_kernel!(Reference(), lay, flags, fa, α, A, B, m, n)
    end
    return nothing
end

# The solve of one right-hand side by the kernel of `trsv!`; returns whether
# `B` is one.
@inline function trsm_vector!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{T},
                              B::AbstractMatrix, m::Int, n::Int) where {T}
    if is_left(flags)
        n == 1 || return false
        trsm_vector_solve!(TrsmFlags(Val(true), flags.forward, flags.unit), fa, α, A,
                           view(B, :, 1), m)
    else
        (m == 1 && stride(B, 2) == 1) || return false
        # op(A)^T is lower triangular, a forward substitution, when op(A) is
        # upper triangular, as on the right side.
        trsm_vector_solve!(TrsmFlags(Val(true), flags.forward, flags.unit),
                           fa isa NoTrans ? Trans() : NoTrans(), α, A, view(B, 1, :), n,
                           Val(fa isa ConjTrans))
    end
    return true
end
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector,
                                      k::Int) where {T}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), UnitStride(), α, x, k)
    trsv_kernel!(default_triangular(T), UnitStride(), flags, fa, A, x, k)
    return nothing
end
# A row on the right: `op(A)^T y = x` with `fa` the flag of `op(A)^T`, which
# conjugates `A` with `Val(true)`, for `fa = NoTrans` only.
@inline trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix{<:Real},
                           x::AbstractVector, k::Int, ::Val) =
    trsm_vector_solve!(flags, fa, α, A, x, k)
@noinline function trsm_vector_solve!(flags::TrsmFlags, fa::OpFlag, α::Number,
                                      A::AbstractMatrix{T}, x::AbstractVector, k::Int,
                                      ::Val{C}) where {T<:Complex,C}
    exact_one(α) || scal_kernel!(default_algorithm(scal!, x), UnitStride(), α, x, k)
    trsm_row_solve!(default_triangular(T), flags, fa, TileProduct{C,false,true}(), A, x, k)
    return nothing
end
@inline function trsm_row_solve!(::Vectorized{W,U}, flags::TrsmFlags, fa::OpFlag,
                                 form::TileProduct, A::AbstractMatrix{T}, x::AbstractVector,
                                 k::Int) where {W,U,T}
    GC.@preserve A x begin
        if fa isa NoTrans
            trsv_columns!(Val(W), Val(U), T, flags.forward, flags.unit, ColumnAddress(A),
                          Contiguous(x), k, T, form)
        else
            # Blocks of one vector, as `trsv!` with op(A) transposed.
            trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1), flags.forward,
                       form, flags.unit, fa,
                       tile_scalar(T, one(real(T))), first_address(A), stride(A, 2),
                       first_address(x), k, k, 1)
        end
    end
    return nothing
end

# `S` is the storage type to which a widened solve rounds its unknowns, or
# `Nothing` (`solve_panel`). `A` may have a narrower element type than `B`
# only with `op(A)` transposed, whose panels the tiles read converted to the
# element type of `B` (`read_as`), as the widened `trsv!` reads it.
function trsm_left!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                    unit::Bool, fa::OpFlag, α, pa::Ptr, lda::Int, pb::Ptr{T}, ldb::Int,
                    m::Int, n::Int, ::Type{S}=Nothing) where {W,R,NR,KU,T,S}
    column_groups(RegisterTile{W,R,NR,KU}(), 1, n) do tile, j
        trsm_left_columns!(tile, fwd, form, unit, fa, α, pa, lda, pb, ldb, m, j, S)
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
                                    j0::Int, ::Type{S}=Nothing) where {W,R,T,S}
    RW = R * W
    blocks = cld(m, RW)
    for t in 1:blocks
        i0 = ((fwd ? t : blocks - t + 1) - 1) * RW + 1
        i1 = min(i0 + RW - 1, m)
        k = fwd ? i0 - 1 : m - i1
        first, step = fwd ? (1, 1) : (m, -1)
        a = read_as(T, op_vector_panel(fa, pa, lda, i0, first, step))
        b = StridedPanel{T}(pb + ((first - 1) + (j0 - 1) * ldb) * sizeof(T), step, ldb)
        d = read_as(T, op_vector_panel(fa, pa, lda, i0, i0, 1))
        c = solve_panel(S, pb + ((i0 - 1) + (j0 - 1) * ldb) * sizeof(T), ldb)
        trsm_tile_left!(tile, form, fwd, unit, k, α, a, b, d, c, i1 - i0 + 1)
    end
    return nothing
end

function trsm_right!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, fwd::Bool, form::TileProduct,
                     unit::Bool, fa::OpFlag, α, pa::Ptr{T}, lda::Int, pb::Ptr{T}, ldb::Int,
                     m::Int, n::Int, ::Type{S}=Nothing) where {W,R,NR,KU,T,S}
    RW = R * W
    for i0 in 1:RW:m
        rows = min(RW, m - i0 + 1)
        if (T === Float32 && NR == 3) || (T <: Complex && NR > 3)
            s0 = 1
            while s0 + NR - 1 <= n
                trsm_right_tile!(RegisterTile{W,R,NR,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S)
                s0 += NR
            end
            while s0 <= n
                trsm_right_tile!(RegisterTile{W,R,1,KU}(), fwd, form, unit, fa, α,
                                 pa, lda, pb, ldb, n, i0, s0, rows, S)
                s0 += 1
            end
        else
            column_groups(RegisterTile{W,R,NR,KU}(), 1, n) do tile, j
                trsm_right_tile!(tile, fwd, form, unit, fa, α, pa, lda, pb,
                                 ldb, n, i0, j, rows, S)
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
                                  rows::Int, ::Type{S}=Nothing) where {T,S}
    step = fwd ? 1 : -1
    first = fwd ? 1 : n
    j0 = fwd ? s0 : n - s0 + 1
    a = ColumnPanel{T}(pb + ((i0 - 1) + (first - 1) * ldb) * sizeof(T), step * ldb)
    b = op_panel(fa, pa, lda, first, j0, step, step)
    d = op_panel(fa, pa, lda, j0, j0, step, step)
    c = solve_panel(S, pb + ((i0 - 1) + (j0 - 1) * ldb) * sizeof(T), step * ldb)
    trsm_tile_right!(tile, form, unit, s0 - 1, α, a, b, d, c, rows)
    return nothing
end

# The panel whose element (i, j) is op(A)[u0 + si (i - 1), v0 + sj (j - 1)],
# for A at `pa` with columns lda elements apart.
@inline function op_panel(::NoTrans, pa::Ptr{T}, lda::Int, u0::Int, v0::Int, si::Int,
                          sj::Int) where {T}
    return StridedPanel{T}(pa + ((u0 - 1) + (v0 - 1) * lda) * sizeof(T), si, sj * lda)
end
@inline function op_panel(::Union{Trans,ConjTrans}, pa::Ptr{T}, lda::Int, u0::Int, v0::Int,
                          si::Int, sj::Int) where {T}
    return StridedPanel{T}(pa + ((v0 - 1) + (u0 - 1) * lda) * sizeof(T), si * lda, sj)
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
