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
# (`storage_roundings`). `BySize` takes the packed driver in a call with a
# workspace for a product that packs, and for an operand without unit-stride
# columns when the workspace holds the packed blocks in the compute type
# (`widened_packs_strided`, the rule of `packs_strided`), and the widened
# unpacked tiles or the widened reference loops on the same blocks otherwise,
# with the same bits, so a call gives the same bits with and without a
# workspace.

@noinline function gemm_kernel!(alg::Widened{F,<:Packed}, lay::Layout, fa::OpFlag,
                                fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                                B::AbstractMatrix, β::DriverScalar, C::AbstractMatrix,
                                m::Int, n::Int, k::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B, C)
    check_tiled(:gemm!, S, A, B, C)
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
        a, b, acap = gemm_packed_buffers(S, alg.inner, ws, m, n, k)
        αt, βt = tile_scalar(S, α), tile_scalar(S, β)
        if lc isa UnitStride || rows_contiguous_by_type(C)
            c = ColumnPanel{eltype(C)}(first_address(C), stride(C, 2))
            gemm_packed!(alg.inner, fa, fb, αt, A, B, βt, c, a, b, acap, m, n, k)
        else
            gemm_packed!(alg.inner, fa, fb, αt, A, B, βt, ColumnAddress(C), a, b, acap, m,
                         n, k)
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
    if ws !== nothing && (packs(inner, fa, fb, m, n, k) ||
                          widened_packs_strided(alg, ws, A, B, C, m, n, k))
        gemm_kernel!(Widened{F}(inner.packed), lay, fa, fb, α, A, B, β, C, m, n, k, ws)
    else
        gemm_widened_unpacked!(Widened{F}(inner.unpacked), inner.packed.kc, lay, fa, fb, α, A,
                               B, β, C, m, n, k)
    end
    return nothing
end

# Whether a widened product with an operand without unit stride down columns and a
# `C` with strided columns takes the packed driver: when the workspace holds
# its packed blocks in the compute type. Without it, such an operand takes the
# widened reference loops.
@inline function widened_packs_strided(alg::Widened{F,<:BySize}, ws::Workspace,
                                       A::AbstractMatrix, B::AbstractMatrix,
                                       C::AbstractMatrix, m::Integer, n::Integer,
                                       k::Integer) where {F}
    storage_layout(stored_operand(A)) isa UnitStride &&
        storage_layout(stored_operand(B)) isa UnitStride && return false
    storage_layout(C) isa GenericLayout && return false
    S = compute_type(alg, A, B, C)
    return length(ws) >= gemm_minimum_workspace(S, m, n, k, alg.inner.packed)
end

# The unpacked tiles in the compute type, on blocks of kc steps: `A` and `B`
# with columns with unit stride are read through converted panels
# (`ConvertedPanel`), whose loads convert the stored elements exactly, and
# the tiles store each block into `C`, converting and rounding as in the
# packed driver; a product with both operands transposed stores into the
# rows of `C` by elements. The symmetric view of `symm!` and `hemm!`, in the
# storage type, is read through a converted `SymmetricPanel` of its stored
# matrix (`widened_operand`). Each block is the widened reference on the
# block, so the bits are those of the packed driver with the same `kc`.
# Other layouts run the widened reference on the same blocks.
gemm_kernel!(alg::Widened{F,<:Unpacked}, lay::Layout, fa::OpFlag, fb::OpFlag,
             α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix, β::DriverScalar,
             C::AbstractMatrix, m::Int, n::Int, k::Int,
             ws::Union{Workspace,Nothing}=nothing) where {F} =
    gemm_widened_unpacked!(alg, k, lay, fa, fb, α, A, B, β, C, m, n, k)

@noinline function gemm_widened_unpacked!(alg::Widened{F,Unpacked{W,R,NR,KU,KB}}, kc::Int,
                                          lay::Layout, fa::OpFlag, fb::OpFlag,
                                          α::DriverScalar, A::AbstractMatrix,
                                          B::AbstractMatrix, β::DriverScalar,
                                          C::AbstractMatrix, m::Int, n::Int,
                                          k::Int) where {F,W,R,NR,KU,KB}
    S = compute_type(alg, A, B, C)
    check_tiled(:gemm!, S, A, B, C)
    check_vectorized_length(:gemm!, m)
    check_vectorized_length(:gemm!, n)
    check_vectorized_length(:gemm!, k)
    lc = storage_layout(C)
    PA, PB = stored_operand(A), stored_operand(B)
    # Each operand has a converted panel of its own, so A and B can have
    # different storage types.
    if !(storage_layout(PA) isa UnitStride && storage_layout(PB) isa UnitStride) ||
       lc isa GenericLayout
        reference_blocks!(kc, lay, fa, fb, α, A, B, β, C, m, n, k, Widened{F}(Reference()))
        return nothing
    end
    GC.@preserve PA PB C begin
        a = widened_operand(S, A)
        b = widened_operand(S, B)
        both = !(fa isa NoTrans) && !(fb isa NoTrans)
        if !both && (lc isa UnitStride || rows_contiguous_by_type(C))
            c = ColumnPanel{eltype(C)}(first_address(C), stride(C, 2))
            gemm_unpacked_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), S,
                                 block_spans(alg.inner), kc, fa, fb, α,
                                 a, b, β, c, m, n, k)
        else
            gemm_unpacked_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), S,
                                 block_spans(alg.inner), kc, fa, fb, α,
                                 a, b, β, ColumnAddress(C), m, n, k)
        end
    end
    return nothing
end

# The matrix that holds the elements of an operand, and the converted panel
# through which the tiles read the operand; `symm!` adds the methods of its
# symmetric view.
@inline stored_operand(A::AbstractMatrix) = A
@inline widened_operand(::Type{S}, A::AbstractMatrix) where {S} =
    ConvertedPanel{S}(ColumnPanel{eltype(A)}(first_address(A), stride(A, 2)))

# The rank-k products of `syrk!`, `herk!`, `gemmt!`, `syr2k!` and `her2k!`:
# the packed driver of the triangle in the compute type, with the conversions
# of the packed `gemm!`, and for `BySize` without packing the widened
# unpacked tiles or the widened reference on the same blocks.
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
    check_tiled(:syrk!, S, A, B, C)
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
    if ws !== nothing &&
       (rank_k_packs(inner, fa, n, k) || widened_packs_strided(alg, ws, A, B, C, n, n, k))
        rank_k_kernel!(Widened{F}(inner.packed), lay, herm, uplo, fa, fb, α, A, B, β, C, n, k,
                       ws)
    else
        rank_k_widened_unpacked!(Widened{F}(inner.unpacked), inner.packed.kc, lay, herm,
                                 uplo isa Lower, fa, fb, α, A, B, β, C, n, k)
    end
    return nothing
end

# The unpacked tiles of the triangle in the compute type, as for `gemm!`.
rank_k_kernel!(alg::Widened{F,<:Unpacked}, lay::Layout, herm::Val, uplo::UpLo, fa::OpFlag,
               fb::OpFlag, α::DriverScalar, A::AbstractMatrix, B::AbstractMatrix,
               β::DriverScalar, C::AbstractMatrix, n::Int, k::Int, ws) where {F} =
    rank_k_widened_unpacked!(alg, k, lay, herm, uplo isa Lower, fa, fb, α, A, B, β, C, n, k)

@noinline function rank_k_widened_unpacked!(alg::Widened{F,Unpacked{W,R,NR,KU,KB}}, kc::Int,
                                            lay::Layout, herm::Val, lower::Bool, fa::OpFlag,
                                            fb::OpFlag, α::DriverScalar, A::AbstractMatrix,
                                            B::AbstractMatrix, β::DriverScalar,
                                            C::AbstractMatrix, n::Int,
                                            k::Int) where {F,W,R,NR,KU,KB}
    S = compute_type(alg, A, B, C)
    check_tiled(:syrk!, S, A, B, C)
    check_vectorized_length(:syrk!, n)
    check_vectorized_length(:syrk!, k)
    lc = storage_layout(C)
    if !(storage_layout(A) isa UnitStride && storage_layout(B) isa UnitStride) ||
       lc isa GenericLayout
        rank_k_blocks_reference!(kc, lay, herm, lower ? Lower() : Upper(), fa, fb, α, A, B, β,
                                 C, n, k, Widened{F}(Reference()))
        return nothing
    end
    GC.@preserve A B C begin
        qa = ConvertedPanel{S}(ColumnPanel{eltype(A)}(first_address(A), stride(A, 2)))
        qb = ConvertedPanel{S}(ColumnPanel{eltype(B)}(first_address(B), stride(B, 2)))
        both = !(fa isa NoTrans) && !(fb isa NoTrans)
        if !both && (lc isa UnitStride || rows_contiguous_by_type(C))
            c = ColumnPanel{eltype(C)}(first_address(C), stride(C, 2))
            rank_k_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), S, kc, lower, fa, fb, α,
                          qa, qb, β, c, n, k)
        else
            rank_k_loops!(Val(W), Val(R), Val(NR), Val(KU), Val(KB), S, kc, lower, fa, fb, α,
                          qa, qb, β, ColumnAddress(C), n, k)
        end
    end
    herm === Val(true) && S <: Complex && real_diagonal!(C, n)
    return nothing
end

# The widened packed `trsm!`: the packed driver in the compute type `S` on
# copies of `A` and `B` in the workspace, converted exactly, whose tiles round
# each unknown to the storage type of `B` as they solve it (`RoundingPanel`),
# so that the later terms read the unknown as the widened reference reads it
# from `B`; the partial sums stay in the copy of `B` in `S`, as in a register
# of the reference. The copy of `B` is then stored into `B`, each element a
# value of its storage type. The bits are those of `Widened{F}(Reference())`.
@noinline function trsm_kernel!(alg::Widened{F,<:Packed}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                m::Int, n::Int, ws::Workspace) where {F}
    S = compute_type(alg, A, B)
    check_vectorized(:trsm!, S, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    left = is_left(flags)
    k = left ? m : n
    inner = alg.inner
    GC.@preserve A B ws begin
        Ac, Bc = trsm_widened_buffers(S, inner, ws, left, m, n)
        copy_triangle_converted!(Ac, A, stored_lower(flags, fa), flags.unit, k)
        copy_converted!(Bc, B, m, n)
        la, lb = packed_lengths(inner, m, n, k)
        a, b, d = map(Ptr{S}, workspace_buffers(ws, Int(la) * sizeof(S), Int(lb) * sizeof(S)))
        if left
            trsm_packed_left!(inner, flags, fa, α, Ac, Bc, a, b, d, m, n, eltype(B))
        else
            trsm_packed_right!(inner, flags, fa, α, Ac, Bc, a, b, d, m, n, eltype(B))
        end
        copy_converted!(B, Bc, m, n)
    end
    return nothing
end

# The widened unpacked `trsm!`: the tiles of the unpacked solve in the
# compute type `S` on copies of `A` and `B` in the workspace, which round
# each unknown to the storage type of `B`, as in the packed solve above.
# The copies have columns with unit stride for every layout of `A` and `B`.
@noinline function trsm_kernel!(alg::Widened{F,<:Unpacked{W,R,NR,KU}}, lay::Layout,
                                flags::TrsmFlags, fa::OpFlag, α::Number, A::AbstractMatrix,
                                B::AbstractMatrix, m::Int, n::Int,
                                ws::Workspace) where {F,W,R,NR,KU}
    S = compute_type(alg, A, B)
    check_vectorized(:trsm!, S, A, B)
    check_vectorized_length(:trsm!, m)
    check_vectorized_length(:trsm!, n)
    left = is_left(flags)
    k = left ? m : n
    GC.@preserve A B ws begin
        Ac, Bc = trsm_widened_buffers(S, alg.inner, ws, left, m, n)
        copy_triangle_converted!(Ac, A, stored_lower(flags, fa), flags.unit, k)
        copy_converted!(Bc, B, m, n)
        pa, pb = first_address(Ac), first_address(Bc)
        if left
            trsm_left!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                       tile_product(S, fa, NoTrans(), Val(false)), flags.unit, fa,
                       tile_scalar(S, α), pa, k, pb, m, m, n, eltype(B))
        else
            trsm_right!(Val(W), Val(R), Val(NR), Val(KU), flags.forward,
                        tile_product(S, NoTrans(), fa, Val(false)), flags.unit, fa,
                        tile_scalar(S, α), pa, k, pb, m, m, n, eltype(B))
        end
        copy_converted!(B, Bc, m, n)
    end
    return nothing
end

# The copies of A and B in the workspace, after the buffers of the packed
# algorithm, if any, each at a 64-byte boundary (`trsm_workspace_size`).
@inline function trsm_widened_buffers(::Type{S}, inner::Union{Unpacked,Packed}, ws::Workspace,
                                      left::Bool,
                                      m::Int, n::Int) where {S}
    k = left ? m : n
    bytes = trsm_workspace_size(S, left ? 'L' : 'R', m, n, inner)
    base = UInt(pointer(ws, firstindex(ws)))
    offset_a = bytes + aligned_offset(base + bytes, 64)
    bytes_a = cld(k * k * sizeof(S), 64) * 64
    return (workspace_matrix(S, ws, offset_a, k, k),
            workspace_matrix(S, ws, offset_a + bytes_a, m, n))
end

# Copy the stored triangle of the k × k matrix `src` into `dst`, the lower
# one for `lower`, without the diagonal for `unit`, each element converted
# to the element type of `dst`. The other elements are neither read nor
# written; the kernels that read the copy read only these.
@inline function copy_triangle_converted!(dst::AbstractMatrix{T}, src::AbstractMatrix,
                                          lower::Bool, unit::Bool, k::Int) where {T}
    @inbounds for j in 1:k, i in (lower ? ((j + unit):k) : (1:(j - unit)))
        dst[i, j] = convert(T, store_value(T, src[i, j]))
    end
    return nothing
end

# Whether the stored triangle of A is the lower one, from the direction of
# the solve and the flag of op(A).
@inline function stored_lower(flags::TrsmFlags, fa::OpFlag)
    oplower = flags.forward == is_left(flags)
    return fa isa NoTrans ? oplower : !oplower
end

# Copy the m × n matrix `src` into `dst`, each element converted to the
# element type of `dst`.
@inline function copy_converted!(dst::AbstractMatrix{T}, src::AbstractMatrix, m::Int,
                                 n::Int) where {T}
    @inbounds for j in 1:n, i in 1:m
        dst[i, j] = convert(T, store_value(T, src[i, j]))
    end
    return nothing
end

@noinline function trsm_kernel!(alg::Widened{F,<:BySize}, lay::Layout, flags::TrsmFlags,
                                fa::OpFlag, α::Number, A::AbstractMatrix, B::AbstractMatrix,
                                m::Int, n::Int, ws::Union{Workspace,Nothing}) where {F}
    S = compute_type(alg, A, B)
    check_vectorized(:trsm!, S, A, B)
    sl = storage_layout(B)
    if ws === nothing
        trsm_kernel!(Widened{F}(Reference()), lay, flags, fa, α, A, B, m, n)
    elseif trsm_packs(alg.inner, S, is_left(flags), !(fa isa NoTrans), m, n,
                      column_bytes(sl, B), columns_aligned(sl, B))
        trsm_kernel!(Widened{F}(alg.inner.packed), lay, flags, fa, α, A, B, m, n, ws)
    else
        trsm_kernel!(Widened{F}(alg.inner.unpacked), lay, flags, fa, α, A, B, m, n, ws)
    end
    return nothing
end
