# Matrix addresses and the loads and stores of their pieces: the strided
# address of a matrix operand, the panels of the register tiles, the loads of
# a piece of a column as one vector or as vectors of real and imaginary
# parts, and the stores of a block of an output vector. An address holds a
# pointer and strides in elements; the caller keeps the array alive with
# `GC.@preserve` while the address is used.

"""
    ColumnAddress(A)
    ColumnAddress{T}(p, rs, cs)
    StridedPanel{T}(p, rs, cs)

The first element's address and the strides in elements of a strided matrix:
element `(i, j)` is at `p + ((i - 1) rs + (j - 1) cs) sizeof(T)`. Either
stride may be negative: `trsm!` reads a panel of `op(A)` or of `X` in the
order of the substitution with it, from the last row or column when the
substitution runs backward, under the name `StridedPanel`, which is the same
type. The caller keeps the array alive with `GC.@preserve` while the address
is used.
"""
struct ColumnAddress{T}
    p::Ptr{T}
    rs::Int
    cs::Int
end
const StridedPanel = ColumnAddress
ColumnAddress(A::AbstractMatrix{T}) where {T} =
    ColumnAddress{T}(first_address(A), stride(A, 1), stride(A, 2))
Base.eltype(::Type{ColumnAddress{T}}) where {T} = T
@inline Base.pointer(a::ColumnAddress{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::ColumnAddress, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

"""
    ColumnPanel{T}(p, cs)

The address of a matrix with unit-stride columns: element `(i, j)` is at
`p + ((i - 1) + (j - 1) cs) sizeof(T)`. The panels of `A` and the tile of `C`
of the matrix product have this layout, and so has `B` stored by columns.
`trsm!` reads the panel of `op(A)` of a backward substitution with a negative
column stride, from its last column. The caller keeps the array alive with
`GC.@preserve` while the address is used.
"""
struct ColumnPanel{T}
    p::Ptr{T}
    cs::Int
end
@inline Base.pointer(a::ColumnPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::ColumnPanel, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

"""
    RowPanel{T,KB}(p, rs)
    RowPanel{T}(p, rs)

The address of a matrix with unit-stride rows: element `(i, j)` is at
`p + ((i - 1) rs + (j - 1)) sizeof(T)`. A packed panel of `B`, whose rows of
`NR` elements follow each other, has this layout with `rs = NR`, and so has
`B` given as the transpose of a matrix stored by columns. The caller keeps the
array alive with `GC.@preserve` while the address is used.

As the vector operand of a tile, the panel is read in blocks of `KB` steps of
its rows, or of `W` for a tile of `W < KB` lanes (`gemm_tile_accumulate`);
`RowPanel{T}` reads one element per lane and step, `KB = 1`. Scalar lane
loads also handle fewer than `min(KB, W)` inner steps, complex tiles with
`R > 1`, complex row vectors wider than 64 bytes, and `ComplexF64`.
"""
struct RowPanel{T,KB}
    p::Ptr{T}
    rs::Int
end
@inline RowPanel{T}(p::Ptr{T}, rs::Int) where {T} = RowPanel{T,1}(p, rs)
@inline Base.pointer(a::RowPanel{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1)) * sizeof(T)
@inline Base.getindex(a::RowPanel, i::Integer, j::Integer) = unsafe_load(pointer(a, i, j))

"""
    ConvertedPanel{T}(panel)

A `ColumnPanel` or `RowPanel` of a storage type presented in the compute type
`T` of a widened product: an element read by indexing is converted to `T`,
and the loads of a piece of a column load the storage lanes and convert
them (`lanes`), exactly from a narrower floating-point type, so the tile
computes in `T` with the values of the stored elements. The unpacked
widened `gemm!` and rank-k products read `op(A)` and `op(B)` through it.
"""
struct ConvertedPanel{T,P}
    panel::P
end
@inline ConvertedPanel{T}(panel::P) where {T,P} = ConvertedPanel{T,P}(panel)
@inline Base.getindex(c::ConvertedPanel{T}, i::Integer, j::Integer) where {T} =
    convert(T, c.panel[i, j])

"""
    SymmetricPanel{T}(p, cs, upper, herm, i0, j0)

The symmetric (`herm == false`) or Hermitian (`herm == true`) matrix of the stored
triangle, `upper` or lower, of a matrix with unit-stride columns at `p`,
columns `cs` elements apart, from its element `(i0, j0)` on: element
`(i, j)` of the panel is element `(u, v) = (i0 + i - 1, j0 + j - 1)` of the
symmetric matrix, the stored element `(u, v)` in the stored triangle and
the stored element `(v, u)` in the other one, conjugated there for `herm`,
with the real part of the diagonal for `herm`, as `SymmetricView` gives it. A
piece of a column loads as one vector within the stored triangle, one
element per lane along a stored row within the other one, and one element
at a time where it meets the diagonal, so the other triangle is never read.
The unpacked `symm!` and `hemm!` read `A` through it; a tile of the compute
type reads the steps entirely in either triangle as a column or a row panel
of the stored matrix instead (`gemm_tile_accumulate` in
`src/level3/symm.jl`). `herm` is a field, not a type parameter, so that both
kernels share the compiled tiles.
"""
struct SymmetricPanel{T}
    p::Ptr{T}
    cs::Int
    upper::Bool
    herm::Bool
    i0::Int
    j0::Int
end
@inline stored_pointer(a::SymmetricPanel{T}, u::Int, v::Int) where {T} =
    a.p + ((u - 1) + (v - 1) * a.cs) * sizeof(T)
@inline function Base.getindex(a::SymmetricPanel{T}, i::Integer, j::Integer) where {T}
    u, v = a.i0 + Int(i) - 1, a.j0 + Int(j) - 1
    stored = a.upper ? u <= v : u >= v
    x = unsafe_load(stored ? stored_pointer(a, u, v) : stored_pointer(a, v, u))
    (T <: Real || !a.herm) && return x
    u == v && return T(real(x))
    return stored ? x : conj(x)
end
@inline panel_at(a::SymmetricPanel{T}, i::Int, j::Int) where {T} =
    SymmetricPanel{T}(a.p, a.cs, a.upper, a.herm, a.i0 + i - 1, a.j0 + j - 1)
# Where the rows u0, ..., u0 + W - 1 of column v lie: 1 in the stored
# triangle, -1 in the other one, 0 across the diagonal. A Hermitian panel
# takes the real part of the diagonal, so its diagonal counts as crossing.
@inline function panel_region(a::SymmetricPanel{T}, u0::Int, W::Int, v::Int) where {T}
    last = u0 + W - 1
    # A Hermitian diagonal needs its imaginary part discarded, so even a
    # single diagonal lane must use the crossing path.
    strict = T <: Complex && a.herm
    if a.upper
        (strict ? last < v : last <= v) && return 1
        u0 > v && return -1
    else
        (strict ? u0 > v : u0 >= v) && return 1
        last < v && return -1
    end
    return 0
end

const Panel{T} = Union{ColumnPanel{T},RowPanel{T},ConvertedPanel{T},SymmetricPanel{T}}
# The panels read by columns and by rows, converted or not.
const ColumnLike{T} = Union{ColumnPanel{T},ConvertedPanel{T,<:ColumnPanel},SymmetricPanel{T},
                            ConvertedPanel{T,<:SymmetricPanel}}
const RowLike = Union{RowPanel,ConvertedPanel{<:Any,<:RowPanel}}

"""
    OutputPanel{T}

The addresses of the tile of `C` that a register tile of the matrix product
stores: a `ColumnPanel`, whose columns it stores as vectors, a `RowPanel`,
whose rows it stores as transposed vectors where it can, and a
`ColumnAddress` of any strides, a `C` whose rows are not contiguous, which
it loads and stores one element at a time. Each element receives the same
operations in every form.
"""
const OutputPanel{T} = Union{ColumnPanel{T},RowPanel{T},ColumnAddress{T}}

"""
    SplitPanel{F}(p, mr)

The address of a packed micro-panel of complex elements with separate parts:
step `j` holds the real parts of its `mr` rows and then their imaginary
parts, so the real part of element `(i, j)` is at
`p + ((i - 1) + 2 (j - 1) mr) sizeof(F)` and its imaginary part `mr`
elements after it. The complex tile loads the parts of a column as two
vectors, without shuffles. The caller keeps the buffer alive with
`GC.@preserve` while the address is used.
"""
struct SplitPanel{F}
    p::Ptr{F}
    mr::Int
end
@inline Base.pointer(a::SplitPanel{F}, i::Integer, j::Integer) where {F} =
    a.p + ((i - 1) + 2 * (j - 1) * a.mr) * sizeof(F)

# The element type of the operand of a panel.
tile_eltype(::Type{<:Union{ColumnPanel{T},RowPanel{T},ConvertedPanel{T},SymmetricPanel{T}}}) where {T} = T
tile_eltype(::Type{SplitPanel{F}}) where {F} = Complex{F}

"""
    matrix_address(layout, A)

The matrix operand of a vectorized loop: `ColumnAddress(A)` for a strided
layout and `A` itself for the generic layout, as `address` for vectors.
"""
@inline matrix_address(::Union{UnitStride,NonUnitStride}, A::AbstractMatrix) =
    ColumnAddress(A)
@inline matrix_address(::GenericLayout, A::AbstractMatrix) = A

# The elements `A[i, j], ..., A[i + w - 1, j]` of column `j` as one vector
# (`aget`), and as vectors of real and imaginary parts (`asget`): a vector
# load for unit stride, loads of one element at a time otherwise, which give
# the same lanes. The vector type is that of the compute type of the kernel;
# the lanes are converted to it when it differs from the element type of the
# matrix (`lanes`). The partial loads with a vector type convert likewise.
@inline function aget(::UnitStride, ::Type{Vec{w,F}}, A::ColumnAddress{T}, i::Int,
                      j::Int) where {w,F,T}
    return load_lanes(Vec{w,F}, pointer(A, i, j))
end
@inline function aget_partial(::Val{w}, A::ColumnAddress{T}, i::Int, j::Int,
                              m::Int) where {w,T<:Real}
    V = Vec{w,T}
    mask = Vec{w,Int}(ntuple(identity, Val(w))) <= m
    return vload(V, pointer(A, i, j), mask)
end
@inline aget_partial(::Type{Vec{w,F}}, A, i::Int, j::Int, m::Int) where {w,F} =
    lanes(Vec{w,F}, aget_partial(Val(w), A, i, j, m))
@inline aget_partial(::Type{Vec{w,F}}, A::ColumnAddress{<:Real}, i::Int, j::Int,
                     m::Int) where {w,F} =
    load_lanes(Vec{w,F}, pointer(A, i, j), lane_mask(Val(w), m))
@inline function aget(::NonUnitStride, ::Type{Vec{w,F}}, A::ColumnAddress{T}, i::Int,
                      j::Int) where {w,F,T}
    q = pointer(A, i, j)
    step = A.rs * sizeof(T)
    return Vec{w,F}(ntuple(k -> F(unsafe_load(q + (k - 1) * step, :unordered)), Val(w)))
end
@inline function aget(::GenericLayout, ::Type{Vec{w,T}}, A::AbstractMatrix, i::Int,
                      j::Int) where {w,T}
    return Vec{w,T}(ntuple(k -> @inbounds(T(A[i + k - 1, j])), Val(w)))
end
@inline function asget(::UnitStride, ::Type{Vec{w,F}}, A::ColumnAddress{Complex{R}}, i::Int,
                       j::Int) where {w,F,R}
    return deinterleave(lanes(Vec{2w,F}, vload(Vec{2w,R}, Ptr{R}(pointer(A, i, j)))))
end
@inline function asget_partial(::Val{w}, A::ColumnAddress{Complex{R}}, i::Int,
                               j::Int, m::Int) where {w,R}
    V = Vec{2w,R}
    mask = Vec{2w,Int}(ntuple(identity, Val(2w))) <= 2m
    return deinterleave(vload(V, Ptr{R}(pointer(A, i, j)), mask))
end
@inline function asget_partial(::Type{Vec{w,F}}, A, i::Int, j::Int, m::Int) where {w,F}
    re, im = asget_partial(Val(w), A, i, j, m)
    return (lanes(Vec{w,F}, re), lanes(Vec{w,F}, im))
end
@inline function asget(::NonUnitStride, ::Type{Vec{w,F}}, A::ColumnAddress{Complex{R}},
                       i::Int, j::Int) where {w,F,R}
    q = Ptr{R}(pointer(A, i, j))
    step = A.rs * sizeof(Complex{R})
    parts = ntuple(k -> vload(Vec{2,R}, q + (k - 1) * step), Val(w))
    return deinterleave(lanes(Vec{2w,F}, concat_tree(parts)))
end
@inline function asget(::GenericLayout, ::Type{Vec{w,R}}, A::AbstractMatrix, i::Int,
                       j::Int) where {w,R}
    re = Vec{w,R}(ntuple(k -> @inbounds(R(real(A[i + k - 1, j]))), Val(w)))
    im = Vec{w,R}(ntuple(k -> @inbounds(R(imag(A[i + k - 1, j]))), Val(w)))
    return (re, im)
end

# Store the lanes of `v`, or of the parts `re` and `im`, to `y[i], ...`: a
# vector store for unit stride, one element at a time otherwise.
@inline yput!(::UnitStride, y, i::Int, v::Vec) = store_vec!(y, i, v)
@inline function yput!(::Layout, y, i::Int, v::Vec{w}) where {w}
    @inbounds for l in 1:w
        y[i + l - 1] = v[l]
    end
    return nothing
end
@inline ysput!(::UnitStride, y, i::Int, re::Vec, im::Vec) = store_split!(y, i, re, im)
@inline function ysput!(::Layout, y, i::Int, re::Vec{w}, im::Vec{w}) where {w}
    @inbounds for l in 1:w
        y[i + l - 1] = complex(re[l], im[l])
    end
    return nothing
end

# The transpose of a matrix stored by columns, as a panel with unit-stride
# rows, read in blocks of `KB` steps as the vector operand of a tile.
@inline transposed(p::ColumnPanel{T}, ::Val{KB}=Val(1)) where {T,KB} =
    RowPanel{T,KB}(p.p, p.cs)

# The panel whose first element is element (i, j) of `p`.
@inline panel_at(p::ColumnPanel{T}, i::Int, j::Int) where {T} =
    ColumnPanel{T}(pointer(p, i, j), p.cs)
@inline panel_at(p::RowPanel{T,KB}, i::Int, j::Int) where {T,KB} =
    RowPanel{T,KB}(pointer(p, i, j), p.rs)
@inline panel_at(p::SplitPanel{F}, i::Int, j::Int) where {F} =
    SplitPanel{F}(pointer(p, i, j), p.mr)
@inline panel_at(p::ColumnAddress{T}, i::Int, j::Int) where {T} =
    ColumnAddress{T}(pointer(p, i, j), p.rs, p.cs)
@inline panel_at(p::ConvertedPanel{T}, i::Int, j::Int) where {T} =
    ConvertedPanel{T}(panel_at(p.panel, i, j))
@inline transposed(p::ConvertedPanel{T,<:ColumnPanel}, ::Val{KB}=Val(1)) where {T,KB} =
    ConvertedPanel{T}(transposed(p.panel, Val(KB)))
# The transpose of a strided matrix, as the output of `transpose(C) = B*A`.
@inline transposed(p::ColumnAddress{T}) where {T} = ColumnAddress{T}(p.p, p.cs, p.rs)

# `W` elements of column `p` of `A` from row `i` on: one vector load from a
# column, one load per element from a row panel, at the stride of its rows.
# With `rows`, the first `rows` elements of a column and zeros, by a masked
# load, and from a row panel the first `rows` elements and then element
# `rows` again, so that no row after them is read. `gemm!` takes the rows
# after the tiles of whole vectors of a row panel by tiles of halving width
# (`gemm_rows!`); `syrk!` reads a triangle of fewer rows than `W` with
# `rows`.
@inline panel_column(::Type{V}, a::Panel, i::Int, p::Int, ::Nothing) where {V<:Vec} =
    panel_column(V, a, i, p)
@inline panel_column(::Type{Vec{W,T}}, a::ColumnPanel{T}, i::Int, p::Int,
                     rows::Int) where {W,T} =
    vload(Vec{W,T}, pointer(a, i, p), lane_mask(Val(W), rows))
@inline lane_mask(::Val{W}, rows::Int) where {W} =
    Vec{W,Int}(ntuple(identity, Val(W))) <= rows
@inline panel_column(::Type{V}, a::ColumnPanel, i::Int, p::Int) where {V<:Vec} =
    vload(V, pointer(a, i, p))
@inline panel_column(::Type{Vec{W,T}}, a::RowPanel{T}, i::Int, p::Int) where {W,T} =
    Vec{W,T}(ntuple(@inline(l -> unsafe_load(pointer(a, i + l - 1, p))), Val(W)))
@inline panel_column(::Type{Vec{W,T}}, a::RowPanel{T}, i::Int, p::Int,
                     rows::Int) where {W,T} =
    Vec{W,T}(ntuple(@inline(l -> unsafe_load(pointer(a, i + min(l, rows) - 1, p))), Val(W)))

# The real and imaginary parts of `W` complex elements of column `p` of `A`
# from row `i` on: from a column, one vector load of their interleaved parts;
# from a row panel, one load of the two parts of each element, at the stride
# of its rows (`gather_raw`); from a split panel, one vector load of each
# part.
@inline panel_parts(::Type{Vec{W,F}}, a::ColumnPanel{Complex{F}}, i::Int,
                    p::Int) where {W,F} =
    deinterleave(vload(Vec{2W,F}, Ptr{F}(pointer(a, i, p))))
@inline function panel_parts(::Type{Vec{W,F}}, a::RowPanel{Complex{F}}, i::Int,
                             p::Int) where {W,F}
    q = Ptr{F}(pointer(a, i, p))
    step = a.rs * sizeof(Complex{F})
    return deinterleave(concat_tree(ntuple(@inline(l -> vload(Vec{2,F},
                                                               q + (l - 1) * step)),
                                           Val(W))))
end
@inline function panel_parts(::Type{Vec{W,F}}, a::SplitPanel{F}, i::Int, p::Int) where {W,F}
    q = pointer(a, i, p)
    return (vload(Vec{W,F}, q), vload(Vec{W,F}, q + a.mr * sizeof(F)))
end
# Four elements of 16 bytes from a row panel, the vector of the default
# ComplexF64 tile: elements l and l + 2 share a 32-byte vector, whose parts
# two-input shuffles separate (`quad_parts`); the parts are the same. From the
# four elements in order joined into 64 bytes, LLVM for AVX-512 inserted their
# 16-byte halves into an undefined register, to which it assigned an
# accumulator of the tile: each step's loads waited for the last chain of the
# step before. The tile took 1.3 to 1.6 times as long ('T','N' products of
# order 8 to 64 on a Xeon W-2145, 1.9 with two columns); the AVX2 code had no
# such dependency.
@inline function panel_parts(::Type{Vec{4,Float64}}, a::RowPanel{ComplexF64}, i::Int, p::Int)
    q = Ptr{Float64}(pointer(a, i, p))
    step = a.rs * sizeof(ComplexF64)
    return quad_parts(vload(Vec{2,Float64}, q), vload(Vec{2,Float64}, q + step),
                      vload(Vec{2,Float64}, q + 2step), vload(Vec{2,Float64}, q + 3step))
end
@inline function quad_parts(e1::Vec{2,F}, e2::Vec{2,F}, e3::Vec{2,F}, e4::Vec{2,F}) where {F}
    u, v = concat2(e1, e3), concat2(e2, e4)
    return (shufflevector(u, v, Val((0, 4, 2, 6))), shufflevector(u, v, Val((1, 5, 3, 7))))
end
@inline panel_parts(::Type{V}, a, i::Int, p::Int, ::Nothing) where {V<:Vec} =
    panel_parts(V, a, i, p)
@inline function panel_parts(::Type{Vec{W,F}}, a::RowPanel{Complex{F}}, i::Int, p::Int,
                             rows::Int) where {W,F}
    q = Ptr{F}(pointer(a, i, p))
    step = a.rs * sizeof(Complex{F})
    return deinterleave(concat_tree(ntuple(@inline(l -> vload(Vec{2,F},
                                                               q + (min(l, rows) - 1) *
                                                                   step)), Val(W))))
end
@inline function panel_parts(::Type{Vec{4,Float64}}, a::RowPanel{ComplexF64}, i::Int, p::Int,
                             rows::Int)
    q = Ptr{Float64}(pointer(a, i, p))
    step = a.rs * sizeof(ComplexF64)
    return quad_parts(vload(Vec{2,Float64}, q),
                      vload(Vec{2,Float64}, q + (min(2, rows) - 1) * step),
                      vload(Vec{2,Float64}, q + (min(3, rows) - 1) * step),
                      vload(Vec{2,Float64}, q + (min(4, rows) - 1) * step))
end
# The masked load of the 2W interleaved parts from a column takes two masked
# loads of W lanes when the parts are 32-byte vectors, as in the default
# complex tile. As one masked load of 64 bytes, LLVM emitted a 512-bit
# masked load and a lane extraction for AVX-512, the only 512-bit
# instructions in the loop of a tile of 256-bit vectors, and the masked tile
# took 1.27 times as long as with the two loads (ComplexF64 1 × 128 × 128 on
# a Xeon W-2145). The loaded lanes are the same.
@inline function panel_parts(::Type{Vec{W,F}}, a::ColumnPanel{Complex{F}}, i::Int, p::Int,
                             rows::Int) where {W,F}
    q = Ptr{F}(pointer(a, i, p))
    W * sizeof(F) == 32 ||
        return deinterleave(vload(Vec{2W,F}, q, lane_mask(Val(2W), 2rows)))
    lo = vload(Vec{W,F}, q, lane_mask(Val(W), 2rows))
    hi = vload(Vec{W,F}, q + W * sizeof(F), lane_mask(Val(W), 2rows - W))
    return deinterleave(concat2(lo, hi))
end
@inline function panel_parts(::Type{Vec{W,F}}, a::SplitPanel{F}, i::Int, p::Int,
                             rows::Int) where {W,F}
    q = pointer(a, i, p)
    mask = lane_mask(Val(W), rows)
    return (vload(Vec{W,F}, q, mask), vload(Vec{W,F}, q + a.mr * sizeof(F), mask))
end

# The loads of a symmetric panel: a vector of the stored triangle, the
# elements of a stored row one per lane, or the elements one at a time; with
# `rows`, the first `rows` elements one at a time and zeros. The lanes have
# the compute type `T`, to which the stored elements of a narrower storage
# type `E` convert exactly (`load_lanes`), as a `ConvertedPanel` of the
# symmetric panel of the widened `symm!` and `hemm!` reads them.
@inline function panel_column(::Type{Vec{W,T}}, a::SymmetricPanel{E}, i::Int,
                              p::Int) where {W,T<:Real,E<:Real}
    u0, v = a.i0 + i - 1, a.j0 + p - 1
    region = panel_region(a, u0, W, v)
    region == 1 && return load_lanes(Vec{W,T}, stored_pointer(a, u0, v))
    region == -1 &&
        return Vec{W,T}(ntuple(@inline(l -> convert(T, unsafe_load(stored_pointer(a, v,
                                                                                  u0 + l -
                                                                                  1)))),
                               Val(W)))
    return Vec{W,T}(ntuple(@inline(l -> convert(T, a[i + l - 1, p])), Val(W)))
end
@inline panel_column(::Type{Vec{W,T}}, a::SymmetricPanel{E}, i::Int, p::Int,
                     rows::Int) where {W,T<:Real,E<:Real} =
    Vec{W,T}(ntuple(@inline(l -> l <= rows ? convert(T, a[i + l - 1, p]) : zero(T)), Val(W)))
@inline function panel_parts(::Type{Vec{W,F}}, a::SymmetricPanel{Complex{E}}, i::Int,
                             p::Int) where {W,F,E}
    u0, v = a.i0 + i - 1, a.j0 + p - 1
    region = panel_region(a, u0, W, v)
    region == 1 &&
        return deinterleave(load_lanes(Vec{2W,F}, Ptr{E}(stored_pointer(a, u0, v))))
    xs = region == -1 ?
         ntuple(@inline(l -> begin
                    x = unsafe_load(stored_pointer(a, v, u0 + l - 1))
                    a.herm ? conj(x) : x
                end), Val(W)) :
         ntuple(@inline(l -> a[i + l - 1, p]), Val(W))
    return (Vec{W,F}(map(x -> convert(F, real(x)), xs)),
            Vec{W,F}(map(x -> convert(F, imag(x)), xs)))
end
@inline function panel_parts(::Type{Vec{W,F}}, a::SymmetricPanel{Complex{E}}, i::Int, p::Int,
                             rows::Int) where {W,F,E}
    xs = ntuple(@inline(l -> l <= rows ? a[i + l - 1, p] : zero(Complex{E})), Val(W))
    return (Vec{W,F}(map(x -> convert(F, real(x)), xs)),
            Vec{W,F}(map(x -> convert(F, imag(x)), xs)))
end
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:SymmetricPanel}, i::Int,
                     p::Int) where {W,T<:Real} = panel_column(Vec{W,T}, a.panel, i, p)
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:SymmetricPanel}, i::Int, p::Int,
                     rows::Int) where {W,T<:Real} =
    panel_column(Vec{W,T}, a.panel, i, p, rows)
@inline panel_parts(::Type{Vec{W,F}}, a::ConvertedPanel{Complex{F},<:SymmetricPanel},
                    i::Int, p::Int) where {W,F} = panel_parts(Vec{W,F}, a.panel, i, p)
@inline panel_parts(::Type{Vec{W,F}}, a::ConvertedPanel{Complex{F},<:SymmetricPanel},
                    i::Int, p::Int, rows::Int) where {W,F} =
    panel_parts(Vec{W,F}, a.panel, i, p, rows)

# The loads of a converted panel: those of its storage panel, converted; a
# real storage type loads by `load_lanes` from a column and one element at a
# time from a row panel, which also serves the storage types that SIMD.jl
# cannot hold in lanes.
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:ColumnPanel{<:Real}}, i::Int,
                     p::Int) where {W,T<:Real} = load_lanes(Vec{W,T}, pointer(a.panel, i, p))
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:ColumnPanel{<:Real}}, i::Int,
                     p::Int, rows::Int) where {W,T<:Real} =
    load_lanes(Vec{W,T}, pointer(a.panel, i, p), lane_mask(Val(W), rows))
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:RowPanel{<:Real}}, i::Int,
                     p::Int) where {W,T<:Real} =
    Vec{W,T}(ntuple(@inline(l -> convert(T, unsafe_load(pointer(a.panel, i + l - 1, p)))),
                    Val(W)))
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T,<:RowPanel{<:Real}}, i::Int,
                     p::Int, rows::Int) where {W,T<:Real} =
    Vec{W,T}(ntuple(@inline(l -> convert(T, unsafe_load(pointer(a.panel, i + min(l, rows) - 1,
                                                               p)))), Val(W)))
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T}, i::Int, p::Int) where {W,T} =
    lanes(Vec{W,T}, panel_column(Vec{W,tile_eltype(typeof(a.panel))}, a.panel, i, p))
@inline panel_column(::Type{Vec{W,T}}, a::ConvertedPanel{T}, i::Int, p::Int,
                     rows::Int) where {W,T} =
    lanes(Vec{W,T}, panel_column(Vec{W,tile_eltype(typeof(a.panel))}, a.panel, i, p, rows))
@inline function panel_parts(::Type{Vec{W,F}}, a::ConvertedPanel{Complex{F}}, i::Int,
                             p::Int) where {W,F}
    re, im = panel_parts(Vec{W,real(tile_eltype(typeof(a.panel)))}, a.panel, i, p)
    return (lanes(Vec{W,F}, re), lanes(Vec{W,F}, im))
end
@inline function panel_parts(::Type{Vec{W,F}}, a::ConvertedPanel{Complex{F}}, i::Int, p::Int,
                             rows::Int) where {W,F}
    re, im = panel_parts(Vec{W,real(tile_eltype(typeof(a.panel)))}, a.panel, i, p, rows)
    return (lanes(Vec{W,F}, re), lanes(Vec{W,F}, im))
end

@inline tile_column(c::ColumnPanel{T}, j::Int) where {T} = Contiguous{T}(pointer(c, 1, j))
@inline tile_column(c::RowPanel{T}, j::Int) where {T} = Strided{T}(pointer(c, 1, j), c.rs)
@inline tile_column(c::ColumnAddress{T}, j::Int) where {T} = Strided{T}(pointer(c, 1, j), c.rs)
