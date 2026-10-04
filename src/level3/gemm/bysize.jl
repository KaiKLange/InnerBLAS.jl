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
# The thresholds follow the unpacked driver, which the packed driver
# replaces. Its tiles run down the rows of C, or of transpose(C) when both
# operands are transposed, and it reads the panels of A again for every group
# of NR columns; packing copies each element of op(B) once for all the rows,
# so it needs many rows, and it pays for few columns or a short inner
# dimension once the rows are many. On a Xeon W-2145 with the default tiles
# (`doc/measurements/gemm_bysize_skylake-avx512_20261004`), the packed driver
# took 0.15 to 1.04 of the time of the unpacked one for the products that the
# defaults pack: `DEFAULT_PACK_MIN_ROWS = 64`, `DEFAULT_PACK_MIN_DIM = 16` and
# `DEFAULT_PACK_MIN_WORK = 64^3`. With fewer rows it took up to 2.9 times as
# long, and with two small dimensions, such as 64 × 16 × 64 with `A*B`, up
# to 1.2 times. With `transpose(A)*B` and with both operands transposed the
# packed driver was the faster at most of the shapes that the thresholds
# leave to the unpacked driver, by up to 3.1 times: the thresholds are those
# of `A*B` for every pair of flags.

# Whether a product of m × k by k × n takes the packed algorithm of `alg`
# when the call has a workspace: `rows` along the tiles and `cols` across.
@inline function packs(alg::BySize, rows::Integer, cols::Integer, k::Integer)
    return rows >= alg.min_rows && cols >= alg.min_dim && k >= alg.min_dim &&
           Int128(rows) * cols * k >= alg.min_work
end
@inline packs(alg::BySize, fa::OpFlag, fb::OpFlag, m::Integer, n::Integer, k::Integer) =
    fa isa NoTrans || fb isa NoTrans ? packs(alg, m, n, k) : packs(alg, n, m, k)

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
