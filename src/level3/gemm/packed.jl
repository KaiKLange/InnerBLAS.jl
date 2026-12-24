# The blocked driver of `gemm!` with packing (doc/design.md, sections 8
# and 9): the five loops of Goto and van de Geijn over blocks of `C` and
# of the inner dimension, with the operands copied into micro-panels in the
# order in which the register tiles read them.
#
# Evaluation: for each block of `kc` steps, each element of `C` receives the
# tile's inner product over the steps of the block, from zero in the order of
# `p`, and the store of `gemv!`, `fma(α, s, β*C)`, with `β` for the first
# block and `β = 1` for the later ones, for which `1*C` is exact. These are the
# operations of the reference kernel applied to the blocks one after the
# other, so the results are its bits for every tile, `mc` and `nc`, and depend
# on `kc`. With `kc >= k` they are the bits of the reference kernel.
#
# Loops: blocks of `nc` columns of `C`; in each, blocks of `kc` steps, with
# the block of `op(B)` packed into micro-panels of `NR` columns, `kc × NR`
# stored by rows (a `RowPanel` with `rs = NR`); in each, blocks of `mc` rows,
# with the block of `op(A)` packed into micro-panels of `MR = R W` rows,
# `MR × kc` stored by columns (a `ColumnPanel` with `cs = MR`); in each, the
# micro-panels of `B`, and in each the micro-panels of `A`, the pair handed to
# the traversal of the unpacked driver (`gemm_unpacked!`), which covers a
# partial micro-panel with the tiles of its edges. The tiles of the edges read
# only existing A rows through masks. Column edges normally read all NR
# columns and store only existing columns; on x86-64 the store executes
# nothing at the addresses of the other columns, which lie outside `C`
# (`skips_dead_columns`). An exact edge tile reads only
# the live columns of a six-column panel. Rank-k diagonal
# tiles also read full A micro-panels. Both panels are zero-padded
# (`pad_a!`, `pad_b!`). Zero padding
# prevents unused workspace bits from triggering exceptional arithmetic.
#
# Packing copies values only, so its order changes the speed and not the bits.
# For an operand with columns with unit stride, the whole micro-panels are copied by
# vectors: where the panel and the stored matrix have the same order, a part
# of a column is one vector; where they differ, blocks of `pack_lanes` steps
# are loaded down that many columns of the stored matrix and transposed in
# registers, because reading across its columns, one element per column,
# misses the cache at every column. The micro-panels of a transposed `B` are
# copied `PACK_GROUP` at a time from each column of `B`, so that each column
# is read in a piece of several cache lines. Other layouts, the last partial
# micro-panel and the steps after the last block are read by indexing, one
# element at a time.
#
# Complex types: packing conjugates the operands of the flag `'C'`, so every
# pair of flags takes the one form of the tile's products, and packs `op(A)`
# into micro-panels of separate parts (`SplitPanel`): each step holds the real
# parts of the `MR` rows and then their imaginary parts, which the tile loads
# as vectors without shuffles. `op(B)` keeps its elements
# interleaved, since the tile broadcasts each part. Unit-stride operands are
# packed by vectors as for a real type: the parts of a column of `A` are
# separated by shuffles, and the blocks of `pack_lanes` steps are transposed
# by parts, the real and imaginary parts separately.
#
# A strided `C` whose rows are not contiguous takes the same tiles, which
# load and store its elements one at a time (`OutputPanel`), with the same
# bits; a `C` of the generic layout runs the loops of the reference kernel on
# the same blocks of `kc` steps, with the same bits.

@noinline function gemm_kernel!(alg::Packed{W,R,NR,KU}, lay::Layout, fa::OpFlag, fb::OpFlag,
                                α::DriverScalar, A::AbstractMatrix{T}, B::AbstractMatrix,
                                β::DriverScalar, C::AbstractMatrix, m::Int, n::Int, k::Int,
                                ws::Workspace) where {W,R,NR,KU,T}
    check_vectorized(:gemm!, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    lc = layout(C)
    if T <: BlasFloat && !(lc isa GenericLayout)
        GC.@preserve A B C ws begin
            a, b, acap = gemm_packed_buffers(T, alg, ws, m, n, k)
            αt, βt = tile_scalar(T, α), tile_scalar(T, β)
            if lc isa UnitStride || rows_contiguous_by_type(C)
                c = ColumnPanel{T}(first_address(C), stride(C, 2))
                gemm_packed!(alg, fa, fb, αt, A, B, βt, c, a, b, acap, m, n, k)
            else
                gemm_packed!(alg, fa, fb, αt, A, B, βt, ColumnAddress(C), a, b, acap, m, n,
                             k)
            end
        end
    else
        reference_blocks!(alg.kc, lay, fa, fb, α, A, B, β, C, m, n, k)
    end
    return nothing
end

# `T` is the type of the micro-panels, the compute type; the operands and the
# output have it, or for a widened product a type that it holds. The block of
# op(A) at `a` holds `acap` elements.
function gemm_packed!(alg::Packed{W,R,NR,KU}, fa::OpFlag, fb::OpFlag, α, A::AbstractMatrix,
                      B::AbstractMatrix, β, c::Union{ColumnPanel,ColumnAddress}, a::Ptr{T},
                      b::Ptr{T}, acap::Int, m::Int, n::Int, k::Int) where {W,R,NR,KU,T}
    MR = R * W
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        for (pc, kb, βp) in ProductBlocks(k, alg.kc, β, tile_scalar(T, one(real(T))))
            pack_b!(Val(NR), fb, B, b, pc, jc, kb, nb)
            mc = packed_block_rows(alg, kb, nb, acap)
            ic = 1
            while ic <= m
                mb = min(mc, m - ic + 1)
                pack_a!(Val(MR), fa, A, a, ic, pc, mb, kb)
                gemm_macro!(Val(W), Val(R), Val(NR), Val(KU), kb, α, a, b, βp, c, ic, jc,
                            mb, nb)
                ic += mb
            end
        end
        jc += nb
    end
    return nothing
end

# For a wide output and a short inner block, use spare packing capacity
# for more rows of A. Keep the row count a whole multiple of MR, at least mc,
# and within acap. Longer output-column segments improve locality without
# changing the kc-sized reduction blocks or any sum's arithmetic order.
const PACKED_WIDE_COLUMNS = 96
@inline function packed_block_rows(alg::Packed{W,R}, kb::Int, nb::Int,
                                   acap::Int) where {W,R}
    MR = R * W
    nb < PACKED_WIDE_COLUMNS && return alg.mc
    return max(MR, min(packed_rows(alg, kb), fld(acap, kb * MR) * MR))
end
@inline function packed_rows(alg::Packed{W,R}, kb::Integer) where {W,R}
    kb >= alg.kc && return alg.mc
    MR = R * W
    # mc kc in Int when it fits, as for the parameters of the profiles.
    alg.mc <= typemax(Int) ÷ (2 * alg.kc) &&
        return max(alg.mc, fld(alg.mc * alg.kc, Int(kb) * MR) * MR)
    rows = fld(widemul(alg.mc, alg.kc), widemul(Int(kb), MR)) * MR
    return Int(clamp(rows, alg.mc, typemax(Int) ÷ 2))
end

# The micro-panels of a packed block of `mb` rows of op(A) and `nb` columns of
# op(B) with `kb` steps, onto the tile of C at (ic, jc). The micro-panel of A
# with rows `ir, ...` starts `(ir - 1) kb` elements into the block, the
# micro-panel of B with columns `jr, ...` `(jr - 1) kb` elements.
@inline function gemm_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, kb::Int, α,
                             a::Ptr{T}, b::Ptr{T}, β, c::Union{ColumnPanel,ColumnAddress},
                             ic::Int, jc::Int, mb::Int, nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    jr = 1
    while jr <= nb
        bp = micro_panel(BRows(), b, jr, NR, kb)
        ir = 1
        while ir <= mb
            ap = micro_panel(a_layout(T), a, ir, MR, kb)
            cp = panel_at(c, ic + ir - 1, jc + jr - 1)
            form = TileProduct{false,false,false}()
            rows, live = min(MR, mb - ir + 1), min(NR, nb - jr + 1)
            # Keep the six-column pitch of B. A full vector of rows and four
            # live columns need neither the two dummy sums nor masked stores.
            if Sys.ARCH === :aarch64 && NR == 6 && R == 1 && KU == 1 &&
               c isa ColumnPanel{T} && live == 4 && rows == MR
                gemm_tile!(RegisterTile{W,1,4,1}(), form, kb, α, ap, bp, β, cp)
            elseif (Sys.ARCH === :x86_64 ||
                    (Sys.ARCH === :aarch64 && T === Float64 && W == 8)) &&
                   NR == 6 && R == 1 && KU == 1 &&
                   c isa ColumnPanel{T} && live < 6
                gemm_packed_edge!(Val(W), form, kb, α, ap, bp, β, cp, rows, live)
            else
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), form, kb, α, ap, bp, β,
                               cp, rows, live, true)
            end
            ir += MR
        end
        jr += NR
    end
    return nothing
end

# The last one to five columns of a six-column schedule with a tile of that
# width, for full and partial vectors of rows. The padded tile computes six
# sums and stores the live ones; the exact tile gives the same bits in less
# time with AVX-512 and with AVX2 code (bench/results/2026-12-20_x86_fast_gemm).
# One call site per width keeps every tile a static dispatch. The row driver
# of the tile is called directly: the column driver `gemm_unpacked!` also
# holds the narrow tiles of an unpadded remainder, which no packed panel
# takes and whose widths below one do not end for a compiler that keeps
# that branch.
@inline function gemm_packed_edge!(::Val{W}, form, kb::Int, α, a, b, β, c, rows::Int,
                                   live::Int) where {W}
    if live == 1
        gemm_rows!(Val(W), Val(1), Val(1), Val(1), form, kb, α, a, b, β, c, rows, 1)
    elseif live == 2
        gemm_rows!(Val(W), Val(1), Val(2), Val(1), form, kb, α, a, b, β, c, rows, 1)
    elseif live == 3
        gemm_rows!(Val(W), Val(1), Val(3), Val(1), form, kb, α, a, b, β, c, rows, 1)
    elseif live == 4
        gemm_rows!(Val(W), Val(1), Val(4), Val(1), form, kb, α, a, b, β, c, rows, 1)
    else
        gemm_rows!(Val(W), Val(1), Val(5), Val(1), form, kb, α, a, b, β, c, rows, 1)
    end
    return nothing
end

# The depth of the blocks: the inner product of the first block and one
# store per block, `min(kc, k) + ceil(k / kc)` for a real type and twice that
# for a complex one (theory, chapter on matrix multiplication). Underflow:
# the products of all k steps are multiplied by α, and each block adds the
# roundings of its store, 1 for a real type and 2 per component for a complex
# one, beside the product with β of the first block.
function rounding_depth(f::typeof(gemm!), alg::Packed, ::Type{T}, m::Integer, n::Integer,
                        k::Integer) where {T<:Number}
    check_dims(m, n, k)
    (m == 0 || n == 0 || k == 0) && return rounding_depth(f, Reference(), T, m, n, k)
    d = min(alg.kc, Int(k)) + cld(Int(k), alg.kc)
    return T <: Complex ? 2d : d
end

function underflow_weight(f::typeof(gemm!), alg::Packed, ::Type{T}, α::Number, m::Integer,
                          n::Integer, k::Integer) where {T<:Number}
    check_dims(m, n, k)
    αT = convert_scalar(:gemm!, :α, T, α)
    blocks = k == 0 ? 1 : cld(Int(k), alg.kc)
    if T <: Complex
        a = αT isa Real ? up(abs(αT)) : add_up(up(abs(real(αT))), up(abs(imag(αT))))
        stores = add_up(up(2 * blocks), 2.0)
        return mul_up(SQRT2_UP, add_up(mul_up(up(2k), a), stores))
    end
    return add_up(mul_up(up(abs(αT)), up(k)), up(blocks + 1))
end
