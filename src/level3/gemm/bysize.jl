# BySize chooses between packed and unpacked GEMM using explicit shape and
# layout thresholds. Both drivers consume identical kc-sized inner blocks,
# so providing a workspace does not change the result.
#
# Packing can also replace scalar fallback loops for strided operands.
# Thresholds are specific to operand orientation because row loads, register
# transposes and output stores change the cost of the unpacked driver.

# Test rows * cols * k against the work threshold without integer overflow.
# For Int dimensions, once rows * cols reaches the threshold, any k >= 1
# suffices; otherwise that product fits Int and its product with k fits
# Int128. Other integer types use nested ceiling division.
@inline function packs(t::PackThreshold, rows::Integer, cols::Integer, k::Integer)
    return rows >= t.rows && cols >= t.cols && k >= t.k &&
           (t.work == 0 || (rows > 0 && cols > 0 && work_reaches(t.work, rows, cols, k)))
end
@inline function work_reaches(work::Int, rows::Int, cols::Int, k::Int)
    rc = widemul(rows, cols)
    rc >= work && return k >= 1
    return widemul(Int(rc), k) >= work
end
@inline work_reaches(work::Int, rows::Integer, cols::Integer, k::Integer) =
    k >= cld(cld(work, rows), cols)
# Whether a product of m × k by k × n with the flags fa and fb takes the packed
# algorithm of `alg` when the call has a workspace.
@inline function packs(alg::BySize, fa::OpFlag, fb::OpFlag, m::Integer, n::Integer,
                       k::Integer)
    fa isa NoTrans && return packs(alg.a_columns, m, n, k)
    fb isa NoTrans && return packs(alg.a_rows, m, n, k)
    return packs(alg.both, n, m, k)
end
# Whether a product with an operand without unit stride down columns and a strided
# `C` takes the packed algorithm: when the workspace holds its packed blocks.
@inline function packs_strided(alg::BySize, ws::Workspace, A::AbstractMatrix{T},
                               B::AbstractMatrix, C::AbstractMatrix, m::Integer,
                               n::Integer, k::Integer) where {T}
    layout(A, B) isa UnitStride && return false
    layout(C) isa GenericLayout && return false
    return length(ws) >= gemm_minimum_workspace(T, m, n, k, alg.packed)
end
# Whether it does with some pair of flags: the products that need a workspace.
@inline packs_some(alg::BySize, m::Integer, n::Integer, k::Integer) =
    packs(alg.a_columns, m, n, k) || packs(alg.a_rows, m, n, k) || packs(alg.both, n, m, k)

# Whether a product with unit-stride columns of `A`, `B` and `C` takes the
# packed algorithm by the strides of its operands: when it reaches the
# `StrideThreshold` of its flags in `alg.strides` and the workspace holds the
# packed blocks. A product below both sizes of the threshold, which most small
# calls are, returns before the strides are read.
@inline function packs_aliased(alg::BySize, ws::Workspace, lay::Layout, fa::OpFlag,
                               fb::OpFlag, A::AbstractMatrix, B::AbstractMatrix, m::Int,
                               n::Int, k::Int)
    lay isa UnitStride || return false
    s = stride_threshold(alg.strides, fa, fb, m, n)
    s === nothing && return false
    t, rows, cols = s
    (packs(t.aliased, rows, cols, k) || packs(t.unaligned, rows, cols, k)) || return false
    return packs_by_strides(alg, ws, lay, fa, fb, A, B, m, n, k)
end
@noinline function packs_by_strides(alg::BySize, ws::Workspace, lay::Layout, fa::OpFlag,
                                    fb::OpFlag, A::AbstractMatrix{T}, B::AbstractMatrix,
                                    m::Int, n::Int, k::Int) where {T}
    return reaches_strides(alg.strides, lay, fa, fb, A, B, m, n, k) &&
           length(ws) >= gemm_minimum_workspace(T, m, n, k, alg.packed)
end
# The threshold of the flags with the rows and columns that it takes, or
# `nothing` for `op(A)` transposed with `op(B) = B`.
@inline stride_threshold(s::GemmStrides, ::NoTrans, ::NoTrans, m::Int, n::Int) = (s.nn, m, n)
@inline stride_threshold(s::GemmStrides, ::NoTrans, ::OpFlag, m::Int, n::Int) = (s.nt, m, n)
@inline stride_threshold(::GemmStrides, ::OpFlag, ::NoTrans, ::Int, ::Int) = nothing
@inline stride_threshold(s::GemmStrides, ::OpFlag, ::OpFlag, m::Int, n::Int) = (s.tt, n, m)
# Whether the product reaches its threshold in `strides`: by the columns of
# `A` for `op(A) = A`, of `A` and `B` for `op(B)` transposed as well, and of
# `B` for both transposed, whose threshold takes the rows and columns of
# `transpose(C)`. Of two operands, the stride with the larger power of two
# and the alignment of both count.
@inline function reaches_strides(strides::GemmStrides, lay::Layout, fa::OpFlag, fb::OpFlag,
                                 A::AbstractMatrix, B::AbstractMatrix, m::Int, n::Int,
                                 k::Int)
    lay isa UnitStride || return false
    if fa isa NoTrans
        fb isa NoTrans &&
            return packs(strides.nn, m, n, k, column_bytes(lay, A),
                         columns_aligned(lay, A))
        a, b = column_bytes(lay, A), column_bytes(lay, B)
        return packs(strides.nt, m, n, k, trailing_zeros(a) >= trailing_zeros(b) ? a : b,
                     columns_aligned(lay, A) && columns_aligned(lay, B))
    end
    fb isa NoTrans && return false
    return packs(strides.tt, n, m, k, column_bytes(lay, B), columns_aligned(lay, B))
end
@inline packs(t::StrideThreshold, rows::Int, cols::Int, k::Int, bytes::Int, aligned::Bool) =
    (packs(t.aliased, rows, cols, k) && spans(k, bytes, t.span)) ||
    (!aligned && packs(t.unaligned, rows, cols, k))

@noinline function gemm_kernel!(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing})
    if ws !== nothing && copies_a(alg, lay, fa, fb, A, m, n, k, ws)
        gemm_copied_a!(alg, fa, α, A, B, β, C, m, n, k, ws)
    elseif ws !== nothing &&
       (packs(alg, fa, fb, m, n, k) || packs_strided(alg, ws, A, B, C, m, n, k) ||
        packs_aliased(alg, ws, lay, fa, fb, A, B, m, n, k))
        gemm_kernel!(alg.packed, lay, fa, fb, α, A, B, β, C, m, n, k, ws)
    else
        gemm_unpacked_blocks!(alg.unpacked, alg.packed.kc, lay, fa, fb, α, A, B, β, C, m,
                              n, k)
    end
    return nothing
end

# For wide outputs with a small transposed A, copy op(A) into the workspace
# and use the stored-A unpacked driver. This reuses the copy across columns
# instead of repeatedly transposing row-load blocks or packing B for only a
# few output rows. The shape and byte limits bound the copy overhead; copying
# preserves values and the driver's blocked arithmetic. A product that
# reaches the threshold `a_copy` of the algorithm takes the copy as the wide
# outputs do, within the same limits.
const GEMM_COPY_A_BYTES = 128 * 1024
@inline function copies_a(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                          A::AbstractMatrix{T}, m::Int, n::Int, k::Int,
                          ws::Workspace) where {T}
    return T <: BlasFloat && lay isa UnitStride && !(fa isa NoTrans) && fb isa NoTrans &&
           copy_a_bytes(alg, T, m, n, k) > 0 && length(ws) >= copy_a_bytes(alg, T, m, n, k)
end
# The bytes of the copy of `op(A)` for the shapes that take it, 0 otherwise.
# The limit of the copy bounds the rows and the steps before their product,
# so that a dimension of any integer type gives a size.
@inline function copy_a_bytes(alg::BySize, ::Type{T}, m::Integer, n::Integer,
                              k::Integer) where {T}
    (is_blas_type(T) && ((n >= 128 && n >= 4m) || packs(alg.a_copy, m, n, k)) &&
     m >= DEFAULT_VECTOR_BYTES ÷ sizeof(real(T)) && !packs(alg.a_columns, m, n, k)) ||
        return 0
    (m <= GEMM_COPY_A_BYTES && k <= GEMM_COPY_A_BYTES) || return 0
    bytes = Int(m) * Int(k) * sizeof(T)
    return 0 < bytes <= GEMM_COPY_A_BYTES ? bytes + 63 : 0
end
@noinline function gemm_copied_a!(alg::BySize, fa::OpFlag, α::DriverScalar,
                                  A::AbstractMatrix{T}, B::AbstractMatrix,
                                  β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                  ws::Workspace) where {T}
    # D holds a pointer into ws. Keep the backing storage alive through the product.
    GC.@preserve ws A begin
        D, _ = workspace_buffer(T, ws, m, k)
        copy_transposed!(Val(T <: Complex && fa isa ConjTrans), ColumnAddress(D),
                         ColumnAddress(A), m, k)
        gemm_unpacked_blocks!(alg.unpacked, alg.packed.kc, layout(D, B, C), NoTrans(),
                              NoTrans(), α, D, B, β, C, m, n, k)
    end
    return nothing
end

rounding_depth(f::typeof(gemm!), alg::BySize, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, alg.packed, T, m, n, k)
underflow_weight(f::typeof(gemm!), alg::BySize, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, alg.packed, T, α, m, n, k)
