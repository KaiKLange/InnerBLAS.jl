# The algorithm of `gemm!` that chooses the packed driver for large products
# (`BySize`, implementation plan, section 3.9).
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
# them and inner dimension `k` reaches the threshold `t`.
@inline function packs(t::PackThreshold, rows::Integer, cols::Integer, k::Integer)
    return rows >= t.rows && cols >= t.cols && k >= t.k &&
           (t.work == 0 || (rows > 0 && cols > 0 && k >= cld(cld(t.work, rows), cols)))
end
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
    return length(ws) >= gemm_workspace_size(T, m, n, k, alg.packed)
end
# Whether it does with some pair of flags: the products that need a workspace.
@inline packs_some(alg::BySize, m::Integer, n::Integer, k::Integer) =
    packs(alg.a_columns, m, n, k) || packs(alg.a_rows, m, n, k) || packs(alg.both, n, m, k)

@noinline function gemm_kernel!(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing})
    if ws !== nothing &&
       (packs(alg, fa, fb, m, n, k) || packs_strided(alg, ws, A, B, C, m, n, k))
        gemm_kernel!(alg.packed, lay, fa, fb, α, A, B, β, C, m, n, k, ws)
    else
        gemm_unpacked_blocks!(alg.unpacked, alg.packed.kc, lay, fa, fb, α, A, B, β, C, m,
                              n, k)
    end
    return nothing
end

rounding_depth(f::typeof(gemm!), alg::BySize, ::Type{T}, m::Integer, n::Integer,
               k::Integer) where {T<:Number} = rounding_depth(f, alg.packed, T, m, n, k)
underflow_weight(f::typeof(gemm!), alg::BySize, ::Type{T}, α::Number, m::Integer,
                 n::Integer, k::Integer) where {T<:Number} =
    underflow_weight(f, alg.packed, T, α, m, n, k)
