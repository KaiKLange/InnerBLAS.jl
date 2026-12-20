# C -= A * transpose(B) with 16 output columns. A tall A is expensive to
# read twice. Save ten rows while computing the first four columns of C,
# then reuse that small copy for the other three groups of four.
@noinline function gemm_tall_update!(a, b, c, m, k, scratch)
    i = 1
    while i <= m - 9
        cp = panel_at(c, i, 1)
        tall_update_tile!(panel_at(a, i, 1), b, cp, k, scratch)
        for j in 5:4:16
            tall_update_tile!(scratch, panel_at(b, 1, j), panel_at(cp, 1, j), k, nothing)
        end
        i += 10
    end
    # Fewer than ten rows remain. Keep the same sequence of fused products.
    for j in 1:16, r in i:m
        s = 0.0
        for p in 1:k
            s = fma(a[r, p], b[p, j], s)
        end
        y = tile_column(c, j)
        y[r] -= s
    end
    return nothing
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
@noinline function gemm_tall_rank_one!(a, b, c, m)
    V = Vec{4,Float64}
    for j in 1:4:16
        bs = ntuple(g -> V(b[1, j + g - 1]), Val(4))
        ys = ntuple(g -> tile_column(c, j + g - 1), Val(4))
        for i in 1:4:(m - 3)
            x = vload(V, pointer(a, i, 1))
            cs = map(y -> vload(V, pointer(y, i)), ys)
            for g in 1:4
                vstore(cs[g] - fma(x, bs[g], zero(V)), pointer(ys[g], i))
            end
        end
        for g in 1:4, i in (m - m % 4 + 1):m
            ys[g][i] -= fma(a[i, 1], bs[g][1], 0.0)
        end
    end
    return nothing
end
