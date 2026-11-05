# The algorithm of `gemm!` that chooses the packed driver for large products
# (`BySize`, doc/design.md, section 9).
#
# Evaluation: a product large enough in every direction (`packs`), in a call
# with a workspace, runs the packed driver; every other call runs the unpacked
# driver on the same blocks of `kc` steps of the inner dimension
# (`gemm_unpacked_blocks!`). Both are the reference kernel applied to the
# blocks one after the other, so the choice changes the speed and not the
# bits, and a call gives the same bits with and without a workspace.
#
# An operand without unit-stride columns, which the unpacked driver reads by
# the reference loops, takes the packed driver at every size when the
# workspace holds its packed blocks (`packs_strided`): at order 16 a Float64
# product with a strided A took 1.1 us packed against 2.4 us.
#
# The thresholds follow the form of the unpacked driver that the packed driver
# replaces (GEMM_THRESHOLDS). Packing reuses a copy of op(B) across output
# rows. The crossover depends on tile orientation, row-load blocks, and output
# stores: row panels can use register-transposed blocks, and a both-transposed
# product can transpose its store vectors. The threshold table is measured
# against this blocked unpacked fallback, not a whole-inner-dimension call.

# Whether a product with `rows` rows along the tiles, `cols` columns across
# them and inner dimension `k` reaches the threshold `t`. For `Int`
# dimensions the work test `rows cols k >= work` compares exact `Int128`
# products, the decision of `k >= cld(cld(work, rows), cols)` without its two
# divisions, which cost about 120 ns per left `trsm!` with a workspace on a
# Xeon W-2145: when `rows cols` reaches `work`, any `k >= 1` does; otherwise
# `rows cols` is an `Int` and its product with `k` fits an `Int128`. Other
# integer types, as the workspace queries take, use the divisions.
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
# Whether a product with an operand without unit-stride columns and a strided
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

@noinline function gemm_kernel!(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing})
    if ws !== nothing && copies_a(alg, lay, fa, fb, A, m, n, k, ws)
        gemm_copied_a!(alg, fa, α, A, B, β, C, m, n, k, ws)
    elseif ws !== nothing &&
       (packs(alg, fa, fb, m, n, k) || packs_strided(alg, ws, A, B, C, m, n, k))
        gemm_kernel!(alg.packed, lay, fa, fb, α, A, B, β, C, m, n, k, ws)
    else
        gemm_unpacked_blocks!(alg.unpacked, alg.packed.kc, lay, fa, fb, α, A, B, β, C, m,
                              n, k)
    end
    return nothing
end

# A product with `op(A)` transposed and `B` stored, of a BLAS type with
# unit-stride columns, with at least 128 columns of `C` and 4 per row, at
# least one vector of rows of the real type, an `op(A)` of at most
# `GEMM_COPY_A_BYTES` and no packing for `op(A) = A` (`a_columns`), when the
# workspace holds `op(A)`: the copy of `op(A)` and the unpacked driver of
# `op(A) = A` on it, which give the bits of either driver of `op(A)`
# transposed. The packed driver copies `op(B)` for the few rows of `C`, and
# the unpacked driver of `op(A)` transposed loads the rows of `A` by
# transposes, while the unpacked driver of `op(A) = A` streams the columns
# of `B`: on a Xeon W-2145, products of 8 to 128 rows took 0.33 to 1.07
# times as long, 0.67 to 0.98 times on the geometric mean of each type and
# profile; narrower products, and fewer rows, took up to 4 times as long.
const GEMM_COPY_A_BYTES = 128 * 1024
@inline function copies_a(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                          A::AbstractMatrix{T}, m::Int, n::Int, k::Int,
                          ws::Workspace) where {T}
    return T <: BlasFloat && lay isa UnitStride && !(fa isa NoTrans) && fb isa NoTrans &&
           copy_a_bytes(alg, T, m, n, k) > 0 && length(ws) >= copy_a_bytes(alg, T, m, n, k)
end
# The bytes of the copy of `op(A)` for the shapes that take it, 0 otherwise.
@inline function copy_a_bytes(alg::BySize, ::Type{T}, m::Integer, n::Integer,
                              k::Integer) where {T}
    (is_blas_type(T) && n >= 128 && n >= 4m && m >= DEFAULT_VECTOR_BYTES ÷ sizeof(real(T)) &&
     !packs(alg.a_columns, m, n, k)) || return 0
    bytes = Int128(m) * k * sizeof(T)
    return 0 < bytes <= GEMM_COPY_A_BYTES ? Int(bytes) + 63 : 0
end
@noinline function gemm_copied_a!(alg::BySize, fa::OpFlag, α::DriverScalar,
                                  A::AbstractMatrix{T}, B::AbstractMatrix,
                                  β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                  ws::Workspace) where {T}
    D, _ = workspace_buffer(T, ws, m, k)
    GC.@preserve ws A begin
        copy_transposed!(Val(T <: Complex && fa isa ConjTrans), ColumnAddress(D),
                         ColumnAddress(A), m, k)
    end
    gemm_unpacked_blocks!(alg.unpacked, alg.packed.kc, layout(D, B, C), NoTrans(), NoTrans(),
                          α, D, B, β, C, m, n, k)
    return nothing
end

rounding_depth(f::typeof(gemm!), alg::BySize, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, alg.packed, T, m, n, k)
underflow_weight(f::typeof(gemm!), alg::BySize, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, alg.packed, T, α, m, n, k)
