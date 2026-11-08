# The Vectorized `trsv!` and `trmv!` (doc/design.md, section 5).
#
# For `op(A) = A`, the column forms at every size: groups of `U` columns in
# the order of the terms. `trsv!` solves the elements of the group, one after
# the other, and subtracts their columns from the later elements of `x`, each
# vector of `x` by the `U` columns in order; `trmv!` adds the columns of the
# group to the elements before it (upper) or after it (lower), each vector by
# the columns in order, and then computes the elements of the group from the
# values of `x` that they read. Each element receives its terms in the order of
# the reference kernel. The columns are read as streams, which the hardware
# prefetcher can follow.
#
# For `op(A)` transposed, blocks of one vector of `W` elements
# (`TRANSPOSED_VECTORS`), with the tiles of `trsm!` for one column, which
# read and store a strided `x` one element at a time. `trsv!`
# is the unpacked driver of `trsm!` on the left for one column
# (`trsm_left!`): the operations of each element are those of the reference
# kernel, and so are its bits. Below the orders of `TRSV_REFERENCE_ORDERS`
# the loop of the reference kernel runs instead.
#
# `trmv!` with `op(A)` transposed: each element is the inner product of the
# off-diagonal part of its column of `A`, conjugated for 'C', with the part of
# `x` that it meets, by `W` lanes from the first row of the part, the lanes
# summed by the tree of `hsum` and the elements after the last full vector
# added one at a time from zero to that sum, as the vectorized `gemv!` computes
# an element of its 'T' form; the term of the diagonal is then added by
# `fma_dot`. These are not the operations of the reference kernel, which adds
# the terms one at a time: elements one after the other in this order run as
# independent dot products along the contiguous columns of `A`, where the
# order of the reference kernel needs the columns transposed in registers.
# Groups of `U` elements share nothing but the loop; each group computes all
# its elements before it stores them, so every element reads `x` as it was,
# from the first group for an upper and from the last for a lower triangular
# `op(A)`.
#
# The compute element type `S` of the column and dot forms is the type that
# the algorithm gives (`compute_type`), the element type for every default
# call: the loads convert the lanes to it and the stores back, each element
# read one at a time is converted (`widen_to`), and a solved unknown is
# rounded to the element type of `x` before the later unknowns use it, as
# the reference kernel reads it back from `x`.

function trsv_kernel!(alg::Vectorized{W,U}, lay::Layout, flags::TrsmFlags, fa::OpFlag,
                      A::AbstractMatrix{T}, x::AbstractVector, n::Int) where {W,U,T}
    check_vectorized(:trsv!, A, x)
    check_vectorized_length(:trsv!, n)
    if T <: BlasFloat && fa isa NoTrans && strided_vector_of(lay, A, x)
        # The column form loads A by vectors and x by its own layout.
        S = compute_type(alg, A, x)
        if strided_groups(lay, Val(U), n)
            GC.@preserve A x trsv_columns!(Val(W), Val(STRIDED_GROUP_COLUMNS), S,
                                           flags.forward, flags.unit, ColumnAddress(A),
                                           vector_address(lay, x), n, eltype(x))
        else
            GC.@preserve A x trsv_columns!(Val(W), Val(U), S, flags.forward, flags.unit,
                                           ColumnAddress(A), vector_address(lay, x), n,
                                           eltype(x))
        end
    elseif T <: BlasFloat && strided_vector_of(lay, A, x) &&
           n >= trsv_reference_order(T, Val(W), flags.forward)
        # Blocks of one vector: see `TRANSPOSED_VECTORS`. A strided x is read
        # and stored one element at a time. Smaller orders take the loop of
        # the reference kernel, which has the same operations
        # (`TRSV_REFERENCE_ORDERS`).
        GC.@preserve A x trsm_left!(Val(W), Val(TRANSPOSED_VECTORS), Val(1), Val(1),
                                    flags.forward, tile_product(T, fa, NoTrans(), Val(false)),
                                    flags.unit, fa, tile_scalar(T, one(real(T))),
                                    first_address(A), stride(A, 2), first_address(x), n, n, 1,
                                    Nothing, row_stride(lay, x))
    else
        trsv_kernel!(Reference(), lay, flags, fa, A, x, n)
    end
    return nothing
end

function trmv_kernel!(alg::Vectorized{W,U}, lay::Layout, lower::Bool, unit::Bool,
                      fa::OpFlag, A::AbstractMatrix{T}, x::AbstractVector,
                      n::Int) where {W,U,T}
    check_vectorized(:trmv!, A, x)
    check_vectorized_length(:trmv!, n)
    S = compute_type(alg, A, x)
    if fa isa NoTrans
        # The column form loads A by vectors and x by its own layout.
        if strided_vector_of(lay, A, x) && strided_groups(lay, Val(U), n)
            GC.@preserve A x trmv_columns!(Val(W), Val(STRIDED_GROUP_COLUMNS), S, lower,
                                           unit, ColumnAddress(A), vector_address(lay, x),
                                           n)
        elseif strided_vector_of(lay, A, x)
            GC.@preserve A x trmv_columns!(Val(W), Val(U), S, lower, unit, ColumnAddress(A),
                                           vector_address(lay, x), n)
        else
            trmv_kernel!(Reference(), lay, lower, unit, fa, A, x, n)
        end
    elseif strided_vector_of(lay, A, x)
        # The inner products load A by vectors and x by its own layout.
        GC.@preserve A x trmv_dots!(Val(W), Val(U), UnitStride(), S, lower, unit, fa,
                                    ColumnAddress(A), vector_address(lay, x), n)
    else
        # Every other layout: the inner products load other layouts one
        # element at a time into the same vectors, as gemv! does.
        GC.@preserve A x trmv_dots!(Val(W), Val(U), lay, S, lower, unit, fa,
                                    matrix_address(lay, A), address(lay, x), n)
    end
    return nothing
end

# An aligned workspace copy lets the column forms, and transposed TRMV,
# reuse a strided x through contiguous loads. Copy back only after the full
# in-place operation, preserving the call's arithmetic and aliasing rules.
# Transposed TRSV already reads x once per block and does not copy it.
# `TRIANGULAR_COPY_ORDER` limits the setup cost for small problems.
const TRIANGULAR_COPY_ORDER = 32
@inline copies_vector(f, alg::Algorithm, fa::OpFlag, A::AbstractMatrix,
                      x::AbstractVector, n::Int) = false
@inline copies_vector(f, alg::Vectorized, fa::OpFlag, A::StridedMatrix{T},
                      x::StridedVector{T}, n::Int) where {T<:BlasFloat} =
    n >= TRIANGULAR_COPY_ORDER && (f === trmv! || fa isa NoTrans) &&
    storage_layout(A) isa UnitStride && storage_layout(x) isa NonUnitStride

@noinline function triangular_copied!(f::Union{typeof(trsv!),typeof(trmv!)},
                                      alg::Vectorized{W,U}, lower::Bool, unit::Bool,
                                      fa::OpFlag, A::AbstractMatrix{T}, x::AbstractVector{T},
                                      n::Int, ws::Workspace) where {W,U,T}
    kernel = f === trsv! ? :trsv! : :trmv!
    check_vectorized(kernel, A, x)
    check_vectorized_length(kernel, n)
    GC.@preserve A x ws begin
        xs = Strided(x)
        xc = workspace_vector(T, ws, 0, n)
        copy_elements!(xc, xs, n)
        a = ColumnAddress(A)
        if f === trsv!
            trsv_columns!(Val(W), Val(U), T, lower, unit, a, xc, n, T)
        elseif fa isa NoTrans
            trmv_columns!(Val(W), Val(U), T, lower, unit, a, xc, n)
        else
            trmv_dots!(Val(W), Val(U), UnitStride(), T, lower, unit, fa, a, xc, n)
        end
        copy_elements!(xs, xc, n)
    end
    return nothing
end
# Vector `k` (from 0) of n elements of T in the workspace, each at a 64-byte
# boundary and the first at the first one; the caller preserves `ws`.
@inline function workspace_vector(::Type{T}, ws::Workspace, k::Int, n::Int) where {T}
    offset = aligned_offset(UInt(pointer(ws, firstindex(ws))), 64) +
             k * cld(n * sizeof(T), 64) * 64
    return Contiguous{T}(Ptr{T}(pointer(ws, firstindex(ws) + offset)))
end
# The n elements of a strided vector into a contiguous one and back, by
# real components with unordered atomic accesses to the strided side, which
# the compiler does not combine into hardware gathers or scatters.
@inline function copy_elements!(dst::Contiguous{T}, src::Strided{T}, n::Int) where {T}
    F, k = real(T), sizeof(T) ÷ sizeof(real(T))
    d, s = Ptr{F}(dst.p), Ptr{F}(src.p)
    for i in 0:(n - 1), c in 1:k
        unsafe_store!(d, unsafe_load(s + (i * src.s * k + c - 1) * sizeof(F), :unordered),
                      i * k + c)
    end
    return nothing
end
@inline function copy_elements!(dst::Strided{T}, src::Contiguous{T}, n::Int) where {T}
    F, k = real(T), sizeof(T) ÷ sizeof(real(T))
    d, s = Ptr{F}(dst.p), Ptr{F}(src.p)
    for i in 0:(n - 1), c in 1:k
        unsafe_store!(d + (i * dst.s * k + c - 1) * sizeof(F), unsafe_load(s, i * k + c),
                      :unordered)
    end
    return nothing
end

# Whether `A` has unit stride and `x` is strided, given their common layout:
# the column forms and the inner products then load `A` by vectors and `x` by
# its own layout (`vector_address`), unit-stride or strided.
@inline strided_vector_of(::UnitStride, A::AbstractMatrix, x::AbstractVector) = true
@inline strided_vector_of(::Layout, A::AbstractMatrix, x::AbstractVector) =
    storage_layout(A) isa UnitStride && storage_layout(x) isa NonUnitStride
# Use larger column groups for a strided x to amortize scalar loads and
# stores across more updates. Terms still enter each element in the same
# order, so changing the group size preserves the result bits.
const STRIDED_GROUP_COLUMNS = 8
const STRIDED_GROUP_ORDER = 40
@inline strided_groups(::UnitStride, ::Val{U}, n::Int) where {U} = false
@inline strided_groups(::Layout, ::Val{U}, n::Int) where {U} =
    U < STRIDED_GROUP_COLUMNS && n >= STRIDED_GROUP_ORDER
# The stride of `x` for the tiles of `trsm!`: `nothing` for unit stride.
@inline row_stride(::UnitStride, x::AbstractVector) = nothing
@inline row_stride(::Layout, x::AbstractVector) = stride(x, 1)
@inline vector_address(::UnitStride, x::AbstractVector) = Contiguous(x)
@inline vector_address(::Layout, x::AbstractVector) = Strided(x)

"""
    TRANSPOSED_VECTORS = 1

The vectors per block of `trsv!` with `op(A)` transposed, for every
`Vectorized{W,U}`: a block reads `W` steps of each of its rows of `op(A)`, of
its columns of `A`, as one stream per column. One vector per block bounds
the number of simultaneous streams and register-transpose work. Block size
changes speed only.
"""
const TRANSPOSED_VECTORS = 1

"""
    TRSV_REFERENCE_ORDERS

The orders below which the vectorized `trsv!` with `op(A)` transposed, for
one BLAS element type, solves by the loop of the reference kernel instead of
by the blocks of `TRANSPOSED_VECTORS`. Both have the operations of the
reference kernel, so the order changes speed only. Below these orders the
fixed cost of the blocks and their register transposes exceed the cost of
the scalar chains. The crossover depends on whether the type is real or
complex, on the lanes `W` of the algorithm, `wide` for 16 or more and
`narrow` for fewer, and on the direction of the substitution, `forward` for
a lower triangular `op(A)`; it hardly depends on the precision. The values
are the crossovers measured on AVX-512 (Xeon W-2145); Float32 and
ComplexF32 with eight lanes are the narrow vectors of `Fast`
(`FAST_NARROW_ORDERS`). They also apply to the one right-hand side of
`trsm!` on the left and to the diagonal blocks of the `Fast` transposed
solve, which call this kernel.
"""
const TRSV_REFERENCE_ORDERS = (real=(wide=(forward=40, backward=40),
                                     narrow=(forward=32, backward=32)),
                               complex=(wide=(forward=24, backward=20),
                                        narrow=(forward=16, backward=14)))
@inline function trsv_reference_order(::Type{T}, ::Val{W}, forward::Bool) where {T,W}
    kind = T <: Complex ? TRSV_REFERENCE_ORDERS.complex : TRSV_REFERENCE_ORDERS.real
    orders = W >= 16 ? kind.wide : kind.narrow
    return forward ? orders.forward : orders.backward
end

# The column form of trsv! for op(A) = A: groups of C columns in the order of
# the substitution, then single columns. Each unknown is rounded to the type
# X, the element type of the vector of the caller, which is that of x except
# for a copy of x in the compute type. `form` states the complex products,
# with the elements of A as the vector operand and those of x as the
# broadcast operand: `trsv!` takes the plain form, and the row of `trsm!` on
# the right, whose products have the unknown as the first factor, takes the
# swapped form, conjugated for `op(A) = Aᴴ`.
@inline function trsv_columns!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool, unit::Bool,
                               a::ColumnAddress{T}, x, n::Int, ::Type{X},
                               form::TileProduct=TileProduct{false,false,false}()) where {W,C,
                                                                                         S,T,X}
    s = 1
    while s + C - 1 <= n
        trsv_columns_group!(Val(W), Val(C), S, forward, unit, a, x, n, s, X, form)
        s += C
    end
    while s <= n
        trsv_columns_group!(Val(W), Val(1), S, forward, unit, a, x, n, s, X, form)
        s += 1
    end
    return nothing
end

# The group of the C columns at positions s, ..., s + C - 1 of the order of the
# substitution: its elements solved one after the other, each with the terms
# of the elements of the group before it, then its columns subtracted from the
# elements after it, by vectors.
@inline function trsv_columns_group!(::Val{W}, ::Val{C}, ::Type{S}, forward::Bool,
                                     unit::Bool, a::ColumnAddress{T}, x, n::Int, s::Int,
                                     ::Type{X}, form::TileProduct) where {W,C,S,T,X}
    F = real(S)
    cols = ntuple(@inline(q -> forward ? s + q - 1 : n - s - q + 2), Val(C))
    # Each unknown is rounded to X and stored, and the later unknowns and the
    # update use the rounded value.
    solved = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = widen_to(F, @inbounds x[c])
        for r in 1:(q - 1)
            t = form_dot(form, t, -widen_to(F, a[c, cols[r]]), @inbounds(x[cols[r]]))
        end
        u = unit ? t : divide(t, vector_conj(form, widen_to(F, a[c, c])))
        v = convert(X, store_value(X, u))
        @inbounds x[c] = v
        return widen_to(F, v)
    end
    # The elements after the group: those below it, or above it backward. The
    # products of the negated elements of the group are those of the
    # negated columns.
    first, last = forward ? (cols[C] + 1, n) : (1, cols[C] - 1)
    columns_update!(Val(W), a, map(-, solved), cols, x, first, last, form)
    return nothing
end

# Untransposed TRMV visits column groups in the direction that preserves
# unread x values: increasing for upper, decreasing for lower triangles.
# At `TRMV_OVERLAP_LANES` or more, a remainder of at least W ÷ 2 elements
# uses one overlapping vector instead of a scalar tail.
const TRMV_OVERLAP_LANES = 16
@inline function trmv_columns!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                               a::ColumnAddress{T}, x, n::Int) where {W,C,S,T}
    s = 1
    while s + C - 1 <= n
        trmv_columns_group!(Val(W), Val(C), S, lower, unit, a, x, n, s)
        s += C
    end
    while s <= n
        trmv_columns_group!(Val(W), Val(1), S, lower, unit, a, x, n, s)
        s += 1
    end
    return nothing
end

# The group at positions s, ..., s + C - 1: its columns added, from the
# diagonal outward, to the elements before it (upper) or after it (lower),
# which have their terms from the diagonal up to it; then the elements of the
# group from the values of x they read, from zero.
@inline function trmv_columns_group!(::Val{W}, ::Val{C}, ::Type{S}, lower::Bool, unit::Bool,
                                     a::ColumnAddress{T}, x, n::Int, s::Int) where {W,C,S,T}
    F = real(S)
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    xs = ntuple(@inline(q -> widen_to(F, @inbounds(x[cols[q]]))), Val(C))
    first, last = lower ? (cols[1] + 1, n) : (1, cols[1] - 1)
    columns_update!(Val(W), a, xs, cols, x, first, last, TileProduct{false,false,false}(),
                    Val(W >= TRMV_OVERLAP_LANES))
    ys = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        t = fma_dot(zero(S), unit ? one(F) : widen_to(F, a[c, c]), xs[q])
        for r in (q + 1):C
            t = fma_dot(t, widen_to(F, a[c, cols[r]]), xs[r])
        end
        return t
    end
    for q in 1:C
        @inbounds x[cols[q]] = ys[q]
    end
    return nothing
end

# Rows first, ..., last of x plus the columns cols of A times xs, each element
# by the columns in their order, by vectors of W elements, then the elements
# left one at a time. The elements of `xs` have the compute type, which sets
# the vectors. `form` states the complex products, with the columns of A as
# the vector operand; a real product ignores it. With `overlap` and a
# unit-stride `x`, W ÷ 2 or more elements left after at least one vector take
# the last W rows instead, as a vector that overlaps the one before, and store
# only the lanes of the elements left, with the operations of each element
# unchanged.
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Real},
                                 xs::Tuple{S,Vararg{S}}, cols::NTuple{C,Int}, x, first::Int,
                                 last::Int, ::TileProduct,
                                 overlap::Val=Val(false)) where {W,C,S<:Real}
    V = Vec{W,S}
    lay, xl = UnitStride(), address_layout(x)
    bs = map(V, xs)
    i = first
    @inbounds while i + W - 1 <= last
        yput!(xl, x, i, columns_step(lay, a, i, cols, bs, vget(xl, V, x, i)))
        i += W
    end
    @inbounds if overlap === Val(true) && xl isa UnitStride &&
                 first < i <= last - (W ÷ 2 - 1)
        r = last - W + 1
        keep = !head_lanes(Val(W), i - r)
        old = vget(xl, V, x, r)
        yput!(xl, x, r, vifelse(keep, columns_step(lay, a, r, cols, bs, old), old))
        return nothing
    end
    @inbounds while i <= last
        t = widen_to(S, x[i])
        for q in 1:C
            t = fma_dot(t, widen_to(S, a[i, cols[q]]), xs[q])
        end
        x[i] = t
        i += 1
    end
    return nothing
end
@inline function columns_update!(::Val{W}, a::ColumnAddress{<:Complex},
                                 xs::Tuple{Complex{F},Vararg{Complex{F}}}, cols::NTuple{C,Int},
                                 x, first::Int, last::Int, form::TileProduct,
                                 overlap::Val=Val(false)) where {W,C,F}
    V = Vec{W,F}
    lay, xl = UnitStride(), address_layout(x)
    brs = map(z -> V(real(z)), xs)
    bis = map(z -> V(imag(z)), xs)
    i = first
    @inbounds while i + W - 1 <= last
        ysput!(xl, x, i,
               columns_step(lay, form, a, i, cols, brs, bis, sget(xl, V, x, i)...)...)
        i += W
    end
    @inbounds if overlap === Val(true) && xl isa UnitStride &&
                 first < i <= last - (W ÷ 2 - 1)
        r = last - W + 1
        keep = !head_lanes(Val(W), i - r)
        oldr, oldi = sget(xl, V, x, r)
        newr, newi = columns_step(lay, form, a, r, cols, brs, bis, oldr, oldi)
        ysput!(xl, x, r, vifelse(keep, newr, oldr), vifelse(keep, newi, oldi))
        return nothing
    end
    @inbounds while i <= last
        t = widen_to(F, x[i])
        for q in 1:C
            t = form_dot(form, t, widen_to(F, a[i, cols[q]]), xs[q])
        end
        x[i] = t
        i += 1
    end
    return nothing
end

# A vector of x at row i plus the columns cols of A at row i times the
# broadcasts bs, by the columns in their order, as straight-line code: with a
# loop over the columns the column indices and broadcasts stay in memory and
# the vector is stored after each column.
@generated function columns_step(lay::UnitStride, a::ColumnAddress, i::Int,
                                 cols::NTuple{C,Int}, bs::NTuple{C,V}, v::V) where {C,V<:Vec}
    body = [:(v = fma(aget(lay, V, a, i, cols[$q]), bs[$q], v)) for q in 1:C]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return v
    end
end
@generated function columns_step(lay::UnitStride, form::TileProduct, a::ColumnAddress,
                                 i::Int, cols::NTuple{C,Int}, brs::NTuple{C,V},
                                 bis::NTuple{C,V}, vr::V, vi::V) where {C,V<:Vec}
    body = [:((ar, ai) = asget(lay, V, a, i, cols[$q]);
              (vr, vi) = tile_fma(form, vr, vi, ar, ai, brs[$q], bis[$q]))
            for q in 1:C]
    return quote
        $(Expr(:meta, :inline))
        $(body...)
        return (vr, vi)
    end
end

# The transposed forms of trmv!: groups of C elements, from the first for an
# upper and from the last for a lower triangular op(A), then single elements.
# With `heads = Val(true)`, which only `Fast` takes (`Peeled`), the part of
# each column of at least W rows first takes a head of the rows before its
# first row at a multiple of 64 bytes (`trmv_dot_heads`).
@inline function trmv_dots!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, lower::Bool,
                            unit::Bool, fa::OpFlag, a, x, n::Int,
                            heads::Val=Val(false)) where {W,C,S}
    s = 1
    while s + C - 1 <= n
        trmv_dot_group!(Val(W), Val(C), lay, S, lower, unit, fa, a, x, n, s, heads)
        s += C
    end
    while s <= n
        trmv_dot_group!(Val(W), Val(1), lay, S, lower, unit, fa, a, x, n, s, heads)
        s += 1
    end
    return nothing
end

# The elements at positions s, ..., s + C - 1, computed from the values of x
# they read, then stored. Element c reads rows c + 1, ..., n of column c of A
# for an upper and rows 1, ..., c - 1 for a lower triangular op(A).
@inline function trmv_dot_group!(::Val{W}, ::Val{C}, lay::Layout, ::Type{S}, lower::Bool,
                                 unit::Bool, fa::OpFlag, a, x, n::Int, s::Int,
                                 heads::Val) where {W,C,S}
    cols = ntuple(@inline(q -> lower ? n - s - q + 2 : s + q - 1), Val(C))
    firsts = map(c -> lower ? 1 : c + 1, cols)
    lengths = map(c -> lower ? c - 1 : n - c, cols)
    sums = if heads isa Val{false}
        trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths, S)
    elseif lower
        # The parts all start at row 1, whose columns share one offset within
        # a cache line: one head for all of them, and none for a group with
        # a part shorter than a vector, where the loops keep the first rows
        # common to all parts.
        h = minimum(lengths) >= W ? first_row_head(a, cols[1]) : 0
        h == 0 ? trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths, S) :
            trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths, S, map(_ -> h, cols))
    else
        trmv_dot_sums(Val(W), lay, fa, a, x, cols, firsts, lengths, S,
                      trmv_dot_heads(Val(W), a, cols, firsts, lengths))
    end
    return trmv_dot_store!(fa, unit, a, x, cols, sums)
end
@inline first_row_head(a::ColumnAddress{T}, c::Int) where {T} = peel_count(T, pointer(a, 1, c))
# The heads of the parts of the columns: the rows before the first row of the
# part at a multiple of 64 bytes, for a part of at least W rows, whose first
# vector lies within the part, and 0 for a shorter part.
@inline trmv_dot_heads(::Val{W}, a::ColumnAddress{T}, cols::Tuple, firsts::Tuple,
                       lengths::Tuple) where {W,T} =
    map((c, f, m) -> m >= W ? peel_count(T, pointer(a, f, c)) : 0, cols, firsts, lengths)
# The sums have the compute type, which sets the type of the elements.
@inline function trmv_dot_store!(fa::OpFlag, unit::Bool, a, x, cols::Tuple, sums::Tuple)
    C = length(cols)
    F = real(eltype(sums))
    ys = ntuple(Val(C)) do q
        @inline
        c = cols[q]
        d = unit ? one(F) : op_conj(fa, widen_to(F, a[c, c]))
        return fma_dot(sums[q], d, widen_to(F, @inbounds(x[c])))
    end
    for q in 1:C
        @inbounds x[cols[q]] = ys[q]
    end
    return nothing
end

# The inner products of the parts of columns cols of A that start at rows
# firsts and have the given lengths with the same parts of x: by vectors of W
# lanes from the first row of each part, the vectors that all parts hold in
# one loop with one accumulator each, then the rest of each part's vectors,
# the lanes summed by `hsum`, and the elements after the last full vector of
# each part added one at a time from zero to that sum. The last argument is
# the compute type.
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T}) where {W,T<:Real}
    V = Vec{W,T}
    return trmv_dot_loops(Val(W), lay, a, x, cols, firsts, lengths,
                          ntuple(_ -> zero(V), Val(length(cols))))
end
# With the heads of the parts: the products of the rows of each head, the
# first vector of the part with the other lanes zero in both operands, in its
# accumulator, and then the loops from the row after the head.
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{T},
                               heads::Tuple) where {W,T<:Real}
    V = Vec{W,T}
    accs = ntuple(@inline(q -> begin
                              f, h = firsts[q], heads[q]
                              h == 0 && return zero(V)
                              keep = head_lanes(Val(W), h)
                              ap = vifelse(keep, aget(lay, V, a, f, cols[q]), zero(V))
                              xp = vifelse(keep, vget(address_layout(x), V, x, f), zero(V))
                              return fma(ap, xp, zero(V))
                          end), Val(length(cols)))
    return trmv_dot_loops(Val(W), lay, a, x, cols, map(+, firsts, heads),
                          map(-, lengths, heads), accs)
end
@inline function trmv_dot_loops(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                                lengths::Tuple,
                                accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T<:Real}
    vectors = map(m -> m ÷ W, lengths)
    k = 0
    @inbounds while k < minimum(vectors)
        accs = dot_vectors_step(Val(W), lay, a, x, cols, firsts, k, accs)
        k += 1
    end
    return dot_finish(Val(W), lay, a, x, cols, firsts, lengths, vectors, k, accs)
end
# The vectors of each part from k on, the lane sums and the elements left. A
# function of its own: a closure over the accumulators, which the loop above
# reassigns, would box them.
@inline function dot_finish(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                            lengths::Tuple, vectors::Tuple, k::Int,
                            accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T<:Real}
    sums = dot_lane_sums(Val(W), lay, a, x, cols, firsts, vectors, k, accs)
    return ntuple(Val(length(cols))) do q
        @inline
        c, f = cols[q], firsts[q]
        t = zero(T)
        @inbounds for i in (f + vectors[q] * W):(f + lengths[q] - 1)
            t = fma(widen_to(T, a[i, c]), widen_to(T, x[i]), t)
        end
        return sums[q] + t
    end
end
# The vectors of each part from k on and the lane sums.
@inline function dot_lane_sums(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                               vectors::Tuple, k::Int,
                               accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,T<:Real}
    V = Vec{W,T}
    return ntuple(Val(length(cols))) do q
        @inline
        acc = accs[q]
        c, f = cols[q], firsts[q]
        @inbounds for kk in k:(vectors[q] - 1)
            i = f + kk * W
            acc = fma(aget(lay, V, a, i, c), vget(address_layout(x), V, x, i), acc)
        end
        return hsum(acc)
    end
end
@inline function dot_vectors_step(::Val{W}, lay::Layout, a, x, cols::Tuple, firsts::Tuple,
                                  k::Int, accs::Tuple{Vec{W,T},Vararg{Vec{W,T}}}) where {W,
                                                                                         T<:Real}
    V = Vec{W,T}
    C = length(cols)
    return ntuple(@inline(q -> begin
                              i = firsts[q] + k * W
                              fma(aget(lay, V, a, i, cols[q]), vget(address_layout(x), V, x, i), accs[q])
                          end), Val(C))
end
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple,
                               ::Type{Complex{F}}) where {W,F}
    V = Vec{W,F}
    C = length(cols)
    return trmv_dot_loops(Val(W), lay, fa, a, x, cols, firsts, lengths,
                          ntuple(_ -> zero(V), Val(C)), ntuple(_ -> zero(V), Val(C)))
end
@inline function trmv_dot_sums(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                               firsts::Tuple, lengths::Tuple, ::Type{Complex{F}},
                               heads::Tuple) where {W,F}
    V = Vec{W,F}
    conj_a = Val(fa isa ConjTrans)
    pairs = ntuple(@inline(q -> begin
                               f, h = firsts[q], heads[q]
                               z = zero(V)
                               h == 0 && return (z, z)
                               keep = head_lanes(Val(W), h)
                               ar, ai = asget(lay, V, a, f, cols[q])
                               xr, xi = sget(address_layout(x), V, x, f)
                               return split_fma(conj_a, z, z, vifelse(keep, ar, z),
                                                vifelse(keep, ai, z), vifelse(keep, xr, z),
                                                vifelse(keep, xi, z))
                           end), Val(length(cols)))
    return trmv_dot_loops(Val(W), lay, fa, a, x, cols, map(+, firsts, heads),
                          map(-, lengths, heads), map(first, pairs), map(last, pairs))
end
@inline function trmv_dot_loops(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                                firsts::Tuple, lengths::Tuple,
                                res::Tuple{Vec{W,F},Vararg{Vec{W,F}}},
                                ims::Tuple{Vec{W,F},Vararg{Vec{W,F}}}) where {W,F}
    conj_a = Val(fa isa ConjTrans)
    vectors = map(m -> m ÷ W, lengths)
    k = 0
    @inbounds while k < minimum(vectors)
        res, ims = dot_vectors_step(Val(W), conj_a, lay, a, x, cols, firsts, k, res, ims)
        k += 1
    end
    return dot_finish(Val(W), lay, fa, a, x, cols, firsts, lengths, vectors, k, res, ims)
end
@inline function dot_finish(::Val{W}, lay::Layout, fa::OpFlag, a, x, cols::Tuple,
                            firsts::Tuple, lengths::Tuple, vectors::Tuple, k::Int,
                            res::Tuple{Vec{W,F},Vararg{Vec{W,F}}},
                            ims::Tuple{Vec{W,F},Vararg{Vec{W,F}}}) where {W,F}
    T = Complex{F}
    V = Vec{W,F}
    C = length(cols)
    conj_a = Val(fa isa ConjTrans)
    return ntuple(Val(C)) do q
        @inline
        sr, si = res[q], ims[q]
        c, f = cols[q], firsts[q]
        @inbounds for kk in k:(vectors[q] - 1)
            i = f + kk * W
            ar, ai = asget(lay, V, a, i, c)
            xr, xi = sget(address_layout(x), V, x, i)
            sr, si = split_fma(conj_a, sr, si, ar, ai, xr, xi)
        end
        t = zero(T)
        @inbounds for i in (f + vectors[q] * W):(f + lengths[q] - 1)
            t = fma_dot(t, op_conj(fa, widen_to(F, a[i, c])), widen_to(F, x[i]))
        end
        return complex(hsum(sr), hsum(si)) + t
    end
end
@inline function dot_vectors_step(::Val{W}, conj_a::Val, lay::Layout, a, x, cols::Tuple,
                                  firsts::Tuple, k::Int,
                                  res::Tuple{Vec{W,F},Vararg{Vec{W,F}}},
                                  ims::Tuple{Vec{W,F},Vararg{Vec{W,F}}}) where {W,F}
    V = Vec{W,F}
    C = length(cols)
    pairs = ntuple(@inline(q -> begin
                               i = firsts[q] + k * W
                               ar, ai = asget(lay, V, a, i, cols[q])
                               xr, xi = sget(address_layout(x), V, x, i)
                               split_fma(conj_a, res[q], ims[q], ar, ai, xr, xi)
                           end), Val(C))
    return (map(first, pairs), map(last, pairs))
end
