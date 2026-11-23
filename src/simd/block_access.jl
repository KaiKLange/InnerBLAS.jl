# Copies of matrix blocks by vectors, with their transposes in registers: the
# dense matrix of a symmetric view for `symm!` and the copy of a transposed
# operand for `gemm!`. A block holds P × P elements, P of
# `DEFAULT_VECTOR_BYTES`, one vector per column; a complex element takes two
# lanes. The loads and stores are masked to the elements of the block that
# exist and, for a triangle, to the stored ones, so nothing else is read or
# written.

# The element index of each lane, 0-based.
@inline block_lanes(::Val{P}, ::Type{T}) where {P,T<:Real} =
    Vec{P,Int}(ntuple(@inline(l -> l - 1), Val(P)))
@inline block_lanes(::Val{P}, ::Type{Complex{F}}) where {P,F} =
    Vec{2P,Int}(ntuple(@inline(l -> (l - 1) >> 1), Val(2P)))
@inline block_mask(b::Bool, m::Vec{N,Bool}) where {N} = b ? m : Vec{N,Bool}(false)
@inline block_load(::Val{P}, a::ColumnAddress{T}, i::Int, j::Int, m) where {P,T<:Real} =
    vload(Vec{P,T}, pointer(a, i, j), m)
@inline block_load(::Val{P}, a::ColumnAddress{Complex{F}}, i::Int, j::Int, m) where {P,F} =
    vload(Vec{2P,F}, Ptr{F}(pointer(a, i, j)), m)
@inline block_store!(::Val{P}, d::ColumnAddress{T}, v, i::Int, j::Int, m) where {P,T<:Real} =
    vstore(v, pointer(d, i, j), m)
@inline block_store!(::Val{P}, d::ColumnAddress{Complex{F}}, v, i::Int, j::Int,
                     m) where {P,F} = vstore(v, Ptr{F}(pointer(d, i, j)), m)
# The P × P transpose of the columns: of elements of one lane, or of the
# two lanes of a complex element.
@inline block_transpose(::Val{P}, cols::Tuple) where {P} =
    block_transpose(Val(P), first(cols), cols)
@inline block_transpose(::Val{P}, ::Vec{P}, cols::Tuple) where {P} =
    transpose_square(Val(P), cols)
@inline block_transpose(::Val{P}, ::Vec, cols::Tuple) where {P} =
    transpose_square(Val(P), Val(2), cols)
# The conjugate for `Val(true)`: the negated imaginary lanes.
@inline block_conj(::Val{false}, v::Vec) = v
@inline block_conj(::Val{true}, v::Vec{N,F}) where {N,F} =
    vifelse(Vec{N,Bool}(ntuple(iseven, Val(N))), -v, v)
# The P columns from column j of the rows i, ... of a block of `ni` rows and
# `nj` columns, zeros elsewhere.
@inline block_columns(::Val{P}, a::ColumnAddress{T}, i::Int, j::Int, ni::Int,
                      nj::Int) where {P,T} =
    ntuple(Val(P)) do c
        @inline
        block_load(Val(P), a, i, j + c - 1, block_mask(c <= nj, block_lanes(Val(P), T) < ni))
    end

"""
    copy_transposed!(conj::Val, d::ColumnAddress, a::ColumnAddress, m, k)

Store into `d`, `m × k`, the transpose of the `k × m` matrix at `a`,
conjugated for `Val(true)`, by blocks transposed in registers. Copies
exchange values only, so a product with `d` gives the bits of the product
with the transposed operand.
"""
function copy_transposed!(::Val{H}, d::ColumnAddress{T}, a::ColumnAddress{T}, m::Int,
                          k::Int) where {H,T}
    P = DEFAULT_VECTOR_BYTES ÷ sizeof(T)
    copy_transposed!(Val(P), Val(H), d, a, m, k)
    return nothing
end
function copy_transposed!(::Val{P}, ::Val{H}, d::ColumnAddress{T}, a::ColumnAddress{T},
                          m::Int, k::Int) where {P,H,T}
    i = 1
    while i <= m
        ni = min(P, m - i + 1)
        p = 1
        while p <= k
            np = min(P, k - p + 1)
            # The columns i, ... of a, rows p, ...: their transposes are the
            # columns p, ... of d, rows i, ....
            ts = block_transpose(Val(P), block_columns(Val(P), a, p, i, np, ni))
            lanes = block_lanes(Val(P), T) < ni
            for r in 1:np
                block_store!(Val(P), d, block_conj(Val(H), ts[r]), i, p + r - 1, lanes)
            end
            p += P
        end
        i += P
    end
    return nothing
end

# The P columns of the diagonal block of order `ni` from row and column i:
# of the lower triangle, each column from its diagonal element, or of the
# upper triangle, each down to its diagonal element, zeros elsewhere.
@inline block_lower_columns(::Val{P}, a::ColumnAddress{T}, i::Int, ni::Int) where {P,T} =
    ntuple(Val(P)) do c
        @inline
        lanes = block_lanes(Val(P), T)
        block_load(Val(P), a, i, i + c - 1, block_mask(c <= ni, (lanes < ni) & (lanes >= c - 1)))
    end
@inline block_upper_columns(::Val{P}, a::ColumnAddress{T}, i::Int, ni::Int) where {P,T} =
    ntuple(Val(P)) do c
        @inline
        block_load(Val(P), a, i, i + c - 1, block_mask(c <= ni, block_lanes(Val(P), T) < c))
    end

"""
    copy_lower_transposed!(::Val{P}, d::ColumnAddress, a::ColumnAddress, n)

Store into the upper triangle of `d` the transpose of the lower triangle of
`a`, both of order `n`, by blocks transposed in registers. The other
triangle of `a` is not read and that of `d` is not written.
"""
function copy_lower_transposed!(::Val{P}, d::ColumnAddress{T}, a::ColumnAddress{T},
                                n::Int) where {P,T}
    lanes = block_lanes(Val(P), T)
    i = 1
    while i <= n
        ni = min(P, n - i + 1)
        ts = block_transpose(Val(P), block_lower_columns(Val(P), a, i, ni))
        for r in 1:ni
            block_store!(Val(P), d, ts[r], i, i + r - 1, lanes < r)
        end
        p = i + P
        while p <= n
            np = min(P, n - p + 1)
            ts = block_transpose(Val(P), block_columns(Val(P), a, p, i, np, ni))
            for r in 1:np
                block_store!(Val(P), d, ts[r], i, p + r - 1, lanes < ni)
            end
            p += P
        end
        i += P
    end
    return nothing
end

"""
    copy_upper_transposed!(::Val{P}, a::ColumnAddress, d::ColumnAddress, n)

Store into the lower triangle of `a` the transpose of the upper triangle of
`d`, both of order `n`, by blocks transposed in registers. The other
triangle of `d` is not read and that of `a` is not written.
"""
function copy_upper_transposed!(::Val{P}, a::ColumnAddress{T}, d::ColumnAddress{T},
                                n::Int) where {P,T}
    lanes = block_lanes(Val(P), T)
    i = 1
    while i <= n
        ni = min(P, n - i + 1)
        ts = block_transpose(Val(P), block_upper_columns(Val(P), d, i, ni))
        for r in 1:ni
            block_store!(Val(P), a, ts[r], i, i + r - 1, (lanes < ni) & (lanes >= r - 1))
        end
        p = i + P
        while p <= n
            np = min(P, n - p + 1)
            ts = block_transpose(Val(P), block_columns(Val(P), d, i, p, ni, np))
            for r in 1:ni
                block_store!(Val(P), a, ts[r], p, i + r - 1, lanes < np)
            end
            p += P
        end
        i += P
    end
    return nothing
end

"""
    mirror_lower_conj!(::Val{P}, w::ColumnAddress, n)
    mirror_upper_conj!(::Val{P}, w::ColumnAddress, n)

Store into the strictly upper triangle of the matrix `w` of order `n` the
conjugate transpose of its strictly lower triangle, or the reverse, by
blocks transposed in registers. A block is loaded before its transpose is
stored, and the diagonal is read and not written.
"""
function mirror_lower_conj!(::Val{P}, w::ColumnAddress{T}, n::Int) where {P,T}
    lanes = block_lanes(Val(P), T)
    H = Val(T <: Complex)
    i = 1
    while i <= n
        ni = min(P, n - i + 1)
        ts = block_transpose(Val(P), block_lower_columns(Val(P), w, i, ni))
        for r in 2:ni
            block_store!(Val(P), w, block_conj(H, ts[r]), i, i + r - 1, lanes < r - 1)
        end
        p = i + P
        while p <= n
            np = min(P, n - p + 1)
            ts = block_transpose(Val(P), block_columns(Val(P), w, p, i, np, ni))
            for r in 1:np
                block_store!(Val(P), w, block_conj(H, ts[r]), i, p + r - 1, lanes < ni)
            end
            p += P
        end
        i += P
    end
    return nothing
end
function mirror_upper_conj!(::Val{P}, w::ColumnAddress{T}, n::Int) where {P,T}
    lanes = block_lanes(Val(P), T)
    H = Val(T <: Complex)
    i = 1
    while i <= n
        ni = min(P, n - i + 1)
        ts = block_transpose(Val(P), block_upper_columns(Val(P), w, i, ni))
        for r in 1:(ni - 1)
            block_store!(Val(P), w, block_conj(H, ts[r]), i, i + r - 1,
                         (lanes < ni) & (lanes >= r))
        end
        p = i + P
        while p <= n
            np = min(P, n - p + 1)
            ts = block_transpose(Val(P), block_columns(Val(P), w, i, p, ni, np))
            for r in 1:ni
                block_store!(Val(P), w, block_conj(H, ts[r]), p, i + r - 1, lanes < np)
            end
            p += P
        end
        i += P
    end
    return nothing
end
