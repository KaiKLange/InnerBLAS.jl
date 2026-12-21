# The workspace check and the loop must agree on the number of packed rows.
@inline tall_panel_rows(n) = n >= 32 ? 40 : 10

# C -= A * transpose(B) for at least four columns. Save ten rows of A
# while computing the first four columns of C, then reuse that small
# copy for the rest of the row block.
@noinline function gemm_tall_update!(a, b, c, m, n, k, scratch)
    full = n - n % 4
    i = 1
    # On wide outputs, finish 40 consecutive rows of each group before
    # moving to the next columns. This limits revisits to distant cache lines.
    if tall_panel_rows(n) == 40
        while i <= m - 39
            for t in 0:3
                tall_update_tile!(panel_at(a, i + 10t, 1), b, panel_at(c, i + 10t, 1),
                                  k, panel_at(scratch, 1, 1 + t * k))
            end
            for j in 5:4:full, t in 0:3
                tall_update_tile!(panel_at(scratch, 1, 1 + t * k), panel_at(b, 1, j),
                                  panel_at(c, i + 10t, j), k, nothing)
            end
            if full < n
                for t in 0:3
                    tall_edge!(panel_at(scratch, 1, 1 + t * k), panel_at(b, 1, full + 1),
                               panel_at(c, i + 10t, full + 1), k, n - full)
                end
            end
            i += 40
        end
    end
    while i <= m - 9
        cp = panel_at(c, i, 1)
        tall_update_tile!(panel_at(a, i, 1), b, cp, k, scratch)
        for j in 5:4:full
            tall_update_tile!(scratch, panel_at(b, 1, j), panel_at(cp, 1, j), k, nothing)
        end
        if full < n
            tall_edge!(scratch, panel_at(b, 1, full + 1), panel_at(cp, 1, full + 1), k, n - full)
        end
        i += 10
    end
    # Fewer than ten rows remain. Keep the same sequence of fused products.
    for j in 1:n, r in i:m
        s = 0.0
        for p in 1:k
            s = fma(a[r, p], b[p, j], s)
        end
        y = tile_column(c, j)
        y[r] -= s
    end
    return nothing
end

# An exact tile keeps paired loads inside B for odd widths.
@inline function tall_edge!(a, b, c, k, n)
    form = TileProduct{false,false,false}()
    if n == 1
        gemm_tile!(RegisterTile{2,5,1,1}(), form, k, -1.0, a, b, 1.0, c)
    elseif n == 2
        gemm_tile!(RegisterTile{2,5,2,1}(), form, k, -1.0, a, b, 1.0, c)
    else
        gemm_tile!(RegisterTile{2,5,3,1}(), form, k, -1.0, a, b, 1.0, c)
    end
end

# Five pairs of A rows and four output columns need 20 NEON accumulators.
# B is stored by columns, so one load supplies two adjacent coefficients.
@inline function tall_update_tile!(a, b, c, k, scratch)
    V = Vec{2,Float64}
    sums = tile_zeros(Val(2), Val(5), Val(4), Float64)
    for p in 1:k
        x = ntuple(@inline(r -> vload(V, pointer(a, 2r - 1, p))), Val(5))
        z = (vload(V, pointer(b, p, 1)), vload(V, pointer(b, p, 3)))
        if scratch !== nothing
            for r in 1:5
                vstore(x[r], pointer(scratch, 2r - 1, p))
            end
        end
        prev = sums
        # Inline the column step so the accumulators stay in registers.
        sums = ntuple(@inline(j -> begin
            pair = z[(j - 1) ÷ 2 + 1]
            gemm_tile_column(prev[j], x, V(pair[(j - 1) % 2 + 1]))
        end), Val(4))
    end
    gemm_tile_store!(Val(2), Val(5), Val(4), -1.0, 1.0, c, sums, nothing)
    return nothing
end

# With one inner step, stream four columns together. Round the product
# from zero before subtracting it from C, including for signed zeros.
@noinline function gemm_tall_rank_one!(a, b, c, m, n)
    full = n - n % 4
    for j in 1:4:full
        tall_rank_one_columns!(Val(4), a, b, c, m, j)
    end
    for j in (full + 1):n
        tall_rank_one_columns!(Val(1), a, b, c, m, j)
    end
    return nothing
end

@inline function tall_rank_one_columns!(::Val{G}, a, b, c, m, j) where {G}
    V = Vec{4,Float64}
    bs = ntuple(g -> V(b[1, j + g - 1]), Val(G))
    ys = ntuple(g -> tile_column(c, j + g - 1), Val(G))
    for i in 1:4:(m - 3)
        x = vload(V, pointer(a, i, 1))
        cs = map(y -> vload(V, pointer(y, i)), ys)
        for g in 1:G
            vstore(cs[g] - fma(x, bs[g], zero(V)), pointer(ys[g], i))
        end
    end
    for g in 1:G, i in (m - m % 4 + 1):m
        ys[g][i] -= fma(a[i, 1], bs[g][1], 0.0)
    end
    return nothing
end

# Load both columns of A once for three outputs. Apply the scalars after
# both products, preserving the complex FMAs and the single GEMM store.
@noinline function gemm_tall_rank_two!(α, a, b, β, c, m, n)
    full = n - n % 3
    for j in 1:3:full
        tall_pair_columns!(Val(3), α, a, b, β, c, m, j)
    end
    for j in (full + 1):n
        tall_pair_columns!(Val(1), α, a, b, β, c, m, j)
    end
    return nothing
end

@inline function tall_pair_columns!(::Val{G}, α, a, b, β, c, m, j) where {G}
    V = Vec{2,Float64}
    lay = UnitStride()
    us = ntuple(g -> conj(b[j + g - 1, 1]), Val(G))
    vs = ntuple(g -> conj(b[j + g - 1, 2]), Val(G))
    ys = ntuple(g -> tile_column(c, j + g - 1), Val(G))
    for i in 1:2:(m - 1)
        ar, ai = asget(lay, V, a, i, 1)
        br, bi = asget(lay, V, a, i, 2)
        for g in 1:G
            u, v = us[g], vs[g]
            sr, si = split_fma(Val(false), zero(V), zero(V), ar, ai, V(real(u)), V(imag(u)))
            sr, si = split_fma(Val(false), sr, si, br, bi, V(real(v)), V(imag(v)))
            store_block!(lay, Val(2), α, β, ys[g], i, sr, si)
        end
    end
    if isodd(m)
        for g in 1:G
            s = fma_dot(fma_dot(zero(ComplexF64), a[m, 1], us[g]), a[m, 2], vs[g])
            ys[g][m] = finish(α, β, s, ElementLoad(ys[g], m))
        end
    end
    return nothing
end
