# Side 'R' with a vectorized algorithm: the column form of the same order.
# Column j of the product accumulates `op(A)[p, j]` times column p of B for
# p from the diagonal outward, each element from positive zero with
# `fma_dot`, the operations of the reference trmv! on the rows; the
# columns run from the last for an upper op(A) and from the first for a
# lower one, so that every input column is still unread, and the diagonal
# term is accumulated first, in place. A real type takes the kernel of
# axpy! for the off-diagonal terms, whose element is the same `fma`; the
# kernel, unlike the entry point, has no quick return for a zero element of
# A, so that a zero times an infinity of B gives NaN, as in the reference.
# For B of unit stride, groups of `trmm_columns(T)` output columns in this order
# run first (`trmm_right_group!`): blocks of rows of the group accumulate all
# their terms in registers, in the order of the column form, and are stored
# after them, so that the columns of the group that are inputs of the others
# are read before they are written, and each column of B is read once per
# block of rows of a group instead of once per output column.
@noinline function trmm_right!(alg::Vectorized{W}, upper::Bool, fa::OpFlag, unit::Bool,
                               α::Number, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int) where {W}
    T = eltype(B)
    R = real(T)
    opupper = !op_lower(upper, fa)
    g = 0
    if layout(B) isa UnitStride
        g = trmm_right_groups!(Val(W), trmm_columns(T), opupper, fa, unit, A, B, m, n)
        if !exact_one(α)
            for q in 1:g
                y = view(B, :, opupper ? n - q + 1 : q)
                scal_kernel!(alg, layout(y), α, y, m)
            end
        end
    end
    @inbounds for j in (opupper ? ((n - g):-1:1) : ((g + 1):n))
        d = unit ? one(R) : op_widened(fa, R, A, j, j)
        y = view(B, :, j)
        @simd for i in 1:m
            y[i] = fma_dot(zero(T), d, y[i])
        end
        for p in (opupper ? ((j - 1):-1:1) : ((j + 1):n))
            a = op_widened(fa, R, A, p, j)
            x = view(B, :, p)
            if T <: Real
                axpy_kernel!(alg, layout(x, y), a, x, y, m)
            else
                @simd for i in 1:m
                    y[i] = fma_dot(y[i], a, x[i])
                end
            end
        end
        exact_one(α) || scal_kernel!(alg, layout(y), α, y, m)
    end
    return nothing
end

# The elements of op(A) for the right groups, which read A by its address.
@inline op_widened(::NoTrans, ::Type{R}, A::ColumnAddress, i::Integer,
                   j::Integer) where {R} = widen_to(R, A[i, j])
@inline op_widened(flag::Union{Trans,ConjTrans}, ::Type{R}, A::ColumnAddress, i::Integer,
                   j::Integer) where {R} = op_conj(flag, widen_to(R, A[j, i]))

# The groups of NR output columns of the right product, in the order of the
# columns; returns the number of columns they cover. The groups read A by its
# address and strides, so that its array types share the group kernels; an
# A of the generic layout leaves every column to the column form.
function trmm_right_groups!(::Val{W}, ::Val{NR}, opupper::Bool, fa::OpFlag, unit::Bool,
                            A::AbstractMatrix, B::AbstractMatrix{T}, m::Int,
                            n::Int) where {W,NR,T}
    layout(A) isa GenericLayout && return 0
    groups = (n ÷ NR) * NR
    GC.@preserve A B trmm_right_blocks!(Val(W), Val(NR), opupper, fa, unit, ColumnAddress(A),
                                        ColumnAddress(B), m, n, groups)
    return groups
end
function trmm_right_blocks!(::Val{W}, ::Val{NR}, opupper::Bool, fa::OpFlag, unit::Bool,
                            a::ColumnAddress, b::ColumnAddress, m::Int, n::Int,
                            groups::Int) where {W,NR}
    for i0 in 1:TRMM_RIGHT_ROWS:m
        i1 = min(i0 + TRMM_RIGHT_ROWS - 1, m)
        for g in 0:NR:(groups - 1)
            js = group_columns(Val(NR), opupper, n, g)
            if unit
                trmm_right_group!(Val(W), Val(true), opupper, fa, a, b, i0, i1, js, n)
            else
                trmm_right_group!(Val(W), Val(false), opupper, fa, a, b, i0, i1, js, n)
            end
        end
    end
    return nothing
end
# The rows of B that the groups take before the next rows: blocks of rows
# stay in cache across the groups of columns.
const TRMM_RIGHT_ROWS = 256
@inline group_columns(::Val{NR}, opupper::Bool, n::Int, g::Int) where {NR} =
    ntuple(@inline(r -> opupper ? n - g - r + 1 : g + r), Val(NR))

# The output columns js of the right product, in the order of the columns:
# for each block of R W rows, then a block of the full vectors left, then a
# vector of the rows left by masked loads and stores, the diagonal term of
# each column, then the terms of the columns p from the diagonal outward,
# those of column js[r] for p before it in the order (`trmm_term`), with the
# operations of the column form, then the stores. A block of R vectors of
# rows shares each element of op(A) among R vectors. The lanes after the
# rows left compute on zeros and are not stored.
@noinline function trmm_right_group!(::Val{W}, unit::Val, opupper::Bool, fa::OpFlag,
                                     A::ColumnAddress, b::ColumnAddress{T}, i0::Int,
                                     i1::Int, js::NTuple{NR,Int}, n::Int) where {W,NR,T}
    R = real(T)
    VR = trmm_right_vectors(T)
    ds = ntuple(@inline(r -> trmm_diagonal(unit, fa, R, A, js[r])), Val(NR))
    ps = opupper ? ((js[1] - 1):-1:1) : ((js[1] + 1):n)
    i = i0
    while i + VR * W - 1 <= i1
        trmm_right_block!(Val(W), Val(VR), opupper, fa, A, b, i, ps, js, ds)
        i += VR * W
    end
    # The full vectors left, fewer than VR, in one block, which loads each
    # element of op(A) once for all of them.
    k = (i1 - i + 1) ÷ W
    if VR > 3 && k == 3
        trmm_right_block!(Val(W), Val(3), opupper, fa, A, b, i, ps, js, ds)
    elseif VR > 2 && k == 2
        trmm_right_block!(Val(W), Val(2), opupper, fa, A, b, i, ps, js, ds)
    elseif k == 1
        trmm_right_block!(Val(W), Val(1), opupper, fa, A, b, i, ps, js, ds)
    end
    i += k * W
    i <= i1 && trmm_right_block!(Val(W), Val(1), opupper, fa, A, b, i, ps, js, ds, i1 - i + 1)
    return nothing
end
# The vectors of rows per block: 4 for a real and 2 for a complex type, so
# that the accumulators of 4 columns and the loads of a step fit 32 vector
# registers. Their number changes the speed and not the bits.
trmm_right_vectors(::Type{T}) where {T} = T <: Complex ? 2 : 4

# With `rows`, a block of one vector of which only the first `rows` lanes
# are rows of B.
@inline function trmm_right_block!(::Val{W}, ::Val{VR}, opupper::Bool, fa::OpFlag,
                                   A::ColumnAddress, b::ColumnAddress, i::Int,
                                   ps::AbstractRange, js::NTuple{NR,Int}, ds::Tuple,
                                   rows::Union{Nothing,Int}=nothing) where {W,VR,NR}
    accs = ntuple(@inline(s -> trmm_block_start(Val(W), b, i + (s - 1) * W, js, ds, rows)),
                  Val(VR))
    # The first NR - 1 steps have terms for only part of the column group.
    # Advance p by the range step explicitly; every later step updates the
    # whole group without indexing the range again.
    head = min(NR - 1, length(ps))
    p, δ = first(ps), step(ps)
    for _ in 1:head
        accs = trmm_block_steps(Val(W), opupper, fa, A, b, i, p, js, accs, rows)
        p += δ
    end
    for _ in (head + 1):length(ps)
        accs = trmm_block_steps(Val(W), nothing, fa, A, b, i, p, js, accs, rows)
        p += δ
    end
    for s in 1:VR
        trmm_block_store!(b, i + (s - 1) * W, js, accs[s], rows)
    end
    return nothing
end
@inline trmm_diagonal(::Val{true}, fa::OpFlag, ::Type{R}, A::ColumnAddress, j::Int) where {R} =
    one(R)
@inline trmm_diagonal(::Val{false}, fa::OpFlag, ::Type{R}, A::ColumnAddress, j::Int) where {R} =
    op_widened(fa, R, A, j, j)
# Whether column j has the term of column p: p before j in the order, for
# every column with `nothing`.
@inline trmm_term(opupper::Bool, p::Int, j::Int) = opupper ? p < j : p > j
@inline trmm_term(::Nothing, p::Int, j::Int) = true

# The vectors of rows i, ..., i + W - 1 of the columns js: the diagonal
# terms from zero, the terms of a step, and the stores. A step loads each
# element of op(A) once for the R vectors of a block. With `rows`, the loads
# read the first `rows` lanes and give zeros in the others, and the stores
# write those lanes only.
@inline right_rows(::Type{V}, b::ColumnAddress{<:Real}, i::Int, j::Int, ::Nothing) where {V} =
    aget(UnitStride(), V, b, i, j)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Real}, i::Int, j::Int, rows::Int) where {V} =
    aget_partial(V, b, i, j, rows)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Complex}, i::Int, j::Int,
                   ::Nothing) where {V} = asget(UnitStride(), V, b, i, j)
@inline right_rows(::Type{V}, b::ColumnAddress{<:Complex}, i::Int, j::Int,
                   rows::Int) where {V} = asget_partial(V, b, i, j, rows)
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                  ds::Tuple, rows::Union{Nothing,Int}) where {W,NR,T<:Real}
    V = Vec{W,T}
    return ntuple(@inline(r -> fma(V(ds[r]), right_rows(V, b, i, js[r], rows), zero(V))),
                  Val(NR))
end
@inline function trmm_block_start(::Val{W}, b::ColumnAddress{Complex{F}}, i::Int,
                                  js::NTuple{NR,Int}, ds::Tuple,
                                  rows::Union{Nothing,Int}) where {W,NR,F}
    V = Vec{W,F}
    return ntuple(Val(NR)) do r
        @inline
        xr, xi = right_rows(V, b, i, js[r], rows)
        d = ds[r]
        d isa Real && return (fma(V(d), xr, zero(V)), fma(V(d), xi, zero(V)))
        return split_fma(Val(false), zero(V), zero(V), V(real(d)), V(imag(d)), xr, xi)
    end
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::ColumnAddress, b::ColumnAddress{T}, i::Int, p::Int,
                                  js::NTuple{NR,Int}, accs::NTuple{VR,Tuple},
                                  rows::Union{Nothing,Int}) where {W,NR,VR,T<:Real}
    V = Vec{W,T}
    xs = ntuple(@inline(s -> right_rows(V, b, i + (s - 1) * W, p, rows)), Val(VR))
    as = ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                             V(@inbounds(op_widened(fa, T, A, p, js[r]))) : zero(V)), Val(NR))
    return ntuple(@inline(s -> ntuple(@inline(r -> trmm_term(opupper, p, js[r]) ?
                                                   fma(as[r], xs[s], accs[s][r]) :
                                                   accs[s][r]), Val(NR))), Val(VR))
end
@inline function trmm_block_steps(::Val{W}, opupper::Union{Bool,Nothing}, fa::OpFlag,
                                  A::ColumnAddress, b::ColumnAddress{Complex{F}}, i::Int,
                                  p::Int, js::NTuple{NR,Int}, accs::NTuple{VR,Tuple},
                                  rows::Union{Nothing,Int}) where {W,NR,VR,F}
    V = Vec{W,F}
    xs = ntuple(@inline(s -> right_rows(V, b, i + (s - 1) * W, p, rows)), Val(VR))
    as = ntuple(Val(NR)) do r
        @inline
        trmm_term(opupper, p, js[r]) || return (zero(V), zero(V))
        a = @inbounds op_widened(fa, F, A, p, js[r])
        return (V(real(a)), V(imag(a)))
    end
    return ntuple(Val(VR)) do s
        @inline
        ntuple(Val(NR)) do r
            @inline
            trmm_term(opupper, p, js[r]) || return accs[s][r]
            return split_fma(Val(false), accs[s][r][1], accs[s][r][2], as[r][1], as[r][2],
                             xs[s][1], xs[s][2])
        end
    end
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, ::Nothing) where {NR,T<:Real}
    for r in 1:NR
        yput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r])
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, ::Nothing) where {NR,T<:Complex}
    for r in 1:NR
        ysput!(UnitStride(), Contiguous{T}(pointer(b, 1, js[r])), i, accs[r]...)
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, rows::Int) where {NR,T<:Real}
    for r in 1:NR
        store_rows(accs[r], pointer(b, i, js[r]), rows)
    end
    return nothing
end
@inline function trmm_block_store!(b::ColumnAddress{T}, i::Int, js::NTuple{NR,Int},
                                   accs::Tuple, rows::Int) where {NR,T<:Complex}
    for r in 1:NR
        store_rows(interleave(accs[r]...), Ptr{real(T)}(pointer(b, i, js[r])), 2rows)
    end
    return nothing
end
@inline store_rows(v::Vec{N}, p::Ptr, rows::Int) where {N} =
    store_lanes(v, p, lane_mask(Val(N), rows))
