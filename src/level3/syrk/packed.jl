# The packed driver of the triangle of a product, for `syrk!` and `herk!`
# with `B = A`: the loops of the packed `gemm!`, restricted to the triangle of
# `C`.
#
# Evaluation: each element of the triangle receives the operations of the
# packed `gemm!` with the same parameters, the tile's inner product over each
# block of `kc` steps and the store with `β` for the first block and a real 1
# for the later ones, so its bits are those of `gemm!`.
#
# Loops: those of `gemm!` (`gemm_packed!`): blocks of `nc` columns of `C`, of
# `kc` steps, with the block of `op(B)` packed (`op(A)ᵀ` or `op(A)ᴴ` for
# `syrk!` and `herk!`), and
# of `mc` rows, with the block of `op(A)` packed as `op(A)`. The blocks of rows
# cover only the rows of the triangle in the block of columns: from its first
# column down for the lower triangle, and up to its last column for the upper
# one. In the macro-kernel, a pair of micro-panels whose tile lies in the
# triangle runs the traversal of the unpacked `gemm!`, a pair whose tile lies
# outside it is skipped. A diagonal crossing takes the whole tile when its
# last vector contains rows, for a real tile of several vectors and a complex
# tile of two; other crossings use one-vector pieces and skip pieces wholly
# outside the triangle. Triangle masks restrict stores. Tiles read
# whole micro-panels, also the rows and columns after the last ones of a
# partial micro-panel, which the workspace holds (`gemm_workspace_size`),
# packing fills with zeros, and the masks of the store leave out of `C`. A
# strided `C` whose rows are not contiguous takes the same tiles, which load
# and store its elements one at a time (`OutputPanel`).

function rank_k_kernel!(alg::Packed{W,R,NR,KU}, lay::Layout, herm::Val, uplo::UpLo,
                        fa::OpFlag, fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                        B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix, n::Int, k::Int,
                        ws::Workspace) where {W,R,NR,KU}
    rank_k_packed!(alg, lay, herm, uplo isa Lower, fa, fb, α, A, B, β, C, n, k, ws)
    return nothing
end

@noinline function rank_k_packed!(alg::Packed{W,R,NR,KU}, lay::Layout, herm::Val,
                                  lower::Bool, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                  A::AbstractMatrix{T}, B::AbstractMatrix, β::DriverScalar,
                                  C::AbstractMatrix, n::Int, k::Int,
                                  ws::Workspace) where {W,R,NR,KU,T}
    check_vectorized(:syrk!, A, B, C)
    check_vectorized_length(:syrk!, n)
    check_vectorized_length(:syrk!, k)
    lc = layout(C)
    if T <: BlasFloat && !(lc isa GenericLayout)
        GC.@preserve A B C ws begin
            a, b = packed_buffers(T, alg, ws, n, n, k)
            αt, βt = tile_scalar(T, α), tile_scalar(T, β)
            if lc isa UnitStride || rows_contiguous_by_type(C)
                c = ColumnPanel{T}(first_address(C), stride(C, 2))
                rank_k_packed_loops!(alg, lower, fa, fb, αt, A, B, βt, c, a, b, n, k)
            else
                rank_k_packed_loops!(alg, lower, fa, fb, αt, A, B, βt, ColumnAddress(C), a,
                                     b, n, k)
            end
        end
        herm === Val(true) && T <: Complex && real_diagonal!(C, n)
    elseif lower
        rank_k_blocks_reference!(alg.kc, lay, herm, Lower(), fa, fb, α, A, B, β, C, n, k)
    else
        rank_k_blocks_reference!(alg.kc, lay, herm, Upper(), fa, fb, α, A, B, β, C, n, k)
    end
    return nothing
end

function rank_k_packed_loops!(alg::Packed{W,R,NR,KU}, lower::Bool, fa::OpFlag, fb::OpFlag,
                              α, A::AbstractMatrix, B::AbstractMatrix, β,
                              c::Union{ColumnPanel,ColumnAddress}, a::Ptr{T}, b::Ptr{T},
                              n::Int,
                              k::Int) where {W,R,NR,KU,T}
    MR = R * W
    jc = 1
    while jc <= n
        nb = min(alg.nc, n - jc + 1)
        # The rows of the triangle in columns jc, ..., jc + nb - 1.
        row_first, row_last = lower ? (jc, n) : (1, jc + nb - 1)
        for (pc, kb, βp) in ProductBlocks(k, alg.kc, β, tile_scalar(T, one(real(T))))
            pack_b!(Val(NR), fb, B, b, pc, jc, kb, nb)
            ic = row_first
            while ic <= row_last
                mb = min(alg.mc, row_last - ic + 1)
                pack_a!(Val(MR), fa, A, a, ic, pc, mb, kb)
                rank_k_macro!(Val(W), Val(R), Val(NR), Val(KU), lower, kb, α, a, b, βp, c,
                              ic, jc, mb, nb)
                ic += mb
            end
        end
        jc += nb
    end
    return nothing
end

# The micro-panels of the packed blocks, as in `gemm_macro!`, with the tiles
# outside the triangle skipped and those across its diagonal stored by masks.
@inline function rank_k_macro!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU}, lower::Bool,
                               kb::Int, α, a::Ptr{T}, b::Ptr{T}, β,
                               c::Union{ColumnPanel,ColumnAddress},
                               ic::Int, jc::Int, mb::Int, nb::Int) where {W,R,NR,KU,T}
    MR = R * W
    form = TileProduct{false,false,false}()
    jr = 1
    while jr <= nb
        bp = micro_panel(BRows(), b, jr, NR, kb)
        j0 = jc + jr - 1
        nr = min(NR, nb - jr + 1)
        j1 = j0 + nr - 1
        ir = 1
        while ir <= mb
            ap = micro_panel(a_layout(T), a, ir, MR, kb)
            i0 = ic + ir - 1
            mr = min(MR, mb - ir + 1)
            i1 = i0 + mr - 1
            if lower ? i0 >= j1 : i1 <= j0
                gemm_unpacked!(Val(W), Val(R), Val(NR), Val(KU), form, kb, α, ap, bp, β,
                               panel_at(c, i0, j0), mr, nr, true)
            elseif lower ? i1 >= j0 : i0 <= j1
                rank_k_micro_diagonal!(Val(W), Val(R), Val(NR), Val(KU), lower, form, kb, α,
                                       ap, bp, β, c, i0, i1, j0, j1)
            end
            ir += MR
        end
        jr += NR
    end
    return nothing
end

# A whole tile reuses the broadcast loads of B across its vectors. Real tiles
# of several vectors and complex tiles of two take it when the rows reach its
# last vector; the Float64 tile of four vectors of the AVX-512 profile then
# took 4 to 12 percent less time on a Xeon W-2145. Tiles with fewer rows,
# which would compute mostly padding, and complex tiles of more vectors, for
# which an M1 sweep found the padded work and register pressure costly, use
# one-vector pieces. Packed rows are padded, so input loads need no mask;
# triangle masks still restrict output access.
@inline function rank_k_micro_diagonal!(::Val{W}, ::Val{R}, ::Val{NR}, ::Val{KU},
                                        lower::Bool, form, kb::Int, α, ap, bp, β,
                                        c::Union{ColumnPanel,ColumnAddress}, i0::Int,
                                        i1::Int, j0::Int,
                                        j1::Int) where {W,R,NR,KU}
    if (ap isa SplitPanel ? R == 2 : R > 1) && i1 - i0 + 1 > (R - 1) * W
        lanes = triangle_lanes(Val(NR), lower, j0, j0, j1, i0, i1, i0)
        gemm_tile_lanes!(RegisterTile{W,R,NR,KU}(), form, kb, α, ap, bp, β,
                         panel_at(c, i0, j0), lanes, nothing)
    else
        lo = i0
        while lo <= i1
            hi = min(lo + W - 1, i1)
            if lower ? hi >= j0 : lo <= j1
                lanes = triangle_lanes(Val(NR), lower, j0, j0, j1, lo, hi, lo)
                gemm_tile_lanes!(RegisterTile{W,1,NR,KU}(), form, kb, α,
                                 panel_at(ap, lo - i0 + 1, 1), bp, β, panel_at(c, lo, j0),
                                 lanes, nothing)
            end
            lo = hi + 1
        end
    end
    return nothing
end
