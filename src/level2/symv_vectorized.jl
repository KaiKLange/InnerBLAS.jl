# The Vectorized kernel of `symv!` and `hemv!`.
#
# Evaluation: the stored triangle is taken column by column, j = 1, ..., n,
# with one accumulator per element of `y`, which start at zero. For the
# upper triangle, column j first gives its own element the sum over rows
# i < j of `M[j, i] x[i]`, the stored `A[i, j]` conjugated for `hemv!`, one
# at a time in increasing i, then the diagonal term; then the rows i < j of
# the column update their accumulators by `fma(A[i, j], x[j], acc[i])` as
# the column form of `gemv!` does (`gemv_columns_group!`). For the lower
# triangle, column j continues its own accumulator, which holds the terms of
# the columns before it, with the diagonal term and then the rows i > j one
# at a time, and the rows i > j update their accumulators. Each element thus
# collects its terms in the order of the columns of the dense matrix from
# zero, as the reference kernel does, and is then stored as `fma_axpy(α, acc,
# scale(β, y))` with `-0.0` in place of `β*y` when `β == 0` (the store of
# `gemv!`), so the results are the bits of the reference kernel and of
# `gemv!('N')` on the dense matrix for every `W`, `U` and layout, except for
# the sign and payload of NaN results. The sequential sum of a column keeps
# the order of the reference; a lane-grouped sum would be another algorithm.
# The columns run in groups of `SYMV_COLUMNS` (`symv_upper_group!` and
# `symv_lower_group!`): the sums of their own elements run as independent
# chains, each in its order, in the lanes of a vector for a real type, and
# the group updates the other accumulators column by column in order.
#
# The accumulators are `y` itself when `β == 0`, `y` has unit stride and its
# element type is the compute type; otherwise the workspace, and without
# one the call runs the reference kernel. `A` is loaded by its own layout,
# `x` read one element at a time, and `y` stored by its layout. The default
# algorithm is that of `gemv!`.

default_algorithm(::SymvKernel, A::AbstractMatrix{T}, x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} = default_gemv(T)

@inline function symv_kernel!(alg::Union{Vectorized,Streaming}, lay::Layout, uplo::UpLo,
                              herm::Val, α::Number, A::AbstractMatrix, x::AbstractVector,
                              β::Number, y::AbstractVector, n::Int,
                              ws::Union{Workspace,Nothing})
    S = compute_type(alg, A, x, y)
    ylay = layout(y)
    if !(exact_zero(β) && ylay isa UnitStride && S === eltype(y)) && ws === nothing
        symv_kernel!(Reference(), lay, uplo, herm, α, A, x, β, y, n, ws)
        return nothing
    end
    symv_layout_kernel!(loop_algorithm(alg), layout(A), layout(x), ylay, uplo, herm, α, A, x,
                        β, y, n, ws, S)
    return nothing
end

@noinline function symv_layout_kernel!(alg::Vectorized{W,U}, alay::Layout, xlay::Layout,
                                       ylay::Layout, uplo::UpLo, herm::Val, α::Number,
                                       A::AbstractMatrix, x::AbstractVector, β::Number,
                                       y::AbstractVector, n::Int, ws::Union{Workspace,Nothing},
                                       ::Type{S}) where {W,U,S}
    check_vectorized(:symv!, A, x, y)
    check_vectorized_length(:symv!, n)
    GC.@preserve A x y ws begin
        a = GemvMatrix(alay, matrix_address(alay, A))
        xa = address(xlay, x)
        ya = address(ylay, y)
        if exact_zero(β) && ylay isa UnitStride && S === eltype(y)
            symv_columns!(Val(W), Val(U), alay, uplo, herm, S, a, xa, ya, n)
            foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, ya, false, ya, i)),
                           Vectorized{W,U}(), n)
        else
            acc = workspace_address(S, ws)
            symv_columns!(Val(W), Val(U), alay, uplo, herm, S, a, xa, acc, n)
            if ylay isa UnitStride
                foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, acc, β, ya, i)),
                               Vectorized{W,U}(), n)
            else
                @inbounds for i in 1:n
                    y[i] = finish(α, β, acc[i], ElementLoad(y, i))
                end
            end
        end
    end
    return nothing
end

# The accumulators `acc`, zeroed, then the columns of the triangle in groups
# of `SYMV_COLUMNS` (`symv_groups!`). Not inlined: both stores of
# `symv_layout_kernel!` call it, and its groups are most of the code.
@noinline function symv_columns!(::Val{W}, ::Val{U}, alay::Layout, uplo::UpLo, herm::Val,
                               ::Type{S}, A::GemvMatrix, x, acc, n::Int) where {W,U,S}
    lay = UnitStride()
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, zero(S), acc, i)), Vectorized{W,U}(),
                   n)
    symv_groups!(Val(W), SYMV_COLUMNS, alay, uplo isa Upper, herm, S, A, x, acc, n, 1)
    return nothing
end

"""
    SYMV_COLUMNS

The columns of the stored triangle that the vectorized `symv!` and `hemv!`
take at once, 8: the sums of their own elements run as independent chains,
each in its order, and the columns update the other elements together. Their
number changes the speed and not the bits.
"""
const SYMV_COLUMNS = Val(8)

# Groups of C columns from column j, then of C ÷ 2, and so on to single
# columns.
@inline function symv_groups!(::Val{W}, ::Val{C}, alay::Layout, upper::Bool, herm::Val,
                              ::Type{S}, A::GemvMatrix, x, acc, n::Int,
                              j::Int) where {W,C,S}
    while j + C - 1 <= n
        if upper
            symv_upper_group!(Val(W), Val(C), herm, S, A, x, acc, n, j)
        else
            symv_lower_group!(Val(W), Val(C), alay, herm, S, A, x, acc, n, j)
        end
        j += C
    end
    C > 1 && symv_groups!(Val(W), Val(C ÷ 2), alay, upper, herm, S, A, x, acc, n, j)
    return nothing
end

# Columns j, ..., j + C - 1 of the upper triangle. The element of column
# k = j + c - 1 sums `M[k, i] x[i]` over the rows i < k in increasing order
# from zero, the stored `A[i, k]` conjugated for `hemv!`, the C sums in step
# over the rows before the group, then each over the rows of the group
# before it, then the diagonal term; the rows before the group take the
# columns in order (`gemv_columns_group!`), and the rows of the group the
# columns of the group after them, one at a time.
@inline function symv_upper_group!(::Val{W}, ::Val{C}, herm::Val, ::Type{S}, A::GemvMatrix,
                                   x, acc, n::Int, j::Int) where {W,C,S}
    R = real(S)
    # The sums over the rows before the group and their updates by the
    # columns of the group; the rows of the group are not touched.
    sums = symv_rows!(Val(W), herm, S, A, x, acc, ntuple(_ -> zero(S), Val(C)), 1, j - 1, j)
    @inbounds for c in 1:C
        k = j + c - 1
        t = sums[c]
        for i in j:(k - 1)
            t = fma_dot(t, hermitian_conj(herm, widen_to(R, A[i, k])), widen_to(R, x[i]))
        end
        acc[k] = fma_dot(t, symv_diagonal(herm, R, A, k), widen_to(R, x[k]))
    end
    @inbounds for i in j:(j + C - 2), k in (i + 1):(j + C - 1)
        acc[i] = fma_dot(widen_to(R, acc[i]), widen_to(R, A[i, k]), widen_to(R, x[k]))
    end
    return nothing
end

# Columns j, ..., j + C - 1 of the lower triangle. The element of column
# k = j + c - 1 continues its accumulator, which holds the terms of the
# columns before the group, with the terms of the columns of the group
# before it, as their updates would add them, the diagonal term, and the
# rows i > k of its column in increasing order, `M[k, i]` the stored
# `A[i, k]` conjugated for `hemv!`: each over the rows of the group after it,
# then the C sums in step over the rows after the group; the rows after the
# group take the columns in order (`gemv_columns_group!`).
@inline function symv_lower_group!(::Val{W}, ::Val{C}, alay::Layout, herm::Val, ::Type{S},
                                   A::GemvMatrix, x, acc, n::Int, j::Int) where {W,C,S}
    R = real(S)
    last = j + C - 1
    sums = ntuple(Val(C)) do c
        @inline
        k = j + c - 1
        t = widen_to(R, @inbounds(acc[k]))
        for p in j:(k - 1)
            t = fma_dot(t, widen_to(R, @inbounds(A[k, p])), widen_to(R, @inbounds(x[p])))
        end
        t = fma_dot(t, symv_diagonal(herm, R, A, k), widen_to(R, @inbounds(x[k])))
        for i in (k + 1):last
            t = fma_dot(t, hermitian_conj(herm, widen_to(R, @inbounds(A[i, k]))),
                        widen_to(R, @inbounds(x[i])))
        end
        return t
    end
    sums = symv_rows!(Val(W), herm, S, A, x, acc, sums, last + 1, n, j, alay)
    @inbounds for c in 1:C
        acc[j + c - 1] = sums[c]
    end
    return nothing
end

# The sums of the columns from j over the rows r0, ..., r1 (`symv_row_sums`)
# and the updates of these rows of `acc` by the columns
# (`gemv_columns_group!`): one after the other, and for a real type with
# unit-stride columns and C = W in one pass, each block of W rows of the
# columns loaded once for its update, the columns in order, and transposed
# for the sums. The operations of each element are those of the two
# passes.
@inline function symv_rows!(::Val{W}, herm::Val, ::Type{S}, A::GemvMatrix, x, acc,
                            sums::NTuple{C}, r0::Int, r1::Int, j::Int,
                            alay::Layout=UnitStride()) where {W,S,C}
    sums = symv_row_sums(Val(W), herm, S, A, x, sums, r0, r1, j)
    r1 >= r0 || return sums
    rows = r0 == 1 ? A : below(alay, A, r0 - 1)
    gemv_columns_group!(Val(W), Val(C), UnitStride(), S, rows, x,
                        Contiguous{S}(pointer(acc, r0)), r1 - r0 + 1, j)
    return sums
end
@inline function symv_rows!(::Val{W}, herm::Val, ::Type{S},
                            A::GemvMatrix{UnitStride,ColumnAddress{S}}, x, acc,
                            sums::NTuple{W,S}, r0::Int, r1::Int, j::Int,
                            alay::Layout=UnitStride()) where {W,S<:Real}
    V = Vec{W,S}
    a = A.data
    xs = ntuple(@inline(c -> V(widen_to(S, @inbounds(x[j + c - 1])))), Val(W))
    t = V(sums)
    i = r0
    @inbounds while i + W - 1 <= r1
        cols = column_vectors(V, a, i, j)
        vstore(column_update(vload(V, pointer(acc, i)), cols, xs), pointer(acc, i))
        t = block_steps(t, transpose_square(Val(W), cols), row_broadcasts(V, x, i))
        i += W
    end
    @inbounds while i <= r1
        t = fma(row_lanes(V, a, i, j), V(widen_to(S, x[i])), t)
        yi = widen_to(S, acc[i])
        for c in 1:W
            yi = fma_dot(yi, widen_to(S, a[i, j + c - 1]), widen_to(S, x[j + c - 1]))
        end
        acc[i] = yi
        i += 1
    end
    return vector_lanes(t)
end
# Rows i, ..., i + W - 1 of the W columns from j; a function of its own,
# since a closure over the loop's i would box it.
@inline column_vectors(::Type{Vec{W,S}}, a::ColumnAddress{S}, i::Int, j::Int) where {W,S} =
    ntuple(@inline(c -> vload(Vec{W,S}, pointer(a, i, j + c - 1))), Val(W))
# A vector of rows of acc plus the columns times the broadcasts, the columns
# in order, as `gemv_columns_step`.
@inline function column_update(yv::V, cols::NTuple{C,V}, xs::NTuple{C,V}) where {C,V}
    for c in 1:C
        yv = fma(cols[c], xs[c], yv)
    end
    return yv
end

# Rows r0, ..., r1 of the C sums of the columns from j, in increasing order:
# one row at a time for each sum, and for a real type with unit-stride
# columns and C = W, the sums in the lanes of one vector, the rows in blocks
# of W loaded as W parts of the columns and transposed in registers
# (`transposed_block`), and the rows left one element per lane. A lane takes
# the operations of its scalar sum.
@inline function symv_row_sums(::Val{W}, herm::Val, ::Type{S}, A::GemvMatrix, x,
                               sums::NTuple{C}, r0::Int, r1::Int, j::Int) where {W,S,C}
    @inbounds for i in r0:r1
        sums = symv_chain_step(herm, real(S), A, x, sums, i, j)
    end
    return sums
end
@inline function symv_row_sums(::Val{W}, herm::Val, ::Type{S},
                               A::GemvMatrix{UnitStride,ColumnAddress{S}}, x,
                               sums::NTuple{W,S}, r0::Int, r1::Int,
                               j::Int) where {W,S<:Real}
    V = Vec{W,S}
    a = A.data
    t = V(sums)
    i = r0
    while i + W - 1 <= r1
        t = block_steps(t, transposed_block(Val(W), a, i, j), row_broadcasts(V, x, i))
        i += W
    end
    while i <= r1
        t = fma(row_lanes(V, a, i, j), V(widen_to(S, @inbounds(x[i]))), t)
        i += 1
    end
    return vector_lanes(t)
end
@inline vector_lanes(t::Vec{W}) where {W} = ntuple(@inline(c -> t[c]), Val(W))
# The broadcasts of x[i], ..., x[i + W - 1], and the W elements of row i from
# column j; functions of their own, since a closure over the loop's i would
# box it.
@inline row_broadcasts(::Type{Vec{W,S}}, x, i::Int) where {W,S} =
    ntuple(@inline(l -> Vec{W,S}(widen_to(S, @inbounds(x[i + l - 1])))), Val(W))
@inline row_lanes(::Type{Vec{W,S}}, a::ColumnAddress{S}, i::Int, j::Int) where {W,S} =
    Vec{W,S}(ntuple(@inline(c -> @inbounds(a[i, j + c - 1])), Val(W)))

# Row i of the C sums of the columns from j: `M[k, i] x[i]` for each column k,
# the stored `A[i, k]` conjugated for `hemv!`.
@inline function symv_chain_step(herm::Val, ::Type{R}, A::GemvMatrix, x, sums::NTuple{C},
                                 i::Int, j::Int) where {R,C}
    xi = widen_to(R, @inbounds(x[i]))
    return ntuple(@inline(c -> fma_dot(sums[c],
                                       hermitian_conj(herm,
                                                      widen_to(R, @inbounds(A[i, j + c - 1]))),
                                       xi)), Val(C))
end
@inline function symv_diagonal(herm::Val, ::Type{R}, A::GemvMatrix, k::Int) where {R}
    d = widen_to(R, @inbounds(A[k, k]))
    return herm === Val(true) ? complex(real(d), zero(R)) : d
end

@inline hermitian_conj(::Val{true}, a) = conj(a)
@inline hermitian_conj(::Val{false}, a) = a

# The matrix operand with its rows j + 1, ..., n as rows 1, ...: a shifted
# address for a strided matrix, a slice for a generic one.
@inline below(lay::Union{UnitStride,NonUnitStride}, A::GemvMatrix{<:Layout,ColumnAddress{T}},
              j::Int) where {T} =
    GemvMatrix(A.layout, ColumnAddress{T}(pointer(A.data, j + 1, 1), A.data.rs, A.data.cs))
@inline below(::GenericLayout, A::GemvMatrix, j::Int) =
    GemvMatrix(A.layout, kernel_view(A.data, (j + 1):size(A.data, 1), 1:size(A.data, 2)))

# The query of the Streaming algorithm, as for gemv!.
rounding_depth(f::SymvKernel, alg::Streaming, ::Type{T}, n::Integer) where {T<:Number} =
    rounding_depth(f, loop_algorithm(alg), T, n)
