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
# The thresholds follow the form of the unpacked driver that the packed driver
# replaces (`pack_thresholds`). Packing copies each element of op(B) once for
# all the rows of the tiles, so it needs enough of them; how many depends on
# what the unpacked driver does with A. With A by columns it reads A as
# vectors and is fast, and packing paid from 64 rows, 16 columns and `64^3`
# multiply-adds; with A by rows it reads A one element at a time, and packing
# paid from 16 rows; with both operands transposed it paid from 32 rows once
# the columns filled a micro-panel. On a Xeon W-2145 with the default tiles
# (`doc/measurements/gemm_thresholds_skylake-avx512_20261005`), the defaults
# took 1.00 to 1.02 times the time of the faster driver at the mean of the
# measured shapes, against up to 1.30 with the thresholds of A by columns for
# every form.

# Whether a product with `rows` rows along the tiles, `cols` columns across
# them and inner dimension `k` reaches the threshold `t`.
@inline function packs(t::PackThreshold, rows::Integer, cols::Integer, k::Integer)
    return rows >= t.rows && cols >= t.cols && k >= t.k &&
           Int128(rows) * cols * k >= t.work
end
# Whether a product of m × k by k × n with the flags fa and fb takes the packed
# algorithm of `alg` when the call has a workspace.
@inline function packs(alg::BySize, fa::OpFlag, fb::OpFlag, m::Integer, n::Integer,
                       k::Integer)
    fa isa NoTrans && return packs(alg.a_columns, m, n, k)
    fb isa NoTrans && return packs(alg.a_rows, m, n, k)
    return packs(alg.both, n, m, k)
end
# Whether it does with some pair of flags: the products that need a workspace.
@inline packs_some(alg::BySize, m::Integer, n::Integer, k::Integer) =
    packs(alg.a_columns, m, n, k) || packs(alg.a_rows, m, n, k) || packs(alg.both, n, m, k)

@noinline function gemm_kernel!(alg::BySize, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing})
    if ws !== nothing && packs(alg, fa, fb, m, n, k)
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
