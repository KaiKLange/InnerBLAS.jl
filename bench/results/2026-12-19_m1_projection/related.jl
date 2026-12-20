# Leave the dense mirror in SYMM/HEMM and the first product of GEMM3 in
# place. Only disable packing of the final 16-column product.
function related_call!(x, alg)
    (; kind, A, B, C, D, d, s, ws) = x
    if kind == :weighted
        IB.gemmw!('N', 'C', -s, A, d, B, s, C, ws, alg)
    elseif kind == :triple
        IB.gemm3!('L', 'N', 'C', -s, A, D, B, s, C, ws, alg)
    elseif kind == :pullback
        IB.gemm_pullback_a!('N', 'N', -s, B, A, s, C, ws, alg)
    elseif eltype(C) <: Complex
        IB.hemm!('R', 'U', -s, B, A, s, C, ws, alg)
    else
        IB.symm!('R', 'U', -s, B, A, s, C, ws, alg)
    end
    return nothing
end

function related!(x, method)
    if method == :direct
        related_call!(x, x.direct)
    else
        related_call!(x, IB.Fast())
    end
end

function related_case(rng, T, m, kind)
    n = 16
    k = kind == :mirror ? n : 32
    x = fixture(rng, T, m, n, k, 0, 'C', one(T))
    (; A, B, g, initial) = x
    D = randn(rng, T, k, k)
    d = randn(rng, real(T), k)
    t = g.a_columns
    direct = IB.BySize(g.unpacked, g.packed, IB.PackThreshold(t.rows, 17, t.k, t.work),
                       g.a_rows, g.both)
    bytes = maximum((IB.Fast(), direct)) do alg
        if kind == :weighted
            IB.gemmw_workspace_size(T, m, n, k, alg)
        elseif kind == :triple
            IB.gemm3_workspace_size(T, 'L', m, k, k, n, alg)
        elseif kind == :pullback
            IB.gemm_pullback_workspace_size(T, m, k, n, alg)
        else
            IB.symm_workspace_size(T, 'R', m, n, alg)
        end
    end
    ws = Vector{UInt8}(undef, bytes)
    ref = if kind == :weighted
        initial - A * (Diagonal(d) * B')
    elseif kind == :triple
        initial - (A * D) * B'
    elseif kind == :mirror
        initial - A * Matrix(Hermitian(B, :U))
    else
        x.ref
    end
    return (; x..., kind, D, d, direct, ws, ref, tol=16k * eps(real(T)))
end

function related_grid(rng)
    for T in (Float64, ComplexF64), kind in (:weighted, :triple, :pullback, :mirror),
        m in (4096, 16384), callers in 1:2
        cases = [related_case(rng, T, m, kind) for _ in 1:callers]
        k = kind == :mirror ? 16 : 32
        flag = kind == :mirror ? 'N' : 'C'
        measure(related!, cases, [:fast, :control, :direct], (kind, T, m, 16, k, 0, flag, T), rng)
    end
end
