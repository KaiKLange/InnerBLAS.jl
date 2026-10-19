# The widened tiled algorithms of `gemm!`: `Widened{F}(Packed{W,R,NR,KU}(mc,
# kc, nc))` and `Widened{F}(BySize(...))`.
#
# Evaluation: the packed driver in the compute type `S = promote_type(F, T)`.
# Packing converts each element of `op(A)` and `op(B)` from its storage type
# to `S`, exactly, into the micro-panels (`pack_a!`, `pack_b!`); the tiles
# compute in `S`, and each store of a block converts the elements of `C` it
# reads to `S` and rounds its results once to the storage type
# (`OutputPanel`, `lanes`). Each block of `kc` steps is therefore the
# reference kernel in `S` on the block, `Widened{F}(Reference())`, followed
# by the rounding of its store, as the widened reference applied block by
# block gives it, so the storage roundings are `cld(k, kc)`
# (`storage_roundings`). `BySize` takes the packed driver for a product that
# packs in a call with a workspace, and the widened reference loops on the
# same blocks otherwise, with the same bits, so a call gives the same bits
# with and without a workspace.

@noinline function gemm_kernel!(alg::Widened{F,<:Packed}, lay::Layout, fa::OpFlag,
                                fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                                B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix,
                                m::Int, n::Int, k::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B, C)
    check_vectorized(:gemm!, S, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    lc = storage_layout(C)
    if lc isa GenericLayout
        reference_blocks!(alg.inner.kc, lay, fa, fb, α, A, B, β, C, m, n, k,
                          Widened{F}(Reference()))
        return nothing
    end
    GC.@preserve A B C ws begin
        a, b = packed_buffers(S, alg.inner, ws, m, n, k)
        αt, βt = tile_scalar(S, α), tile_scalar(S, β)
        if lc isa UnitStride || rows_contiguous_by_type(C)
            c = ColumnPanel{eltype(C)}(first_address(C), stride(C, 2))
            gemm_packed!(alg.inner, fa, fb, αt, A, B, βt, c, a, b, m, n, k)
        else
            gemm_packed!(alg.inner, fa, fb, αt, A, B, βt, ColumnAddress(C), a, b, m, n, k)
        end
    end
    return nothing
end

@noinline function gemm_kernel!(alg::Widened{F,<:BySize}, lay::Layout, fa::OpFlag,
                                fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                                B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix,
                                m::Int, n::Int, k::Int,
                                ws::Union{Workspace,Nothing}) where {F}
    inner = alg.inner
    if ws !== nothing && packs(inner, fa, fb, m, n, k)
        gemm_kernel!(Widened{F}(inner.packed), lay, fa, fb, α, A, B, β, C, m, n, k, ws)
    else
        check_vectorized(:gemm!, compute_type(alg, A, B, C), A, B, C)
        reference_blocks!(inner.packed.kc, lay, fa, fb, α, A, B, β, C, m, n, k,
                          Widened{F}(Reference()))
    end
    return nothing
end
