# Rows ps, ..., ps + kb - 1 of the columns jc, ..., jc + nb - 1 of B times
# the diagonal block of op(A) on these rows, by the tiles in the order of the
# terms: on A itself for op(A) = A, and on the copy of the triangle of op(A)
# in `d` otherwise.
function trmm_left_diagonal!(tile::RegisterTile, lower::Bool, fa::OpFlag, unit::Bool,
                             A::AbstractMatrix{T}, B::AbstractMatrix{T}, d::Ptr{T}, ps::Int,
                             kb::Int, jc::Int, nb::Int) where {T}
    b = ColumnAddress{T}(first_address(B) + ((ps - 1) + (jc - 1) * stride(B, 2)) * sizeof(T),
                         1, stride(B, 2))
    fa isa NoTrans || copy_op_triangle!(d, TRMM_DIAGONAL_LD, fa, lower, unit, A, ps, kb)
    trmm_diagonal_groups!(tile, lower, unit, diagonal_address(fa, A, d, ps), b, kb, nb)
    return nothing
end
# The address of the diagonal block of op(A) from row and column ps: in A
# for op(A) = A, and in its copy otherwise.
@inline function diagonal_address(::NoTrans, A::AbstractMatrix{T}, d::Ptr{T},
                                  ps::Int) where {T}
    lda = stride(A, 2)
    return ColumnAddress{T}(first_address(A) + ((ps - 1) + (ps - 1) * lda) * sizeof(T), 1, lda)
end
@inline diagonal_address(::OpFlag, A::AbstractMatrix{T}, d::Ptr{T}, ps::Int) where {T} =
    ColumnAddress{T}(d, 1, TRMM_DIAGONAL_LD)
# The tiles of the diagonal block for the column groups of nb columns.
function trmm_diagonal_groups!(tile::RegisterTile, lower::Bool, unit::Bool,
                               a::TrmmOperand, b::ColumnAddress, kb::Int, nb::Int)
    column_groups(tile, 1, nb) do t, j0
        trmm_diagonal_tiles!(t, lower, unit, a, b, kb, j0)
    end
    return nothing
end

# The triangle of op(A) on rows and columns ps, ..., ps + kb - 1 into the
# columns of `d`, ldd elements apart: the elements on and below the diagonal
# of a lower op(A), and on and above it otherwise, without a unit diagonal,
# which is not read. The other elements of `d` are not written.
function copy_op_triangle!(d::Ptr{T}, ldd::Int, fa::OpFlag, lower::Bool, unit::Bool,
                           A::AbstractMatrix{T}, ps::Int, kb::Int) where {T}
    @inbounds for j in 1:kb
        for i in (lower ? ((j + unit):kb) : (1:(j - unit)))
            unsafe_store!(d, op_getindex(fa, A, ps + i - 1, ps + j - 1), i + (j - 1) * ldd)
        end
    end
    return nothing
end

# The tiles of the rows 1, ..., kb of the columns j0, ... of the tile, in the
# order of the terms: from the first row for an upper and from the last for a
# lower triangle, a partial tile last.
function trmm_diagonal_tiles!(tile::RegisterTile{W,R}, lower::Bool, unit::Bool,
                              a::TrmmOperand, b::ColumnAddress, kb::Int,
                              j0::Int) where {W,R}
    MR = R * W
    if lower
        i1 = kb
        while i1 >= 1
            i0 = max(1, i1 - MR + 1)
            trmm_tile!(tile, true, true, unit, a, b, i0, i1 - i0 + 1, j0, i1, 1)
            i1 = i0 - 1
        end
    else
        i0 = 1
        while i0 <= kb
            rows = min(MR, kb - i0 + 1)
            trmm_tile!(tile, true, false, unit, a, b, i0, rows, j0, i0, kb)
            i0 += MR
        end
    end
    return nothing
end

# The register tile of `trmm!` with `op(A) = A` on the left: rows i0, ...,
# i0 + R W - 1 of the columns j0, ..., j0 + NR - 1 of B, of which the first
# `rows` exist, with the terms of the steps p from `first` to `last` in the
# order of the terms (decreasing for a lower triangle), A loaded by vectors
# of its columns and B broadcast by elements. With `diagonal`, each element
# starts from zero and the first `rows` steps are the triangle of the tile:
# each lane takes the steps from its own row on, its diagonal term first,
# which a mask selects, so that lanes before their row neither read A nor
# change; the elements are then stored over their rows of B, which the later
# steps do not read. Without it, the tile continues the sums that B holds.
# Every element thus receives the terms of the column form in its order.
@noinline function trmm_tile!(::RegisterTile{W,R,NR,KU}, diagonal::Bool, lower::Bool,
                              unit::Bool, a::ColumnAddress{T}, b::ColumnAddress{T}, i0::Int,
                              rows::Int, j0::Int, p0::Int, p1::Int) where {W,R,NR,KU,T}
    if R > 1 && rows <= (R - 1) * W
        trmm_tile!(RegisterTile{W,R - 1,NR,KU}(), diagonal, lower, unit, a, b, i0, rows, j0,
                   p0, p1)
        return nothing
    end
    c = ColumnPanel{T}(pointer(b, i0, j0), b.cs)
    full = rows >= R * W ? nothing : rows
    step = lower ? -1 : 1
    if diagonal
        accs = trmm_triangle(Val(W), Val(R), Val(NR), lower, unit, a, b, i0, rows, j0, p0)
        p = p0 + rows * step
    else
        accs = trsm_tile_start(Val(W), Val(R), Val(NR), tile_scalar(T, one(real(T))), c,
                               full)
        p = p0
    end
    while lower ? p >= p1 : p <= p1
        accs = trmm_tile_step(Val(W), Val(R), Val(NR), accs, a, b, i0, j0, p, full)
        p += step
    end
    trsm_tile_store!(Val(W), Val(R), Val(NR), c, accs, rows)
    return nothing
end

# The steps of the triangle of a tile from zero, `rows` steps from `p0` in
# the order of the terms.
@inline function trmm_triangle(::Val{W}, ::Val{R}, ::Val{NR}, lower::Bool, unit::Bool,
                               a::TrmmOperand{T}, b::ColumnAddress{T}, i0::Int, rows::Int,
                               j0::Int, p0::Int) where {W,R,NR,T}
    accs = trmm_tile_zero(Val(W), Val(R), Val(NR), T)
    step = lower ? -1 : 1
    for t in 0:(rows - 1)
        accs = trmm_triangle_step(Val(W), Val(R), Val(NR), accs, lower, unit, a, b, i0,
                                  i0 + rows - 1, j0, p0 + t * step)
    end
    return accs
end
# With op(A) = A, by the vectors of the tile: the steps on
# the rows of vector `Q` change the lanes of that vector from the row of the
# step on (lower) or up to it (upper), all lanes of the vectors after it
# (lower) or before it (upper) that exist, and no lane of the others, which
# these steps skip. Each lane thus takes the steps of `trmm_triangle_step`
# that change it, in the same order.
@inline function trmm_triangle(::Val{W}, ::Val{R}, ::Val{NR}, lower::Bool, unit::Bool,
                               a::ColumnAddress{T}, b::ColumnAddress{T}, i0::Int, rows::Int,
                               j0::Int, p0::Int) where {W,R,NR,T}
    accs = trmm_tile_zero(Val(W), Val(R), Val(NR), T)
    i1 = i0 + rows - 1
    if lower
        rows == R * W && return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(true),
                                                     Val(true), accs, unit, a, b, i0, i1, j0)
        return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(true), Val(false), accs,
                                    unit, a, b, i0, i1, j0)
    end
    return trmm_triangle_phases(Val(W), Val(R), Val(NR), Val(false), Val(true), accs, unit,
                                a, b, i0, i1, j0)
end
