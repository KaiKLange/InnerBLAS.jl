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
# chains, each in its order, in the lanes of a vector for a real type or of
# a pair of vectors of parts for a complex type, and the group updates the
# other accumulators column by column in order.
#
# The accumulators are `y` itself when `β == 0`, `y` has unit stride and its
# element type is the compute type; otherwise the workspace, and without one
# blocks of rows hold them in registers for `A` of unit stride
# (`symv_row_blocks!`), and the call runs the reference kernel for other
# layouts. `A` is loaded by its own layout,
# `x` read one element at a time, and `y` stored by its layout. The default
# algorithm is that of `gemv!`.

default_algorithm(::SymvKernel, A::AbstractMatrix{T}, x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} = default_gemv(T)

@inline function symv_kernel!(alg::Union{Vectorized,Streaming}, lay::Layout, uplo::UpLo,
                              herm::Val, α::Number, A::AbstractMatrix, x::AbstractVector,
                              β::Number, y::AbstractVector, n::Int,
                              ws::Union{Workspace,Nothing})
    S = compute_type(alg, A, x, y)
    # The vectors take layouts of two outcomes each (`strided_layout`,
    # `settled_layout`): the layout of an array whose alignment is a
    # run-time test has three.
    generic = lay isa GenericLayout
    ylay = generic ? settled_layout(y) : strided_layout(y)
    rows = layout(A) isa UnitStride && loop_algorithm(alg) isa Vectorized
    inplace = exact_zero(β) && ylay isa UnitStride && S === eltype(y)
    if (rows && n <= symv_row_order(alg, S, uplo)) ||
       (!inplace && ws === nothing)
        if rows
            check_vectorized(:symv!, A, x, y)
            symv_row_blocks!(loop_algorithm(alg), uplo isa Upper, herm, α, A, x, β, y, n)
        else
            symv_kernel!(Reference(), lay, uplo, herm, α, A, x, β, y, n, ws)
        end
        return nothing
    end
    # Resolve the matrix layout before combining the two vector layouts.
    # Three independent stride unions otherwise exceed union splitting and
    # box scalar arguments at the call to the column driver.
    alay = generic ? settled_layout(A) : strided_layout(A)
    xlay = generic ? settled_layout(x) : strided_layout(x)
    if alay isa UnitStride
        symv_layout_kernel!(loop_algorithm(alg), UnitStride(), xlay, ylay, uplo,
                            herm, α, A, x, β, y, n, ws, S)
    elseif alay isa NonUnitStride
        symv_layout_kernel!(loop_algorithm(alg), NonUnitStride(), xlay, ylay, uplo,
                            herm, α, A, x, β, y, n, ws, S)
    else
        symv_layout_kernel!(loop_algorithm(alg), GenericLayout(), xlay, ylay, uplo,
                            herm, α, A, x, β, y, n, ws, S)
    end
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
    L = symv_lanes(Val(W))
    symv_groups!(L, L, alay, uplo isa Upper, herm, S, A, x, acc, n, 1)
    return nothing
end

"""
    SYMV_COLUMNS

The columns of the stored triangle that the vectorized `symv!` and `hemv!`
take at once, at most 8, and the lanes of the vectors of the columns: the
sums of their own elements run as independent chains, each in its order,
held in the lanes of a vector with the rows read in blocks transposed in
registers, and the columns update the other elements together. A width `W`
of the algorithm above 8 takes 8. Their number changes the speed and not the
bits.
"""
const SYMV_COLUMNS = 8
@inline symv_lanes(::Val{W}) where {W} = Val(min(W, SYMV_COLUMNS))

# Groups of C columns from column j, then the n - j + 1 < C columns left:
# for the upper triangle of a real type as one group (`symv_upper_last!`),
# whose sums over the rows before it run as independent chains in one pass;
# otherwise in groups of C ÷ 2, C ÷ 4, ... columns. The lower triangle has
# no rows after these columns, and a complex type pays for the chains that
# a group of fewer columns would not run.
@inline function symv_groups!(::Val{W}, ::Val{C}, alay::Layout, upper::Bool, herm::Val,
                              ::Type{S}, A::GemvMatrix, x, acc, n::Int,
                              j::Int) where {W,C,S}
    if symv_pairs(Val(W), Val(C), S, A) && n * n * sizeof(S) <= SYMV_PAIR_BYTES
        while j + 2C - 1 <= n
            if upper
                symv_upper_pair!(Val(W), herm, S, A, x, acc, n, j)
            else
                symv_lower_pair!(Val(W), alay, herm, S, A, x, acc, n, j)
            end
            j += 2C
        end
    end
    while j + C - 1 <= n
        if upper
            symv_upper_group!(Val(W), Val(C), herm, S, A, x, acc, n, j)
        else
            symv_lower_group!(Val(W), Val(C), alay, herm, S, A, x, acc, n, j)
        end
        j += C
    end
    if upper && S <: Real
        C > 1 && j <= n && symv_upper_last!(Val(W), Val(C), herm, S, A, x, acc, n, j)
    else
        C > 1 && symv_groups!(Val(W), Val(C ÷ 2), alay, upper, herm, S, A, x, acc, n, j)
    end
    return nothing
end

# The k = n - j + 1 < C columns j, ..., n of the upper triangle, with the
# operations of groups of C ÷ 2, C ÷ 4, ... columns one after the other:
# the sums over the rows before them as C - 1 scalar chains in one pass, of
# which those after the k-th read column n and are not used
# (`symv_last_sums`); the updates of these rows by the columns in groups of
# C ÷ 2, C ÷ 4, ... (`symv_upper_updates!`); then the rows of the columns
# (`symv_upper_rest!`). Each element and each sum takes its terms in the
# order of the groups. The chains run in one pass instead of one pass per
# group, and the code holds one pass of chains instead of one group per
# size.
@inline function symv_upper_last!(::Val{W}, ::Val{C}, herm::Val, ::Type{S}, A::GemvMatrix,
                                  x, acc, n::Int, j::Int) where {W,C,S}
    sums = symv_last_sums(Val(C - 1), herm, S, A, x, j - 1, j, n)
    symv_upper_updates!(Val(W), Val(C ÷ 2), S, A, x, acc, j - 1, j, n)
    symv_upper_rest!(herm, S, A, x, acc, sums, j, n - j + 1)
    return nothing
end
@inline function symv_last_sums(::Val{K}, herm::Val, ::Type{S}, A::GemvMatrix, x, r1::Int,
                                j::Int, n::Int) where {K,S}
    R = real(S)
    sums = ntuple(_ -> zero(S), Val(K))
    @inbounds for i in 1:r1
        sums = symv_last_step(herm, R, A, x, sums, i, j, n)
    end
    return sums
end
# Row i of the sums: `symv_chain_step` with the columns after n read as
# column n. A function of its own, since a closure over the loop's sums
# would box them.
@inline function symv_last_step(herm::Val, ::Type{R}, A::GemvMatrix, x, sums::NTuple{K},
                                i::Int, j::Int, n::Int) where {R,K}
    xi = widen_to(R, @inbounds(x[i]))
    return ntuple(@inline(c -> fma_dot(sums[c],
                                       hermitian_conj(herm,
                                                      widen_to(R,
                                                               row_element(A, i,
                                                                           min(j + c - 1,
                                                                               n)))),
                                       xi)), Val(K))
end
# Rows 1, ..., r1 updated by the columns j, ..., n in groups of C, C ÷ 2, ...
# columns, as the groups of `symv_rows!` update them.
@inline function symv_upper_updates!(::Val{W}, ::Val{C}, ::Type{S}, A::GemvMatrix, x, acc,
                                     r1::Int, j::Int, n::Int) where {W,C,S}
    if j + C - 1 <= n
        r1 >= 1 && gemv_columns_group!(Val(W), Val(C), UnitStride(), S, A, x,
                                       Contiguous{S}(pointer(acc, 1)), r1, j)
        j += C
    end
    C > 1 && symv_upper_updates!(Val(W), Val(C ÷ 2), S, A, x, acc, r1, j, n)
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
    # The sums over the rows before the group and their updates by the
    # columns of the group; the rows of the group are not touched.
    sums = symv_rows!(Val(W), herm, S, A, x, acc, ntuple(_ -> zero(S), Val(C)), 1, j - 1, j)
    symv_upper_rest!(herm, S, A, x, acc, sums, j)
    return nothing
end
# The rows of the group of columns from j, after the sums over the rows
# before the group: the sums go on over the rows of the group before each
# column, then take the diagonal term, and the rows of the group take the
# columns of the group after them.
@inline function symv_upper_rest!(herm::Val, ::Type{S}, A::GemvMatrix, x, acc,
                                  sums::NTuple{C}, j::Int) where {S,C}
    R = real(S)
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
# The same for the first `count` of the sums, a number known at run time.
@inline function symv_upper_rest!(herm::Val, ::Type{S}, A::GemvMatrix, x, acc,
                                  sums::NTuple, j::Int, count::Int) where {S}
    R = real(S)
    @inbounds for c in 1:count
        k = j + c - 1
        t = sums[c]
        for i in j:(k - 1)
            t = fma_dot(t, hermitian_conj(herm, widen_to(R, A[i, k])), widen_to(R, x[i]))
        end
        acc[k] = fma_dot(t, symv_diagonal(herm, R, A, k), widen_to(R, x[k]))
    end
    @inbounds for i in j:(j + count - 2), k in (i + 1):(j + count - 1)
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
    last = j + C - 1
    sums = symv_lower_start(Val(C), herm, S, A, x, acc, j)
    sums = symv_rows!(Val(W), herm, S, A, x, acc, sums, last + 1, n, j, alay)
    @inbounds for c in 1:C
        acc[j + c - 1] = sums[c]
    end
    return nothing
end
# The sums of the group of columns from j over its rows: the accumulators,
# the terms of the columns of the group before each element, the diagonal
# term and the rows of the group after it.
@inline function symv_lower_start(::Val{C}, herm::Val, ::Type{S}, A::GemvMatrix, x, acc,
                                  j::Int) where {C,S}
    R = real(S)
    last = j + C - 1
    return ntuple(Val(C)) do c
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
end

"""
    SYMV_PAIR_BYTES

The largest dense matrix, in bytes, for which the vectorized `symv!` takes
two groups of `SYMV_COLUMNS` columns at once for a real type with
unit-stride columns: the rows that both groups take run in one pass, whose
two chains of sums are independent, so that the latency of one chain does
not bound the pass. The operations of each element and their order are those
of the two groups one after the other, so the bound changes the speed and not
the bits.
"""
const SYMV_PAIR_BYTES = 2^21
@inline symv_pairs(::Val{W}, ::Val{C}, ::Type{S}, A::GemvMatrix) where {W,C,S} = false
@inline symv_pairs(::Val{W}, ::Val{W}, ::Type{S},
                   A::GemvMatrix{UnitStride,ColumnAddress{S}}) where {W,S<:Real} = true

# Columns j, ..., j + 2W - 1 of the upper triangle: the rows before the
# first group for both groups, the rest of the first group, then the rows of
# the first group and the rest of the second.
@inline function symv_upper_pair!(::Val{W}, herm::Val, ::Type{S}, A::GemvMatrix, x, acc,
                                  n::Int, j::Int) where {W,S}
    z = ntuple(_ -> zero(S), Val(W))
    s1, s2 = symv_rows_pair!(Val(W), S, A, x, acc, z, z, 1, j - 1, j)
    symv_upper_rest!(herm, S, A, x, acc, s1, j)
    s2 = symv_rows!(Val(W), herm, S, A, x, acc, s2, j, j + W - 1, j + W)
    symv_upper_rest!(herm, S, A, x, acc, s2, j + W)
    return nothing
end

# Columns j, ..., j + 2W - 1 of the lower triangle: the first group over its
# rows and those of the second group, which updates the accumulators of the
# second, the second group over its rows, then the rows after both groups
# for both.
@inline function symv_lower_pair!(::Val{W}, alay::Layout, herm::Val, ::Type{S},
                                  A::GemvMatrix, x, acc, n::Int, j::Int) where {W,S}
    s1 = symv_lower_start(Val(W), herm, S, A, x, acc, j)
    s1 = symv_rows!(Val(W), herm, S, A, x, acc, s1, j + W, j + 2W - 1, j, alay)
    s2 = symv_lower_start(Val(W), herm, S, A, x, acc, j + W)
    s1, s2 = symv_rows_pair!(Val(W), S, A, x, acc, s1, s2, j + 2W, n, j)
    @inbounds for c in 1:W
        acc[j + c - 1] = s1[c]
        acc[j + W + c - 1] = s2[c]
    end
    return nothing
end

# Rows r0, ..., r1 of the 2W columns from j: the sums of the two groups of W
# columns in two vectors, and the updates of these rows of `acc` by the 2W
# columns in order, as two calls of `symv_rows!` would give them.
@inline function symv_rows_pair!(::Val{W}, ::Type{S},
                                 A::GemvMatrix{UnitStride,ColumnAddress{S}}, x, acc,
                                 s1::NTuple{W,S}, s2::NTuple{W,S}, r0::Int, r1::Int,
                                 j::Int) where {W,S<:Real}
    V = Vec{W,S}
    a = A.data
    xs1 = ntuple(@inline(c -> V(widen_to(S, @inbounds(x[j + c - 1])))), Val(W))
    xs2 = ntuple(@inline(c -> V(widen_to(S, @inbounds(x[j + W + c - 1])))), Val(W))
    t1 = V(s1)
    t2 = V(s2)
    i = r0
    @inbounds while i + W - 1 <= r1
        b = row_broadcasts(V, x, i)
        cols = column_vectors(V, a, i, j)
        yv = column_update(vload(V, pointer(acc, i)), cols, xs1)
        t1 = block_steps(t1, transpose_square(Val(W), cols), b)
        cols = column_vectors(V, a, i, j + W)
        vstore(column_update(yv, cols, xs2), pointer(acc, i))
        t2 = block_steps(t2, transpose_square(Val(W), cols), b)
        i += W
    end
    @inbounds while i <= r1
        xi = V(widen_to(S, x[i]))
        t1 = fma(row_lanes(V, a, i, j), xi, t1)
        t2 = fma(row_lanes(V, a, i, j + W), xi, t2)
        yi = widen_to(S, acc[i])
        for c in 1:(2W)
            yi = fma_dot(yi, widen_to(S, tail_element(a, i, j + c - 1)),
                         widen_to(S, x[j + c - 1]))
        end
        acc[i] = yi
        i += 1
    end
    return vector_lanes(t1), vector_lanes(t2)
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
            yi = fma_dot(yi, widen_to(S, tail_element(a, i, j + c - 1)),
                         widen_to(S, x[j + c - 1]))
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
# one row at a time for each sum, and for unit-stride columns and C = W,
# the sums in the lanes of one vector for a real type, or of a pair of
# vectors of parts for a complex type, the rows in blocks of W loaded as W
# parts of the columns and transposed in registers (`transposed_block`), and
# the rows left one element per lane. A lane takes the operations of its
# scalar sum.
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
@inline function symv_row_sums(::Val{W}, herm::Val, ::Type{S},
                               A::GemvMatrix{UnitStride,ColumnAddress{S}}, x,
                               sums::NTuple{W,S}, r0::Int, r1::Int,
                               j::Int) where {W,S<:Complex}
    V = Vec{W,real(S)}
    a = A.data
    t = (V(map(real, sums)), V(map(imag, sums)))
    i = r0
    while i + W - 1 <= r1
        rows = map(u -> hermitian_parts(herm, u), transposed_block(Val(W), a, i, j))
        t = symv_steps(t, rows, x, i)
        i += W
    end
    while i <= r1
        t = symv_step(t, row_parts(Val(W), herm, a, i, j), @inbounds(x[i]))
        i += 1
    end
    return complex_lanes(t)
end
# Row i of the columns j, ..., j + W - 1 conjugated for `hemv!`, as vectors of
# parts, and the lanes of a pair of vectors of parts as complex numbers;
# functions of their own, since a closure over the loop's i or t would box
# it.
@inline function row_parts(::Val{W}, herm::Val, a::ColumnAddress{S}, i::Int,
                           j::Int) where {W,S}
    R = real(S)
    re = ntuple(@inline(c -> unordered_part(a, i, j + c - 1, 0)), Val(W))
    im = ntuple(@inline(c -> unordered_part(a, i, j + c - 1, 1)), Val(W))
    v = Vec{W,R}(im)
    return (Vec{W,R}(re), herm === Val(true) ? -v : v)
end
@inline complex_lanes((re, im)::Tuple{Vec{W},Vec{W}}) where {W} =
    ntuple(@inline(c -> complex(re[c], im[c])), Val(W))
@inline vector_lanes(t::Vec{W}) where {W} = ntuple(@inline(c -> t[c]), Val(W))
# The broadcasts of x[i], ..., x[i + W - 1], and the W elements of row i from
# column j; functions of their own, since a closure over the loop's i would
# box it.
@inline row_broadcasts(::Type{Vec{W,S}}, x, i::Int) where {W,S} =
    ntuple(@inline(l -> Vec{W,S}(widen_to(S, @inbounds(x[i + l - 1])))), Val(W))
@inline row_lanes(::Type{Vec{W,S}}, a::ColumnAddress{S}, i::Int, j::Int) where {W,S} =
    Vec{W,S}(ntuple(@inline(c -> unordered_part(a, i, j + c - 1, 0)), Val(W)))
# Read component k (0 real, 1 imaginary) through an unordered atomic load.
# This prevents strided row accesses from being combined into a hardware gather.
@inline unordered_part(a::ColumnAddress{T}, i::Int, j::Int, k::Int) where {T} =
    unsafe_load(Ptr{real(T)}(pointer(a, i, j)) + k * sizeof(real(T)), :unordered)

# Row i of the C sums of the columns from j: `M[k, i] x[i]` for each column k,
# the stored `A[i, k]` conjugated for `hemv!`.
@inline function symv_chain_step(herm::Val, ::Type{R}, A::GemvMatrix, x, sums::NTuple{C},
                                 i::Int, j::Int) where {R,C}
    xi = widen_to(R, @inbounds(x[i]))
    return ntuple(@inline(c -> fma_dot(sums[c],
                                       hermitian_conj(herm,
                                                      widen_to(R, row_element(A, i,
                                                                              j + c - 1))),
                                       xi)), Val(C))
end
# Read a dense row element. Real unit-stride column addresses use unordered
# loads to keep independent row accesses out of a hardware gather; complex
# addresses retain their component load path.
@inline row_element(A::GemvMatrix, i::Int, j::Int) = @inbounds A[i, j]
@inline row_element(A::GemvMatrix{UnitStride,ColumnAddress{T}}, i::Int,
                    j::Int) where {T<:Real} = unordered_part(A.data, i, j, 0)
@inline function symv_diagonal(herm::Val, ::Type{R}, A::GemvMatrix, k::Int) where {R}
    d = widen_to(R, @inbounds(A[k, k]))
    return herm === Val(true) && !(d isa Real) ? complex(real(d), zero(R)) : d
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

# Without a workspace: blocks of `SYMV_ROW_VECTORS` vectors of W rows, then
# single vectors, then vectors of halving width. Each block sums the
# terms of its rows over the columns of the dense matrix in increasing order
# from zero, in registers (`symv_block_sums`), and stores its elements as
# `finish` does, so every element receives the operations of the column
# form. The sums take the conjugation of `hemv!` as a run-time flag and do
# not depend on the scalars, so that one method serves every call of an
# element type. Keeping conjugation as a value avoids separate large method
# specializations for symmetric and Hermitian products.
@noinline function symv_row_blocks!(::Vectorized{W}, upper::Bool, herm::Val, α::Number,
                                    A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                                    y::AbstractVector, n::Int) where {W,T}
    a = ColumnAddress(A)
    h = herm === Val(true)
    V = symv_row_vectors(T)
    GC.@preserve A x y begin
        r = 1
        while r + V * W - 1 <= n
            symv_block_store!(symv_block_sums(Val(W), Val(V), upper, h, a, x, n, r), α, β, y, r)
            r += V * W
        end
        while r + W - 1 <= n
            symv_block_store!(symv_block_sums(Val(W), Val(1), upper, h, a, x, n, r), α, β, y, r)
            r += W
        end
        W > 1 && symv_row_tail!(Val(W ÷ 2), upper, h, α, a, x, β, y, n, r)
    end
    return nothing
end

# The remainder starts on a W-row boundary, hence also on the boundaries
# of the smaller vectors. Their sums retain increasing column order.
@inline function symv_row_tail!(::Val{W}, upper::Bool, herm, α::Number,
                                a::ColumnAddress, x::AbstractVector, β::Number,
                                y::AbstractVector, n::Int, r::Int) where {W}
    if r + W - 1 <= n
        symv_block_store!(symv_block_sums(Val(W), Val(1), upper, herm, a, x, n, r),
                          α, β, y, r)
        r += W
    end
    W > 1 && symv_row_tail!(Val(W ÷ 2), upper, herm, α, a, x, β, y, n, r)
    return nothing
end

"""
    SYMV_ROW_VECTORS

The vectors of rows that the vectorized `symv!` and `hemv!` sum at once in
blocks of rows, per BLAS element type: independent chains, one per vector.
Their number changes the speed and not the bits. Float64 takes 2: its
blocks of 4 vectors spill registers in the transposes and took 1.03 to 1.25
times as long at orders 32 to 160 on AVX-512 (Xeon W-2145). The other types,
and element types other than the BLAS types, take 4.
"""
const SYMV_ROW_VECTORS = (Float32=4, Float64=2, ComplexF32=4, ComplexF64=4)
@inline symv_row_vectors(::Type{T}) where {T} =
    T <: BlasFloat ? type_entry(SYMV_ROW_VECTORS, T) : 4

"""
    SYMV_ROW_ORDERS

The orders up to which the default algorithm of `symv!` and `hemv!` for a
BLAS type, with an `A` of unit stride, takes the blocks of rows of
`SYMV_ROW_VECTORS` vectors also when `y` or the workspace can hold the
accumulators of the column form, for the upper and the lower triangle. The
blocks of rows load W elements per vector of the default width, where the
column form takes 8 lanes, and have no fixed work per group of columns;
both forms give the same bits.
"""
const SYMV_ROW_ORDERS = (Float32=(upper=320, lower=192), Float64=(upper=160, lower=64),
                         ComplexF32=(upper=448, lower=448),
                         ComplexF64=(upper=224, lower=224))
@inline symv_row_orders(::Type) = (upper=0, lower=0)
@inline symv_row_orders(::Type{Float32}) = SYMV_ROW_ORDERS.Float32
@inline symv_row_orders(::Type{Float64}) = SYMV_ROW_ORDERS.Float64
@inline symv_row_orders(::Type{ComplexF32}) = SYMV_ROW_ORDERS.ComplexF32
@inline symv_row_orders(::Type{ComplexF64}) = SYMV_ROW_ORDERS.ComplexF64
# The order up to which `alg` takes the blocks of rows with a workspace or
# with `y` as the accumulators: 0 for an algorithm other than the default.
@inline function symv_row_order(alg::Algorithm, ::Type{S}, uplo::UpLo) where {S}
    alg === default_gemv(S) || return 0
    orders = symv_row_orders(S)
    return uplo isa Upper ? orders.upper : orders.lower
end

@inline function symv_block_store!(accs::NTuple{V,Any}, α::Number, β::Number,
                                   y::AbstractVector, r::Int) where {V}
    W = lanes_of(first(accs))
    lay = layout(y)
    for v in 1:V
        i = r + (v - 1) * W
        acc = accs[v]
        if acc isa Vec
            store_block!(lay, Val(W), α, β, y, i, acc)
        else
            store_block!(lay, Val(W), α, β, y, i, acc...)
        end
    end
    return nothing
end
@inline lanes_of(::Vec{W}) where {W} = W
@inline lanes_of(::Tuple{Vec{W},Vec{W}}) where {W} = W

# The sums of the V vectors of W rows from row r over the columns of the
# dense matrix: the columns in blocks of W, which are disjoint from the rows
# of a vector or its diagonal block, then the columns left. A block before
# the rows of a vector (upper) or after them (lower) is a block of rows of
# the stored triangle, transposed in registers and conjugated for `hemv!`;
# one on the other side is W columns of it; the diagonal block of a vector
# is W columns loaded as vectors of their stored lanes, transposed in
# registers and selected lane by lane (`symv_diagonal_steps`). The columns
# left, fewer than W after the last block, lie after the rows of every
# vector: W rows of each column above the diagonal, and below it the rows of
# the last W rows of the triangle, loaded as a block that overlaps the blocks
# before, without its rows in the other triangle, and transposed in
# registers (`symv_leftover_steps`).
@noinline function symv_block_sums(::Val{W}, ::Val{V}, upper::Bool, herm,
                                   a::ColumnAddress{T}, x::AbstractVector, n::Int,
                                   r::Int) where {W,V,T}
    accs = ntuple(_ -> zero_parts(Val(W), T), Val(V))
    # Split the columns into those before, across, and after this row block.
    # Since r - 1 is a multiple of W, only the middle section touches a diagonal
    # block; the outer loops can use their simpler load paths without a call.
    jb = 1
    while jb < r
        accs = symv_side_steps(Val(W), upper, herm, a, x, accs, jb, r)
        jb += W
    end
    while jb < r + V * W
        accs = symv_block_steps(Val(W), upper, herm, a, x, accs, jb, r)
        jb += W
    end
    while jb + W - 1 <= n
        accs = symv_side_steps(Val(W), !upper, herm, a, x, accs, jb, r)
        jb += W
    end
    jb <= n && (accs = symv_leftover_steps(Val(W), upper, herm, a, x, accs, jb, n, r))
    return accs
end

# The W columns from jb on each vector of rows of a block from r, all on one
# side of the rows: a block of rows of the stored triangle transposed in
# registers if `transposed`, otherwise W columns of it.
@inline symv_side_steps(::Val{W}, transposed::Bool, herm, a::ColumnAddress{T},
                        x::AbstractVector, accs::NTuple{V,Any}, jb::Int,
                        r::Int) where {W,T,V} =
    ntuple(@inline(v -> symv_side_step(Val(W), transposed, herm, a, x, accs[v], jb,
                                       r + (v - 1) * W)), Val(V))
@inline function symv_side_step(::Val{W}, transposed::Bool, herm, a::ColumnAddress{T},
                                x::AbstractVector, t, jb::Int, rv::Int) where {W,T}
    if transposed
        rows = map(u -> hermitian_parts(herm, u), transposed_block(Val(W), a, jb, rv))
        return symv_steps(t, rows, x, jb)
    end
    return symv_steps(t, ntuple(@inline(l -> column_load(Val(W), a, rv, jb + l - 1)), Val(W)),
                      x, jb)
end

# The W columns from jb on each vector of rows of a block from r.
@inline symv_block_steps(::Val{W}, upper::Bool, herm, a::ColumnAddress{T},
                         x::AbstractVector, accs::NTuple{V,Any}, jb::Int,
                         r::Int) where {W,T,V} =
    ntuple(@inline(v -> symv_vector_steps(Val(W), upper, herm, a, x, accs[v], jb,
                                          r + (v - 1) * W)), Val(V))
@inline function symv_vector_steps(::Val{W}, upper::Bool, herm, a::ColumnAddress{T},
                                   x::AbstractVector, t, jb::Int, rv::Int) where {W,T}
    if jb == rv
        return symv_diagonal_steps(Val(W), upper, herm, a, x, t, rv)
    elseif (jb < rv) == upper
        rows = map(u -> hermitian_parts(herm, u), transposed_block(Val(W), a, jb, rv))
        return symv_steps(t, rows, x, jb)
    else
        return symv_steps(t, ntuple(@inline(l -> column_load(Val(W), a, rv, jb + l - 1)),
                                    Val(W)), x, jb)
    end
end

# The diagonal block of the vector of rows from rv: column c of the dense
# block is column c of the stored triangle in the lanes on its side of the
# diagonal and row c, conjugated for `hemv!`, in the others, and the diagonal
# of `hemv!` is its real part with a zero imaginary part. The columns are
# loaded as vectors of their stored lanes, the others zero
# (`stored_lanes_load`), and transposed in registers.
# Keep this diagonal reconstruction out of line: each vector needs it once,
# and duplicating it in every block would enlarge the main loop.
@noinline function symv_diagonal_steps(::Val{W}, upper::Bool, herm, a::ColumnAddress{T},
                                       x::AbstractVector, t, rv::Int) where {W,T}
    # A branch per triangle, so that the masks are constants.
    cols = upper ?
           ntuple(@inline(c -> stored_lanes_load(Val(W), a, rv, rv + c - 1, 1, c)), Val(W)) :
           ntuple(@inline(c -> stored_lanes_load(Val(W), a, rv, rv + c - 1, c, W)), Val(W))
    rows = map(u -> hermitian_parts(herm, u), transposed_parts(Val(W), cols))
    I = sizeof(real(T)) == 4 ? Int32 : Int64
    s = upper ? one(I) : -one(I)
    key = Vec{W,I}(ntuple(@inline(l -> s * I(l)), Val(W)))
    return symv_diagonal_terms(t, cols, rows, key, s, is_herm(herm), x, rv)
end
# Load rows r through r + W - 1 of column i only in lanes lo:hi; zero the
# others. The mask enforces the no-read contract for the unstored triangle.
# Use element-width lane indices so the mask matches the vector representation.
@inline function stored_lanes_load(::Val{W}, a::ColumnAddress{T}, r::Int, i::Int, lo::Int,
                                   hi::Int) where {W,T<:Real}
    I = sizeof(T) == 4 ? Int32 : Int64
    k = Vec{W,I}(ntuple(I, Val(W)))
    return vload(Vec{W,T}, pointer(a, r, i), (k >= I(lo)) & (k <= I(hi)))
end
@inline function stored_lanes_load(::Val{W}, a::ColumnAddress{Complex{F}}, r::Int, i::Int,
                                   lo::Int, hi::Int) where {W,F}
    I = sizeof(F) == 4 ? Int32 : Int64
    k = Vec{2W,I}(ntuple(I, Val(2W)))
    return deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, r, i)),
                              (k >= I(2lo - 1)) & (k <= I(2hi))))
end
@inline transposed_parts(::Val{W}, cols::NTuple{W,Vec}) where {W} =
    transpose_square(Val(W), cols)
@inline function transposed_parts(::Val{W},
                                  cols::Tuple{Tuple{V,V},Vararg{Tuple{V,V}}}) where {W,V<:Vec}
    re = transpose_square(Val(W), map(first, cols))
    im = transpose_square(Val(W), map(last, cols))
    return map(tuple, re, im)
end
# The W terms of the diagonal block in the order of the columns. The lanes l
# of column c on the stored side are those with s l <= s c, for s = 1 above
# the diagonal and s = -1 below it.
@generated function symv_diagonal_terms(t, cols::NTuple{W,Any}, rows::NTuple{W,Any},
                                        key::Vec{W,I}, s::I, herm::Bool, x, rv::Int) where {W,I}
    body = Expr[]
    for c in 1:W
        push!(body, :(m = key <= s * $(I(c))))
        if t <: Tuple
            push!(body, quote
                      re = vifelse(m, cols[$c][1], rows[$c][1])
                      im = vifelse(m, cols[$c][2], rows[$c][2])
                      herm && (im = vifelse(key == s * $(I(c)), zero(im), im))
                      t = symv_step(t, (re, im), @inbounds(x[rv + $(c - 1)]))
                  end)
        else
            push!(body, :(t = symv_step(t, vifelse(m, cols[$c], rows[$c]),
                                        @inbounds(x[rv + $(c - 1)]))))
        end
    end
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end

# The columns jb, ..., n, fewer than W, which lie after the rows of every
# vector of the block from r: above the diagonal W rows of each column, and
# below it the rows jb, ..., n of the columns of the vector, taken from the
# block of the last W rows transposed in registers, whose rows before jb,
# which can lie in the other triangle, are not loaded.
@inline symv_leftover_steps(::Val{W}, upper::Bool, herm, a::ColumnAddress,
                            x::AbstractVector, accs::NTuple{V,Any}, jb::Int, n::Int,
                            r::Int) where {W,V} =
    ntuple(@inline(v -> symv_leftover_step(Val(W), upper, herm, a, x, accs[v], jb, n,
                                           r + (v - 1) * W)), Val(V))
@inline function symv_leftover_step(::Val{W}, upper::Bool, herm, a::ColumnAddress,
                                    x::AbstractVector, t, jb::Int, n::Int,
                                    rv::Int) where {W}
    if upper
        for j in jb:n
            t = symv_step(t, column_load(Val(W), a, rv, j), @inbounds(x[j]))
        end
        return t
    end
    return symv_leftover_rows(Val(W), herm, a, x, t, jb, n, rv)
end
@noinline function symv_leftover_rows(::Val{W}, herm, a::ColumnAddress, x::AbstractVector,
                                      t, jb::Int, n::Int, rv::Int) where {W}
    p = n - W + 1
    lo = jb - p + 1
    cols = ntuple(@inline(c -> stored_lanes_load(Val(W), a, p, rv + c - 1, lo, W)), Val(W))
    rows = map(u -> hermitian_parts(herm, u), transposed_parts(Val(W), cols))
    return symv_rows_from(t, rows, x, p, jb)
end
# The steps of the rows p + l - 1 >= jb of a block of rows, in order.
@generated function symv_rows_from(t, rows::NTuple{W,Any}, x, p::Int, jb::Int) where {W}
    body = [:(p + $(l - 1) >= jb &&
              (t = symv_step(t, rows[$l], @inbounds(x[p + $(l - 1)])))) for l in 1:W]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end
@generated function symv_steps(t, rows::NTuple{W,Any}, x, jb::Int) where {W}
    body = [:(t = symv_step(t, rows[$l], @inbounds(x[jb + $(l - 1)]))) for l in 1:W]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return t
    end
end
@inline hermitian_parts(herm, u::Vec) = u
@inline hermitian_parts(herm, (re, im)::Tuple{V,V}) where {V<:Vec} =
    (re, is_herm(herm) ? -im : im)
@inline is_herm(h::Bool) = h
@inline is_herm(::Val{H}) where {H} = H
# One term `M[i, j] x[j]` on the accumulators of a vector of rows, by `fma` on
# components, as `fma_dot`.
@inline symv_step(t::Vec, col::Vec, xj::Real) = fma(col, typeof(t)(xj), t)
@inline function symv_step(t::Tuple{V,V}, col::Tuple{V,V}, xj::Complex) where {V<:Vec}
    return split_fma(Val(false), t[1], t[2], col[1], col[2], V(real(xj)), V(imag(xj)))
end
