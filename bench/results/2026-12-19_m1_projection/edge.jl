# Fixed N=16, stored A and adjoint B. Keep the same packed buffers,
# block sizes and loop order. Only the final tile changes width.
function packed16!(A, B, C, ws, alg::IB.Packed{W, 1, 6, 1}, exact) where {W}
    T = eltype(A)
    m, k = size(A)
    @assert size(B) == (16, k) && size(C) == (m, 16) && m % W == 0
    @assert k <= alg.kc && length(ws) >= IB.gemm_workspace_size(T, m, 16, k, alg)
    @assert IB.layout(A, B, C) isa IB.UnitStride
    α, β = IB.tile_scalar(T, -one(T)), IB.tile_scalar(T, one(T))
    form = IB.TileProduct{false, false, false}()
    GC.@preserve A B C ws begin
        a, b, _ = IB.gemm_packed_buffers(T, alg, ws, m, 16, k)
        c = IB.ColumnPanel{T}(IB.first_address(C), stride(C, 2))
        IB.pack_b!(Val(6), IB.op_flag('C', T), B, b, 1, 1, k, 16)
        for i in 1:alg.mc:m
            mb = min(alg.mc, m - i + 1)
            IB.pack_a!(Val(W), IB.NoTrans(), A, a, i, 1, mb, k)
            for j in (1, 7, 13)
                bp = IB.micro_panel(IB.BRows(), b, j, 6, k)
                for r in 1:W:mb
                    ap = IB.micro_panel(IB.a_layout(T), a, r, W, k)
                    cp = IB.panel_at(c, i + r - 1, j)
                    if j == 13 && exact
                        IB.gemm_unpacked!(Val(W), Val(1), Val(4), Val(1), form, k, α, ap, bp, β,
                                          cp, W, 4, true)
                    else
                        IB.gemm_unpacked!(Val(W), Val(1), Val(6), Val(1), form, k, α, ap, bp, β,
                                          cp, W, min(6, 17 - j), true)
                    end
                end
            end
        end
    end
    return nothing
end

function edge!(x, method)
    (; A, B, C, ws, g, s) = x
    if method in (:exact, :padded)
        packed16!(A, B, C, ws, g.packed, method == :exact)
    elseif method in (:small, :medium)
        span = method == :small ? 16 * 1024 : 64 * 1024
        alg = typeof(g.unpacked)(; row_span=span, column_span=1)
        IB.gemm!('N', 'C', -s, A, B, s, C, alg)
    elseif method == :outer
        outer!(A, B, C, s)
    else
        product!(x, method)
    end
    return nothing
end

function edge_grid(rng)
    for T in (Float64, ComplexF64, Float32, ComplexF32)
        for m in (4096, 16384), k in (1, 32, 48), callers in 1:2
            cases = [fixture(rng, T, m, 16, k, 0, 'C', one(T)) for _ in 1:callers]
            methods = [:fast, :control, :direct, :padded, :exact, :small, :medium]
            k == 1 && push!(methods, :outer)
            for x in cases
                copyto!(x.C, x.initial)
                edge!(x, :fast)
                expected = copy(x.C)
                for method in methods
                    copyto!(x.C, x.initial)
                    edge!(x, method)
                    @assert isequal(x.C, expected)
                end
            end
            measure(edge!, cases, methods, ("edge", T, m, 16, k, 0, 'C', T), rng)
        end
    end
end
