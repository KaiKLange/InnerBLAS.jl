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
