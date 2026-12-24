# At larger real orders, the wider GEMMT tiles repay the second pass.
@inline function short_rank_2k(::Type{T}, n::Int, k::Int) where {T}
    2 <= k <= 4 && n >= 32 || return false
    return T === ComplexF64 ? n <= 1024 : n <= (k == 2 ? 512 : k == 3 ? 256 : 128)
end

# For stored A and B with K columns, each product fits in one inner block.
# The output and accumulators have the same precision. Keeping the rounded
# first update in registers therefore gives the two GEMMT stores in order.
@inline function fused_rank_2k!(k::Val, herm::Val, uplo::UpLo, α, A::AbstractMatrix{T},
                                B::AbstractMatrix{T}, β, C::AbstractMatrix{T},
                                n::Int) where {T<:Union{Float64,ComplexF64}}
    n == 0 && return C
    form = tile_product(T, NoTrans(), second_flag(herm, NoTrans()), Val(false))
    GC.@preserve A B C begin
        a = ColumnPanel{T}(first_address(A), stride(A, 2))
        b = ColumnPanel{T}(first_address(B), stride(B, 2))
        c = ColumnPanel{T}(first_address(C), stride(C, 2))
        fused_rank_panels!(k, form, uplo isa Lower, α, a, b, β, c, n)
    end
    herm === Val(true) && T <: Complex && hermitian_diagonal!(C, n)
    return C
end

# Pair adjacent columns from the long end of the triangle. An unpaired
# column then holds just its diagonal. Within a pair one column extends
# one row beyond their common rectangle, also on the diagonal.
@noinline function fused_rank_panels!(k::Val{K}, form::TileProduct, lower::Bool, α,
                                     a::ColumnPanel{T}, b::ColumnPanel{T}, β,
                                     c::ColumnPanel{T}, n::Int) where {K,T}
    α2 = broadcast_conj(form, α)
    if isodd(n)
        j = lower ? n : 1
        fused_rank_element!(k, form, α, α2, a, b, β, c, j, j)
    end
    start = lower || iseven(n) ? 1 : 2
    for j in start:2:(n - 1)
        d = lower ? j : j + 1
        fused_rank_element!(k, form, α, α2, a, b, β, c, d, d)
        lo, hi = lower ? (j + 1, n) : (1, j)
        at = panel_at(transposed(a), 1, j)
        bt = panel_at(transposed(b), 1, j)
        for i in lo:2:(hi - 1)
            p = gemm_tile_accumulate(Val(2), Val(1), Val(2), Val(1), form, K,
                                     panel_at(a, i, 1), bt, nothing)
            q = gemm_tile_accumulate(Val(2), Val(1), Val(2), Val(1), form, K,
                                     panel_at(b, i, 1), at, nothing)
            for g in 1:2
                y = tile_column(c, j + g - 1)
                load = LayoutLoad(UnitStride(), y, i)
                if T === Float64
                    t = finish(α, β, p[g][1], load)
                    store_vec!(y, i, fma(Vec{2,Float64}(α2), q[g][1], t))
                else
                    tr, ti = finish(α, β, (p[1][g][1], p[2][g][1]), load)
                    store_split!(y, i, split_axpy(α2, q[1][g][1], q[2][g][1], tr, ti)...)
                end
            end
        end
        if isodd(hi - lo + 1)
            for col in j:(j + 1)
                fused_rank_element!(k, form, α, α2, a, b, β, c, hi, col)
            end
        end
    end
    return nothing
end

@inline function fused_rank_element!(::Val{K}, form, α, α2, a::ColumnPanel{T}, b,
                                     β, c, i, j) where {K,T}
    p = q = zero(T)
    for r in 1:K
        p = form_dot(form, p, a[i, r], b[j, r])
        q = form_dot(form, q, b[i, r], a[j, r])
    end
    y = tile_column(c, j)
    t = finish(α, β, p, ElementLoad(y, i))
    y[i] = fma_axpy(α2, q, t)
    return nothing
end
