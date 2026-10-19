# The widened tiled algorithms of `gemm!` and of the rank-k products:
# `Widened{F}(Packed{W,R,NR,KU}(mc, kc, nc))` and `Widened{F}(BySize(...))`.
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

# The rank-k products of `syrk!`, `herk!`, `gemmt!`, `syr2k!` and `her2k!`:
# the packed driver of the triangle in the compute type, with the conversions
# of the packed `gemm!`, and for `BySize` without packing the widened
# reference on the same blocks.
function rank_k_kernel!(alg::Widened{F,<:Packed}, lay::Layout, herm::Val, uplo::UpLo,
                        fa::OpFlag, fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                        B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix, n::Int, k::Int,
                        ws::Workspace) where {F}
    rank_k_widened!(alg, lay, herm, uplo isa Lower, fa, fb, α, A, B, β, C, n, k, ws)
    return nothing
end

@noinline function rank_k_widened!(alg::Widened{F,<:Packed}, lay::Layout, herm::Val,
                                   lower::Bool, fa::OpFlag, fb::OpFlag, α::DriverScalar,
                                   A::AbstractMatrix, B::AbstractMatrix, β::DriverScalar,
                                   C::AbstractMatrix, n::Int, k::Int,
                                   ws::Workspace) where {F}
    S = compute_type(alg, A, B, C)
    check_vectorized(:syrk!, S, A, B, C)
    check_vectorized_length(:syrk!, n)
    check_vectorized_length(:syrk!, k)
    lc = storage_layout(C)
    if lc isa GenericLayout
        rank_k_blocks_reference!(alg.inner.kc, lay, herm, lower ? Lower() : Upper(), fa, fb,
                                 α, A, B, β, C, n, k, Widened{F}(Reference()))
        return nothing
    end
    GC.@preserve A B C ws begin
        a, b = packed_buffers(S, alg.inner, ws, n, n, k)
        αt, βt = tile_scalar(S, α), tile_scalar(S, β)
        if lc isa UnitStride || rows_contiguous_by_type(C)
            c = ColumnPanel{eltype(C)}(first_address(C), stride(C, 2))
            rank_k_packed_loops!(alg.inner, lower, fa, fb, αt, A, B, βt, c, a, b, n, k)
        else
            rank_k_packed_loops!(alg.inner, lower, fa, fb, αt, A, B, βt, ColumnAddress(C), a,
                                 b, n, k)
        end
    end
    herm === Val(true) && S <: Complex && real_diagonal!(C, n)
    return nothing
end

function rank_k_kernel!(alg::Widened{F,<:BySize}, lay::Layout, herm::Val, uplo::UpLo,
                        fa::OpFlag, fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                        B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix, n::Int, k::Int,
                        ws::Union{Workspace,Nothing}) where {F}
    inner = alg.inner
    if ws !== nothing && rank_k_packs(inner, fa, n, k)
        rank_k_kernel!(Widened{F}(inner.packed), lay, herm, uplo, fa, fb, α, A, B, β, C, n, k,
                       ws)
    else
        check_vectorized(:syrk!, compute_type(alg, A, B, C), A, B, C)
        rank_k_blocks_reference!(inner.packed.kc, lay, herm, uplo, fa, fb, α, A, B, β, C, n,
                                 k, Widened{F}(Reference()))
    end
    return nothing
end
