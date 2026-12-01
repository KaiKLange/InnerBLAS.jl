# The kernel of `symv!` and `hemv!` with `Fast`: the products of the
# other triangle in vector lanes.
#
# The default kernel (src/level2/symv_vectorized.jl) gives each element the
# terms of its row of the dense matrix in column order, so the products of
# the stored column with `x` that the column's own element receives form a
# chain in row order, which it holds in lanes across columns by transposing
# blocks in registers. `FusedSymv{W,C}` takes the stored triangle by groups
# of `C` columns instead and, for each vector of `W` rows of the group, loads
# the `C` column vectors once for both of their uses: the update of the rows'
# accumulators, the columns in order as in the default, and one vector
# accumulator per column for the products with `x`, whose lanes are summed by
# `hsum` at the end of the column with the rows left after the vectors: by
# the last `W` rows of the range with the lanes of the rows before them kept
# as they are, or one row at a time when the range has fewer than `W` rows. The rows of the group take the operations of the default
# (`symv_upper_rest!`, `symv_lower_start`). For the upper triangle the lane
# sum is the start of the column's element; for the lower one it is added to
# the element after the terms of the columns before it and of the group.
# Every sum starts at `+0.0`, as in the default, so a zero result has the
# default's sign. Only the order of these sums differs from the default, so
# the bits depend on `W` and `C`.
#
# `Fast` selects it above the orders of `FAST_SYMV_DEFAULT_ORDERS`. It runs
# for a BLAS element type with unit-stride `A` and `x` when the
# accumulators have a place: `y` itself for `β == 0`, a unit-stride `y` and
# the compute type; or else the workspace; or else, without a workspace, a
# buffer on the stack for at most 64 KiB of accumulators (`SYMV_STACK_BYTES`)
# (`symv_fused_stack!`). Other calls take the default.

"""
    FusedSymv{W,C}()

The algorithm of `symv!` and `hemv!` that [`Fast`](@ref) selects for a BLAS
element type: groups of `C` columns of the stored triangle with vectors of
`W` lanes, each column vector loaded once for the update of the other
elements and for a vector accumulator of the products of the column with
`x` (src/level2/symv_fused.jl). Internal; the workspace query is that of
`Vectorized{W}`.
"""
struct FusedSymv{W,C} <: Algorithm
    function FusedSymv{W,C}() where {W,C}
        Vectorized{W,C}()
        return new{W,C}()
    end
end

function check_algorithm(kernel::Symbol, alg::FusedSymv, arrays::AbstractArray...)
    kernel in (:symv!, :hemv!) || throw_algorithm(kernel, alg)
    return check_vectorized(kernel, arrays...)
end

@inline loop_algorithm(::FusedSymv{W}) where {W} = Vectorized{W,1}()

"""
    SYMV_FUSED_COLUMNS = 2

Columns processed together by the fused Fast SYMV/HEMV route, using the
default GEMV vector width. Each stored column feeds both a row update and
its own dot product. Changing the group size changes the reduction order.
"""
const SYMV_FUSED_COLUMNS = 2

@inline fused_symv(::Vectorized{W}, ::Type) where {W} = FusedSymv{W,SYMV_FUSED_COLUMNS}()
@inline fused_symv(alg::Algorithm, ::Type) = alg

@inline function symv_kernel!(alg::FusedSymv{W,C}, lay::Layout, uplo::UpLo, herm::Val,
                              α::Number, A::AbstractMatrix, x::AbstractVector, β::Number,
                              y::AbstractVector, n::Int,
                              ws::Union{Workspace,Nothing}) where {W,C}
    S = compute_type(alg, A, x, y)
    ylay = layout(y)
    inplace = exact_zero(β) && ylay isa UnitStride && S === eltype(y)
    fused = layout(A) isa UnitStride && layout(x) isa UnitStride
    if fused && (inplace || ws !== nothing)
        symv_fused!(Val(W), Val(C), ylay, uplo isa Upper, herm, α, A, x, β, y, n, ws, S)
    elseif fused && is_blas_type(S) && n <= SYMV_STACK_BYTES[1] ÷ sizeof(S)
        symv_fused_stack!(Val(SYMV_STACK_BYTES[1] >> 3), Val(W), Val(C), ylay, uplo isa Upper,
                          herm, α, A, x, β, y, n, S)
    elseif fused && is_blas_type(S) && n <= SYMV_STACK_BYTES[2] ÷ sizeof(S)
        symv_fused_stack!(Val(SYMV_STACK_BYTES[2] >> 3), Val(W), Val(C), ylay, uplo isa Upper,
                          herm, α, A, x, β, y, n, S)
    elseif fused && is_blas_type(S) && n <= SYMV_STACK_BYTES[3] ÷ sizeof(S)
        symv_fused_stack!(Val(SYMV_STACK_BYTES[3] >> 3), Val(W), Val(C), ylay, uplo isa Upper,
                          herm, α, A, x, β, y, n, S)
    else
        symv_kernel!(default_gemv(S), lay, uplo, herm, α, A, x, β, y, n, ws)
    end
    return nothing
end

"""
    SYMV_STACK_BYTES = (1024, 8192, 65536)

The sizes of the buffers on the stack that hold the accumulators of the
fused `symv!` and `hemv!` of [`Fast`](@ref) for a call without a workspace
whose `y` cannot hold them (`β != 0`, a strided `y`): the smallest one that
holds the `n` elements. A call with more elements takes the default
algorithm. The buffer is zeroed at entry, which takes about 40 ns for 8192
bytes on a Xeon W-2145. The sums are those of the call with a workspace.
"""
const SYMV_STACK_BYTES = (1024, 8192, 65536)

# The fused product with the accumulators in a buffer of `N` words on the
# stack of this function, from its first 64-byte boundary.
@noinline function symv_fused_stack!(::Val{N}, ::Val{W}, ::Val{C}, ylay::Layout, upper::Bool,
                                     herm::Val, α::Number, A::AbstractMatrix,
                                     x::AbstractVector, β::Number, y::AbstractVector, n::Int,
                                     ::Type{S}) where {N,W,C,S}
    buffer = Ref{NTuple{N + 8,UInt64}}()
    GC.@preserve buffer begin
        p = Ptr{UInt8}(pointer_from_objref(buffer))
        acc = Contiguous{S}(Ptr{S}(p + aligned_offset(UInt(p), 64)))
        symv_fused!(Val(W), Val(C), ylay, upper, herm, α, A, x, β, y, n, acc, S)
    end
    return nothing
end

@inline fused_accumulators(::Type{S}, ws::Workspace) where {S} = workspace_address(S, ws)
@inline fused_accumulators(::Type{S}, acc::Contiguous{S}) where {S} = acc

@noinline function symv_fused!(::Val{W}, ::Val{C}, ylay::Layout, upper::Bool, herm::Val,
                               α::Number, A::AbstractMatrix, x::AbstractVector, β::Number,
                               y::AbstractVector, n::Int,
                               ws::Union{Workspace,Nothing,Contiguous},
                               ::Type{S}) where {W,C,S}
    check_vectorized(:symv!, A, x, y)
    check_vectorized_length(:symv!, n)
    alay = UnitStride()
    GC.@preserve A x y ws begin
        a = GemvMatrix(alay, matrix_address(alay, A))
        xa = address(alay, x)
        ya = address(ylay, y)
        inplace = exact_zero(β) && ylay isa UnitStride && S === eltype(y)
        # Reusing y is legal only for beta zero; otherwise its old values
        # must survive until the final alpha/beta combination.
        acc = inplace ? ya : fused_accumulators(S, ws)
        foreach_vector(@inline((v, i) -> fill_step!(alay, v, zero(S), acc, i)),
                       Vectorized{W,1}(), n)
        fused_groups!(Val(W), Val(C), upper, herm, S, a, xa, acc, n, 1)
        if inplace
            foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, ya, false, ya, i)),
                           Vectorized{W,1}(), n)
        elseif ylay isa UnitStride
            foreach_vector(@inline((v, i) -> gemv_store_step!(ylay, v, α, acc, β, ya, i)),
                           Vectorized{W,1}(), n)
        else
            @inbounds for i in 1:n
                y[i] = finish(α, β, acc[i], ElementLoad(y, i))
            end
        end
    end
    return nothing
end

# Groups of C columns from column j, then of C ÷ 2, and so on to single
# columns.
@inline function fused_groups!(::Val{W}, ::Val{C}, upper::Bool, herm::Val, ::Type{S},
                               A::GemvMatrix, x, acc, n::Int, j::Int) where {W,C,S}
    while j + C - 1 <= n
        if upper
            sums = fused_rows(Val(W), Val(C), herm, S, A, x, acc, 1, j - 1, j, zero(S))
            symv_upper_rest!(herm, S, A, x, acc, sums, j)
        else
            last = j + C - 1
            sums = symv_lower_start(Val(C), herm, S, A, x, acc, j)
            if last < n
                tails = fused_rows(Val(W), Val(C), herm, S, A, x, acc, last + 1, n, j,
                                   zero(S))
                sums = map(+, sums, tails)
            end
            @inbounds for c in 1:C
                acc[j + c - 1] = sums[c]
            end
        end
        j += C
    end
    C > 1 && fused_groups!(Val(W), Val(C ÷ 2), upper, herm, S, A, x, acc, n, j)
    return nothing
end

# Rows r0, ..., r1 of the C columns from j: the updates of these rows of
# `acc` by the columns in order, and the sums of the products of each column
# with `x`, conjugated for `hemv!`, in the lanes of one vector per column
# from `z`, the lane sums added to the sum of the rows left, which starts at
# `z` too.
@inline function fused_rows(::Val{W}, ::Val{C}, herm::Val, ::Type{S},
                            A::GemvMatrix{UnitStride,ColumnAddress{S}}, x, acc, r0::Int,
                            r1::Int, j::Int, z::S) where {W,C,S<:Real}
    V = Vec{W,S}
    a = A.data
    lay = UnitStride()
    xs = ntuple(@inline(c -> V(@inbounds(x[j + c - 1]))), Val(C))
    d = ntuple(_ -> V(z), Val(C))
    i = r0
    @inbounds while i + W - 1 <= r1
        cols = fused_columns(V, a, i, j, Val(C))
        vput!(lay, acc, i, column_update(vget(lay, V, acc, i), cols, xs))
        d = fused_dots(d, cols, vget(lay, V, x, i))
        i += W
    end
    if i <= r1 && r1 - r0 + 1 >= W
        r = r1 - W + 1
        keep = !head_lanes(Val(W), i - r)
        cols = fused_columns(V, a, r, j, Val(C))
        yv = vget(lay, V, acc, r)
        vput!(lay, acc, r, vifelse(keep, column_update(yv, cols, xs), yv))
        d = fused_dots(keep, d, cols, vget(lay, V, x, r))
        i = r1 + 1
    end
    tails = ntuple(_ -> z, Val(C))
    @inbounds while i <= r1
        tails = fused_tail!(herm, S, a, x, acc, tails, i, j)
        i += 1
    end
    return map(+, map(hsum, d), tails)
end
@inline function fused_rows(::Val{W}, ::Val{C}, herm::Val, ::Type{S},
                            A::GemvMatrix{UnitStride,ColumnAddress{S}}, x, acc, r0::Int,
                            r1::Int, j::Int, z::S) where {W,C,S<:Complex}
    R = real(S)
    V = Vec{W,R}
    a = A.data
    lay = UnitStride()
    xs = ntuple(@inline(c -> fused_broadcast(V, @inbounds(x[j + c - 1]))), Val(C))
    dr = ntuple(_ -> V(real(z)), Val(C))
    di = ntuple(_ -> V(imag(z)), Val(C))
    i = r0
    @inbounds while i + W - 1 <= r1
        cols = fused_column_parts(V, a, i, j, Val(C))
        yr, yi = sget(lay, V, acc, i)
        yr, yi = column_update_parts(yr, yi, cols, xs)
        sput!(lay, acc, i, yr, yi)
        xr, xi = sget(lay, V, x, i)
        dr, di = fused_dots(Val(herm === Val(true)), dr, di, cols, xr, xi)
        i += W
    end
    if i <= r1 && r1 - r0 + 1 >= W
        r = r1 - W + 1
        keep = !head_lanes(Val(W), i - r)
        cols = fused_column_parts(V, a, r, j, Val(C))
        yr, yi = sget(lay, V, acc, r)
        ur, ui = column_update_parts(yr, yi, cols, xs)
        sput!(lay, acc, r, vifelse(keep, ur, yr), vifelse(keep, ui, yi))
        xr, xi = sget(lay, V, x, r)
        nr, ni = fused_dots(Val(herm === Val(true)), dr, di, cols, xr, xi)
        dr = map((u, v) -> vifelse(keep, u, v), nr, dr)
        di = map((u, v) -> vifelse(keep, u, v), ni, di)
        i = r1 + 1
    end
    tails = ntuple(_ -> z, Val(C))
    @inbounds while i <= r1
        tails = fused_tail!(herm, S, a, x, acc, tails, i, j)
        i += 1
    end
    return map(+, complex_sums(dr, di), tails)
end

# The rows i, ..., i + W - 1 of the C columns from j, as vectors and as pairs
# of vectors of parts; functions of their own, since a closure over the
# loop's i would box it.
@inline fused_columns(::Type{V}, a::ColumnAddress, i::Int, j::Int, ::Val{C}) where {V,C} =
    ntuple(@inline(c -> aget(UnitStride(), V, a, i, j + c - 1)), Val(C))
@inline fused_column_parts(::Type{V}, a::ColumnAddress, i::Int, j::Int,
                           ::Val{C}) where {V,C} =
    ntuple(@inline(c -> asget(UnitStride(), V, a, i, j + c - 1)), Val(C))
@inline fused_broadcast(::Type{V}, xj::Complex) where {V} = (V(real(xj)), V(imag(xj)))

@inline fused_dots(d::NTuple{C,V}, cols::NTuple{C,V}, xv::V) where {C,V<:Vec} =
    ntuple(@inline(c -> fma(cols[c], xv, d[c])), Val(C))
# The same for the lanes `keep`; the others keep their sums, so that no
# product of the rows before them enters twice.
@inline fused_dots(keep::Vec{W,Bool}, d::NTuple{C,V}, cols::NTuple{C,V},
                   xv::V) where {W,C,V<:Vec{W}} =
    ntuple(@inline(c -> vifelse(keep, fma(cols[c], xv, d[c]), d[c])), Val(C))
@inline function fused_dots(conj_a::Val, dr::NTuple{C,V}, di::NTuple{C,V},
                            cols::NTuple{C,Tuple{V,V}}, xr::V, xi::V) where {C,V<:Vec}
    pairs = ntuple(@inline(c -> split_fma(conj_a, dr[c], di[c], cols[c][1], cols[c][2],
                                          xr, xi)), Val(C))
    return map(first, pairs), map(last, pairs)
end
# A vector of rows of acc as parts plus the columns times the broadcasts,
# the columns in order, by the operations of `fma_dot`.
@inline function column_update_parts(yr::V, yi::V, cols::NTuple{C,Tuple{V,V}},
                                     xs::NTuple{C,Tuple{V,V}}) where {C,V<:Vec}
    for c in 1:C
        yr, yi = split_fma(Val(false), yr, yi, cols[c][1], cols[c][2], xs[c][1], xs[c][2])
    end
    return yr, yi
end

# Row i of the C columns from j, one element at a time: the update of
# acc[i] by the columns in order and the term of each column's sum.
@inline function fused_tail!(herm::Val, ::Type{S}, a::ColumnAddress, x, acc,
                             tails::NTuple{C,S}, i::Int, j::Int) where {S,C}
    xi = @inbounds(x[i])
    yi = @inbounds(acc[i])
    for c in 1:C
        yi = fma_dot(yi, @inbounds(a[i, j + c - 1]), @inbounds(x[j + c - 1]))
    end
    @inbounds acc[i] = yi
    return ntuple(@inline(c -> fma_dot(tails[c],
                                       hermitian_conj(herm, @inbounds(a[i, j + c - 1])), xi)),
                  Val(C))
end
