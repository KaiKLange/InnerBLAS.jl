# The Vectorized kernel of `gemv!`.
#
# Evaluation. The stored matrix `A` is read down its columns in both forms,
# which are the two forms of the theory (chapter "Matrix-vector kernels").
#
# `'N'`, the axpy form with register blocking: a block of `U` vectors of `W`
# rows of `y` keeps its accumulators, which start at zero, in registers while
# all `n` columns stream past; column `j` adds `fma(A[i, j], x[j], acc)` to
# each lane `i`, so every element collects its terms in the order of the
# columns, from zero, and is then stored as `fma_axpy(α, acc, scale(β, y))`,
# or with `-0.0` in place of `β*y` when `β == 0`. This is the evaluation of
# the reference kernel for every element, so the results equal the reference
# kernel's bit for bit for every `W`, `U` and layout, except for the sign and
# payload of NaN results (`Vectorized`). The rows after the last block take
# blocks of `U ÷ 2, U ÷ 4, ..., 1` vectors, as many of each as fit, and
# then vectors of halving width, each a pass over all columns. A complex
# type keeps a vector of real and a vector of imaginary parts per row vector
# (`split_fma`, the operations of `fma_dot` lane by lane) and loads `x[j]`
# as two broadcasts.
#
# A matrix of `GEMV_COLUMNS_BYTES` and more with `GEMV_COLUMNS_MIN` columns
# and more takes the column form instead
# when `β == 0` or the call passes a workspace: the accumulators, `y` itself
# or the workspace, are zeroed, and groups of `U` columns are added to all
# of them in column order, the lanes of each vector by `fma` with the `U`
# columns one after the other; at the end `y = fma_axpy(α, acc, scale(β,
# y))`, with `-0.0` for `β == 0`. Each element again collects its terms in
# the order of the columns from zero and is then stored as by the blocks,
# so the bits are the same. The form reads `A` as `U` contiguous streams,
# which the hardware prefetches across pages; the blocks read a piece of
# `U W` rows per column at the stride of the leading dimension, one page
# per column for a large leading dimension, which on a Xeon W-2145 ran at
# half the memory bandwidth of the column form for a 4096 × 4096 Float64
# matrix and no faster in the caches from `GEMV_COLUMNS_BYTES`. A matrix of
# few columns is different: its pieces form as many sequential streams as
# columns, which the hardware prefetches, and the column form streams `y`
# once per group of `U` columns, half of the traffic of `A` for `U = 4`; a
# 262144 × 8 Float64 matrix in memory ran at 22.9 GB/s in blocks and 16.5
# in columns, and 262144 × 32 at 11.5 and 13.7. With `β != 0` and no
# workspace the blocks apply at every size.
#
# `'T'` and `'C'`, the dot form: a group of `U` columns is read together,
# each with one vector accumulator, so that each loaded vector of `x` serves
# `U` columns; the elements after the last full vector are added serially
# into a scalar from zero, and the result is the vector sum plus the scalar.
# Each `y[j]` is therefore the inner product `dot(A[:, j], x, Vectorized{W,1}())`
# of the column, conjugated for `'C'`, as the dot kernel computes it, then
# stored as above. The columns after the last group are taken one at a time.
#
# Rounding depth: `'N'` has the depth of the reference kernel, `k + 1` for a
# real and `2k + 2` for a complex type with `k` columns of `op(A)`; `'T'` has
# the depth of the dot of `k` elements with `Vectorized{W,1}` plus the store,
# one rounding for a real and two for a complex type. The function returns
# the larger of the two. The underflow weight is the reference kernel's: the
# `k` products of a row can each underflow once and are multiplied by `α`
# later, and the additions of the trees are exact in the subnormal range.
#
# The defaults follow the rule of `dot`: the accumulators, the operands and
# the broadcasts live in one step of the loop take at most 384 bytes, six
# vectors of 64 bytes. A real type takes `U = 4`: the `'N'` form holds 4
# accumulators, the vector of `A` of the row vector in hand and one
# broadcast, and the `'T'` form 4 accumulators, one vector of `x` and one of
# `A`. A complex type holds two vectors per accumulator and per operand, so
# `U = 1` fills the rule; `U = 2` is the exception that the records decide
# (`doc/measurements/review_skylake-avx512_20261002`,
# `m1_open_items_20261002`): on a Xeon W-2145 (AVX-512) it takes 0.6 to 0.8
# of the time of `U = 1` in L1 and L2, and on an Apple M1 0.79 to 0.86 at 64
# to 256 rows for both precisions and all three forms, at a cost of 1 to 3
# ns on matrices of 16 rows and fewer. With AVX2 code the `'N'` loop has no
# stack access and the `'T'` loop 4 to 6.
default_algorithm(::typeof(gemv!), A::AbstractMatrix{T}, x::AbstractVector{T},
                  y::AbstractVector{T}) where {T<:BlasFloat} =
    Vectorized{default_width(T),T <: Complex ? 2 : 4}()

# Not inlined: the addresses are preserved here, and inlined into the entry
# point the preservation would give every call a GC frame.
@noinline function gemv_kernel!(::Vectorized{W,U}, lay::Layout, flag::OpFlag, α::Number,
                                A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                                y::AbstractVector, m::Int, n::Int,
                                ws::Union{Workspace,Nothing}=nothing) where {W,U,T}
    check_vectorized(:gemv!, A, x, y)
    check_vectorized_length(:gemv!, m)
    check_vectorized_length(:gemv!, n)
    GC.@preserve A x y ws begin
        a = matrix_address(lay, A)
        if flag isa NoTrans
            columns = lay isa UnitStride && n >= GEMV_COLUMNS_MIN &&
                      m * n * sizeof(T) >= GEMV_COLUMNS_BYTES
            if columns && iszero(β)
                gemv_n_columns!(Val(W), Val(U), lay, α, a, address(lay, x), address(lay, y),
                                m, n)
            elseif columns && ws !== nothing
                acc = workspace_address(T, ws)
                gemv_n_columns!(Val(W), Val(U), lay, α, a, address(lay, x), acc, m, n, β,
                                address(lay, y))
            else
                gemv_n!(Val(W), Val(U), lay, α, a, address(lay, x), β, address(lay, y), m,
                        n)
            end
        else
            # The stored matrix has n rows, the length of x, and m columns.
            gemv_t!(Val(W), Val(U), lay, flag, α, a, address(lay, x), β, address(lay, y),
                    n, m)
        end
    end
    return nothing
end

# `Streaming{W,U}(min_bytes)` runs the kernel of `Vectorized{W,U}` and takes
# the column form from `min_bytes` of matrix, whatever the number of
# columns. The bits are the same. The body repeats the method above: a
# shared helper, or the thresholds as arguments, changed the code of the
# method above and cost 1 to 2 ns per short call.
@noinline function gemv_kernel!(alg::Streaming{W,U}, lay::Layout, flag::OpFlag, α::Number,
                                A::AbstractMatrix{T}, x::AbstractVector, β::Number,
                                y::AbstractVector, m::Int, n::Int,
                                ws::Union{Workspace,Nothing}=nothing) where {W,U,T}
    check_vectorized(:gemv!, A, x, y)
    check_vectorized_length(:gemv!, m)
    check_vectorized_length(:gemv!, n)
    GC.@preserve A x y ws begin
        a = matrix_address(lay, A)
        if flag isa NoTrans
            columns = lay isa UnitStride && m * n * sizeof(T) >= alg.min_bytes
            if columns && iszero(β)
                gemv_n_columns!(Val(W), Val(U), lay, α, a, address(lay, x), address(lay, y),
                                m, n)
            elseif columns && ws !== nothing
                acc = workspace_address(T, ws)
                gemv_n_columns!(Val(W), Val(U), lay, α, a, address(lay, x), acc, m, n, β,
                                address(lay, y))
            else
                gemv_n!(Val(W), Val(U), lay, α, a, address(lay, x), β, address(lay, y), m,
                        n)
            end
        else
            # The stored matrix has n rows, the length of x, and m columns.
            gemv_t!(Val(W), Val(U), lay, flag, α, a, address(lay, x), β, address(lay, y),
                    n, m)
        end
    end
    return nothing
end

"""
    ColumnAddress(A)

The first element's address and the strides in elements of a strided matrix:
element `(i, j)` is at `p + ((i - 1) rs + (j - 1) cs)`. The caller keeps `A`
alive with `GC.@preserve` while the address is used.
"""
struct ColumnAddress{T}
    p::Ptr{T}
    rs::Int
    cs::Int
end
ColumnAddress(A::AbstractMatrix{T}) where {T} =
    ColumnAddress{T}(first_address(A), stride(A, 1), stride(A, 2))
Base.eltype(::Type{ColumnAddress{T}}) where {T} = T
@inline Base.pointer(a::ColumnAddress{T}, i::Integer, j::Integer) where {T} =
    a.p + ((i - 1) * a.rs + (j - 1) * a.cs) * sizeof(T)
@inline Base.getindex(a::ColumnAddress, i::Integer, j::Integer) =
    unsafe_load(pointer(a, i, j))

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
# the same lanes.
@inline function aget(::UnitStride, ::Type{V}, A::ColumnAddress, i::Int,
                      j::Int) where {V<:Vec}
    return vload(V, pointer(A, i, j))
end
@inline function aget(::NonUnitStride, ::Type{Vec{w,T}}, A::ColumnAddress{T}, i::Int,
                      j::Int) where {w,T}
    q = pointer(A, i, j)
    step = A.rs * sizeof(T)
    return Vec{w,T}(ntuple(k -> unsafe_load(q + (k - 1) * step, :unordered), Val(w)))
end
@inline function aget(::GenericLayout, ::Type{Vec{w,T}}, A::AbstractMatrix, i::Int,
                      j::Int) where {w,T}
    return Vec{w,T}(ntuple(k -> @inbounds(T(A[i + k - 1, j])), Val(w)))
end
@inline function asget(::UnitStride, ::Type{Vec{w,R}}, A::ColumnAddress, i::Int,
                       j::Int) where {w,R}
    return deinterleave(vload(Vec{2w,R}, Ptr{R}(pointer(A, i, j))))
end
@inline function asget(::NonUnitStride, ::Type{Vec{w,R}}, A::ColumnAddress{Complex{R}},
                       i::Int, j::Int) where {w,R}
    q = Ptr{R}(pointer(A, i, j))
    step = A.rs * sizeof(Complex{R})
    parts = ntuple(k -> vload(Vec{2,R}, q + (k - 1) * step), Val(w))
    return deinterleave(concat_tree(parts))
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

# The store of a block: `fma_axpy(α, acc, scale(β, y))` lane by lane, with
# `-0.0` in place of `β*y` when `β == 0`, so that `y` is not read.
@inline function store_block!(lay::Layout, ::Val{w}, α::Real, β::Real, y, i::Int,
                              acc::Vec{w,T}) where {w,T}
    V = Vec{w,T}
    t = iszero(β) ? V(-zero(T)) : V(β) * vget(lay, V, y, i)
    yput!(lay, y, i, fma(V(α), acc, t))
    return nothing
end
@inline function store_block!(lay::Layout, ::Val{w}, α::Number, β::Number, y, i::Int,
                              sr::Vec{w,R}, si::Vec{w,R}) where {w,R}
    V = Vec{w,R}
    if iszero(β)
        tr = ti = V(-zero(R))
    else
        tr, ti = split_scale(β, sget(lay, V, y, i)...)
    end
    ysput!(lay, y, i, split_axpy(α, sr, si, tr, ti)...)
    return nothing
end

# `scale(β, y)` and `fma_axpy(α, x, y)` on vectors of real and imaginary
# parts, lane by lane, in the orders of the scalar functions.
@inline split_scale(β::Real, yr::V, yi::V) where {V<:Vec} = (V(β) * yr, V(β) * yi)
@inline function split_scale(β::Complex, yr::V, yi::V) where {V<:Vec}
    βr, βi = V(real(β)), V(imag(β))
    return (fma(-βi, yi, βr * yr), fma(βi, yr, βr * yi))
end
@inline split_axpy(α::Real, xr::V, xi::V, yr::V, yi::V) where {V<:Vec} =
    (fma(V(α), xr, yr), fma(V(α), xi, yi))
@inline function split_axpy(α::Complex, xr::V, xi::V, yr::V, yi::V) where {V<:Vec}
    αr, αi = V(real(α)), V(imag(α))
    return (fma(αr, xr, fma(-αi, xi, yr)), fma(αr, xi, fma(αi, xr, yi)))
end

# The loops are inlined into `gemv_kernel!`, where the addresses are made,
# so that they are values in registers: a `ColumnAddress` argument is passed
# by reference, and the compiler reloads its fields after each store.

# The 'N' form: blocks of U vectors of W rows, then blocks of U ÷ 2, U ÷ 4,
# ..., 1 vectors, then vectors of halving width.
@inline function gemv_n!(::Val{W}, ::Val{U}, lay::Layout, α::Number, A, x, β::Number, y,
                         m::Int, n::Int) where {W,U}
    i = 1
    while i + U * W - 1 <= m
        gemv_n_block!(Val(W), Val(U), lay, α, A, x, β, y, i, n)
        i += U * W
    end
    i = gemv_n_vectors!(Val(W), Val(U ÷ 2), lay, α, A, x, β, y, i, m, n)
    gemv_n_rows!(Val(W ÷ 2), lay, α, A, x, β, y, i, m, n)
    return nothing
end
@inline gemv_n_vectors!(::Val{W}, ::Val{0}, ::Layout, α, A, x, β, y, i::Int, m::Int,
                         n::Int) where {W} = i
# Blocks of R vectors while they fit, then of R ÷ 2, ...: for a U that is
# not a power of two, such as 3, a size takes more than one block.
@inline function gemv_n_vectors!(::Val{W}, ::Val{R}, lay::Layout, α, A, x, β, y, i::Int,
                                 m::Int, n::Int) where {W,R}
    while i + R * W - 1 <= m
        gemv_n_block!(Val(W), Val(R), lay, α, A, x, β, y, i, n)
        i += R * W
    end
    return gemv_n_vectors!(Val(W), Val(R ÷ 2), lay, α, A, x, β, y, i, m, n)
end
@inline gemv_n_rows!(::Val{0}, ::Layout, α, A, x, β, y, i::Int, m::Int, n::Int) = nothing
@inline function gemv_n_rows!(::Val{w}, lay::Layout, α, A, x, β, y, i::Int, m::Int,
                              n::Int) where {w}
    if i + w - 1 <= m
        gemv_n_block!(Val(w), Val(1), lay, α, A, x, β, y, i, n)
        i += w
    end
    return gemv_n_rows!(Val(w ÷ 2), lay, α, A, x, β, y, i, m, n)
end

# Rows i, ..., i + R w - 1 of y, all n columns. Real type.
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, α::Real, A,
                               x::VecLike{<:Real}, β::Real, y, i::Int, n::Int) where {w,R}
    T = eltype(A)
    V = Vec{w,T}
    accs = ntuple(_ -> zero(V), Val(R))
    @inbounds for j in 1:n
        accs = gemv_n_step(accs, lay, A, V(x[j]), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y, i + (r - 1) * w, accs[r])
    end
    return nothing
end
@inline function gemv_n_step(accs::NTuple{R,V}, lay::Layout, A, xj::V, i::Int,
                             j::Int) where {R,w,V<:Vec{w}}
    return ntuple(@inline(r -> fma(aget(lay, V, A, i + (r - 1) * w, j), xj, accs[r])),
                  Val(R))
end
# Complex type: vectors of real and imaginary parts per row vector.
@inline function gemv_n_block!(::Val{w}, ::Val{R}, lay::Layout, α::Number, A,
                               x::VecLike{<:Complex}, β::Number, y, i::Int,
                               n::Int) where {w,R}
    Rt = real(eltype(A))
    V = Vec{w,Rt}
    res = ntuple(_ -> zero(V), Val(R))
    ims = ntuple(_ -> zero(V), Val(R))
    @inbounds for j in 1:n
        xj = x[j]
        res, ims = gemv_n_step(res, ims, lay, A, V(real(xj)), V(imag(xj)), i, j)
    end
    for r in 1:R
        store_block!(lay, Val(w), α, β, y, i + (r - 1) * w, res[r], ims[r])
    end
    return nothing
end
@inline function gemv_n_step(res::NTuple{R,V}, ims::NTuple{R,V}, lay::Layout, A, xr::V,
                             xi::V, i::Int, j::Int) where {R,w,V<:Vec{w}}
    pairs = ntuple(@inline(r -> begin
                               ar, ai = asget(lay, V, A, i + (r - 1) * w, j)
                               split_fma(Val(false), res[r], ims[r], ar, ai, xr, xi)
                           end), Val(R))
    return (map(first, pairs), map(last, pairs))
end

# The 'T' and 'C' forms: groups of U columns of the stored matrix, then
# single columns. The stored matrix has m rows, the length of x, and n
# columns, the length of y.
@inline function gemv_t!(::Val{W}, ::Val{U}, lay::Layout, flag::OpFlag, α::Number, A, x,
                         β::Number, y, m::Int, n::Int) where {W,U}
    j = 1
    while j + U - 1 <= n
        gemv_t_group!(Val(W), Val(U), lay, flag, α, A, x, β, y, m, j)
        j += U
    end
    while j <= n
        gemv_t_group!(Val(W), Val(1), lay, flag, α, A, x, β, y, m, j)
        j += 1
    end
    return nothing
end

# Columns j, ..., j + C - 1: the inner product of each with x by one vector
# accumulator and a scalar tail, as `vdot` with U = 1, then the store.
@inline function gemv_t_group!(::Val{W}, ::Val{C}, lay::Layout, flag::OpFlag, α::Real, A,
                               x::VecLike{<:Real}, β::Real, y, m::Int, j::Int) where {W,C}
    T = eltype(A)
    V = Vec{W,T}
    accs = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            accs = gemv_t_step(accs, lay, A, vget(lay, V, x, i), i, j)
            i += W
        end
        sums = map(hsum, accs)
        tails = ntuple(_ -> zero(T), Val(C))
        while i <= m
            tails = gemv_t_tail(tails, A, x[i], i, j)
            i += 1
        end
        for c in 1:C
            s = sums[c] + tails[c]
            t = iszero(β) ? -zero(T) : scale(β, y[j + c - 1])
            y[j + c - 1] = fma_axpy(α, s, t)
        end
    end
    return nothing
end
@inline function gemv_t_step(accs::NTuple{C,V}, lay::Layout, A, xv::V, i::Int,
                             j::Int) where {C,V<:Vec}
    return ntuple(@inline(c -> fma(aget(lay, V, A, i, j + c - 1), xv, accs[c])), Val(C))
end
@inline function gemv_t_tail(tails::NTuple{C,T}, A, xi::T, i::Int, j::Int) where {C,T}
    return ntuple(@inline(c -> fma(@inbounds(A[i, j + c - 1]), xi, tails[c])), Val(C))
end
@inline function gemv_t_group!(::Val{W}, ::Val{C}, lay::Layout, flag::OpFlag, α::Number, A,
                               x::VecLike{<:Complex}, β::Number, y, m::Int,
                               j::Int) where {W,C}
    T = eltype(A)
    V = Vec{W,real(T)}
    conj_a = Val(flag isa ConjTrans)
    res = ntuple(_ -> zero(V), Val(C))
    ims = ntuple(_ -> zero(V), Val(C))
    i = 1
    @inbounds begin
        while i + W - 1 <= m
            xr, xi = sget(lay, V, x, i)
            res, ims = gemv_t_step(conj_a, res, ims, lay, A, xr, xi, i, j)
            i += W
        end
        sums = complex_sums(res, ims)
        tails = ntuple(_ -> zero(T), Val(C))
        while i <= m
            tails = gemv_t_tail(flag, tails, A, x[i], i, j)
            i += 1
        end
        for c in 1:C
            s = sums[c] + tails[c]
            t = iszero(β) ? -zero(T) : scale(β, y[j + c - 1])
            y[j + c - 1] = fma_axpy(α, s, t)
        end
    end
    return nothing
end
# The lane sums of the accumulators as complex numbers. A function of its
# own: a closure over the accumulators, which the loop reassigns, would box
# them.
@inline complex_sums(res::Tuple{V,Vararg{V}}, ims::Tuple{V,Vararg{V}}) where {V<:Vec} =
    ntuple(@inline(c -> complex(hsum(res[c]), hsum(ims[c]))), Val(length(res)))
@inline function gemv_t_step(conj_a::Val, res::NTuple{C,V}, ims::NTuple{C,V}, lay::Layout,
                             A, xr::V, xi::V, i::Int, j::Int) where {C,V<:Vec}
    pairs = ntuple(@inline(c -> begin
                               ar, ai = asget(lay, V, A, i, j + c - 1)
                               split_fma(conj_a, res[c], ims[c], ar, ai, xr, xi)
                           end), Val(C))
    return (map(first, pairs), map(last, pairs))
end
@inline function gemv_t_tail(flag::OpFlag, tails::NTuple{C,T}, A, xi::T, i::Int,
                             j::Int) where {C,T}
    return ntuple(@inline(c -> fma_dot(tails[c], op_conj(flag, @inbounds(A[i, j + c - 1])),
                                       xi)), Val(C))
end

"""
    GEMV_COLUMNS_BYTES = 2^20

The size of the stored matrix from which the `'N'` form of the vectorized
`gemv!` takes the column form, which streams the columns of `A` and keeps
the accumulators in `y` or in a workspace: 1 MiB. On a Xeon W-2145 the
column form took 1.1 to 1.8 times the time of the blocks for Float64
matrices of 512 KB and less and the same time from 2 MB, and 0.9 of the
time for ComplexF64 matrices of 64 KB and more; from 8 MB with eight
concurrent callers, whose matrices no longer share the last-level cache,
the blocks ran at half the bandwidth of the column form. The choice
changes only the speed.
"""
const GEMV_COLUMNS_BYTES = 2^20

"""
    GEMV_COLUMNS_MIN = 32

The number of columns from which the `'N'` form of the vectorized `gemv!`
takes the column form: with fewer columns the blocks read as many
sequential streams as columns, which the hardware prefetches, and the
blocks were faster for a memory-resident matrix of 8 and 16 columns on a
Xeon W-2145 and slower from 32. The choice changes only the speed.
"""
const GEMV_COLUMNS_MIN = 32

"""
    workspace_address(T, ws::Workspace) -> Contiguous{T}

The first address at a 64-byte boundary in `ws` as a unit-stride vector of
elements of type `T`, which the caller keeps alive with `GC.@preserve`. The
checked size of `gemv_workspace_size` leaves room for the elements after it.
"""
@inline function workspace_address(::Type{T}, ws::Workspace) where {T}
    p = pointer(ws, 1)
    return Contiguous{T}(Ptr{T}(p + aligned_offset(UInt(p), 64)))
end

# The column form: the accumulators `acc`, which are y itself with β == 0
# and a workspace otherwise, zeroed; groups of C columns added to all of
# them, single columns after the last group; then y = fma_axpy(α, acc,
# scale(β, y)), with -0.0 in place of β*y when the accumulators are y.
# Unit-stride layout only.
@inline function gemv_n_columns!(::Val{W}, ::Val{C}, lay::UnitStride, α::Number, A, x, acc,
                                 m::Int, n::Int, β::Number=false, y=acc) where {W,C}
    T = eltype(A)
    foreach_vector(@inline((v, i) -> fill_step!(lay, v, zero(T), acc, i)),
                   Vectorized{W,C}(), m)
    j = 1
    while j + C - 1 <= n
        gemv_columns_group!(Val(W), Val(C), lay, A, x, acc, m, j)
        j += C
    end
    while j <= n
        gemv_columns_group!(Val(W), Val(1), lay, A, x, acc, m, j)
        j += 1
    end
    foreach_vector(@inline((v, i) -> gemv_store_step!(lay, v, α, acc, β, y, i)),
                   Vectorized{W,C}(), m)
    return nothing
end
# The store of the w elements at i: y[i] = fma_axpy(α, acc[i], scale(β, y[i]))
# with -0.0 in place of β*y[i] when β == 0.
@inline function gemv_store_step!(lay::Layout, ::Val{w}, α::Number, acc::VecLike{T},
                                  β::Number, y, i::Int) where {w,T}
    if w == 1
        @inbounds begin
            t = iszero(β) ? -zero(T) : scale(β, y[i])
            y[i] = fma_axpy(α, acc[i], t)
        end
    elseif T <: Real
        store_block!(lay, Val(w), α, β, y, i, vget(lay, Vec{w,T}, acc, i))
    else
        store_block!(lay, Val(w), α, β, y, i, sget(lay, Vec{w,real(T)}, acc, i)...)
    end
    return nothing
end
# Columns j, ..., j + C - 1 added to y, each vector of y by the C columns in
# order, then the elements after the last full vector one at a time.
@inline function gemv_columns_group!(::Val{W}, ::Val{C}, lay::UnitStride, A,
                                     x::VecLike{T}, y, m::Int, j::Int) where {W,C,T<:Real}
    V = Vec{W,T}
    xs = ntuple(@inline(c -> V(@inbounds(x[j + c - 1]))), Val(C))
    i = 1
    @inbounds while i + W - 1 <= m
        yput!(lay, y, i, gemv_columns_step(vget(lay, V, y, i), lay, A, xs, i, j))
        i += W
    end
    @inbounds while i <= m
        yi = y[i]
        for c in 1:C
            yi = fma_dot(yi, A[i, j + c - 1], x[j + c - 1])
        end
        y[i] = yi
        i += 1
    end
    return nothing
end
@inline function gemv_columns_step(yv::V, lay::Layout, A, xs::NTuple{C,V}, i::Int,
                                   j::Int) where {C,V<:Vec}
    for c in 1:C
        yv = fma(aget(lay, V, A, i, j + c - 1), xs[c], yv)
    end
    return yv
end
@inline function gemv_columns_group!(::Val{W}, ::Val{C}, lay::UnitStride, A,
                                     x::VecLike{Complex{R}}, y, m::Int,
                                     j::Int) where {W,C,R}
    V = Vec{W,R}
    xrs = ntuple(@inline(c -> V(real(@inbounds(x[j + c - 1])))), Val(C))
    xis = ntuple(@inline(c -> V(imag(@inbounds(x[j + c - 1])))), Val(C))
    i = 1
    @inbounds while i + W - 1 <= m
        yr, yi = sget(lay, V, y, i)
        ysput!(lay, y, i, gemv_columns_step(yr, yi, lay, A, xrs, xis, i, j)...)
        i += W
    end
    @inbounds while i <= m
        yi = y[i]
        for c in 1:C
            yi = fma_dot(yi, A[i, j + c - 1], x[j + c - 1])
        end
        y[i] = yi
        i += 1
    end
    return nothing
end
@inline function gemv_columns_step(yr::V, yi::V, lay::Layout, A, xrs::NTuple{C,V},
                                   xis::NTuple{C,V}, i::Int, j::Int) where {C,V<:Vec}
    for c in 1:C
        ar, ai = asget(lay, V, A, i, j + c - 1)
        yr, yi = split_fma(Val(false), yr, yi, ar, ai, xrs[c], xis[c])
    end
    return (yr, yi)
end

rounding_depth(f::typeof(gemv!), alg::Streaming, ::Type{T}, m::Integer,
               k::Integer) where {T<:Number} =
    rounding_depth(f, loop_algorithm(alg), T, m, k)
underflow_weight(f::typeof(gemv!), alg::Streaming, ::Type{T}, α::Number, m::Integer,
                 k::Integer) where {T<:Number} =
    underflow_weight(f, loop_algorithm(alg), T, α, m, k)

function rounding_depth(f::typeof(gemv!), ::Vectorized{W,U}, ::Type{T}, m::Integer,
                        k::Integer) where {W,U,T<:Number}
    reference = rounding_depth(f, Reference(), T, m, k)
    (m == 0 || k == 0) && return reference
    store = T <: Complex ? 2 : 1
    return max(reference, rounding_depth(dotc, Vectorized{W,1}(), T, k) + store)
end

underflow_weight(f::typeof(gemv!), ::Vectorized, ::Type{T}, α::Number, m::Integer,
                 k::Integer) where {T<:Number} =
    underflow_weight(f, Reference(), T, α, m, k)
