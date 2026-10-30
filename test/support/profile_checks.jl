# Numerical grids shared by the independently selectable profile sweep items.
function check_shipped_trsm(::Type{T}, alg::Alg, side::Char) where {T,Alg}
    rng = StableRNG(156)
    for side in (side,)
        selected = side == 'L' ? alg.left : alg.right
        W, R, NR = typeof(selected.unpacked).parameters[1:3]
        rows = W * R
        # Sweep each output dimension while the other contains a full tile
        # and a remainder. Include the first packed diagonal-block edge.
        shapes = unique(vcat([(m, NR + 1) for m in 0:(3rows + 1)],
                             [(rows + 1, n) for n in 0:(3NR + 1)],
                             [side == 'L' ? (selected.packed.kc + 1, NR + 1) :
                              (rows + 1, selected.packed.kc + 1)]))
        bytes = maximum(IB.trsm_workspace_size(T, side, m, n, alg) for (m, n) in shapes)
        ws = fill(0xff, bytes)
        for (m, n) in shapes, uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
            diag in ('N', 'U')
            A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
            alpha = T <: Complex ? T(0.5 + 0.25im) : T(0.75)
            expected = IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), alg),
                             expected)
            @test bits_equal(IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), ws, alg),
                             expected)
        end
    end
end

function check_gemm_candidate(::Type{T}, alg::Alg) where {T,Alg}
    rng = StableRNG(157)
    W, R, NR, KU = typeof(alg).parameters[1:4]
    packed = alg isa IB.Packed
    KB = packed ? W : typeof(alg).parameters[5]
    MR = W * R
    edge = max(MR, NR)
    # Vary each dimension independently through complete tiles and their
    # remainders, while the other dimensions include partial tiles. Both
    # output dimensions cover MR and NR because the both-transposed
    # driver exchanges their roles.
    shapes = vcat([(m, NR + 1, 2KB + 1) for m in 0:(3edge + 1)],
                  [(MR + 1, n, 2KB + 1) for n in 0:(3edge + 1)],
                  [(MR + 1, NR + 1, k) for k in 0:(3max(KU, KB) + 1)])
    if packed
        append!(shapes, [(MR + 1, NR + 1, alg.kc + 1),
                         (MR + 1, NR + 1, 2alg.kc + 1),
                         (alg.mc + 1, NR + 1, 5), (MR + 1, alg.nc + 1, 5)])
    end
    shapes = unique(shapes)
    bytes = maximum(IB.gemm_workspace_size(T, m, n, k, alg) for (m, n, k) in shapes)
    ws = fill(0xff, bytes)
    alpha = T <: Complex ? T(0.5 + 0.25im) : T(0.75)
    for (m, n, k) in shapes, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'),
        beta in (zero(T), T <: Complex ? T(-0.5 + 0.25im) : T(-0.5))
        A = test_randn(rng, T, op_dims(ta, m, k)...)
        B = test_randn(rng, T, op_dims(tb, k, n)...)
        C0 = iszero(beta) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        expected = packed ? blocked_reference(ta, tb, alpha, A, B, beta, copy(C0), alg.kc) :
                   IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), IB.Reference())
        actual = packed ? IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), ws, alg) :
                 IB.gemm!(ta, tb, alpha, A, B, beta, copy(C0), alg)
        @test bits_equal(actual, expected)
    end
end

function check_trsm_candidate(::Type{T}, alg::Alg, side::Char) where {T,Alg}
    rng = StableRNG(159)
    W, R, NR = typeof(alg).parameters[1:3]
    rows = W * R
    packed = alg isa IB.Packed
    alpha = T <: Complex ? T(0.5 + 0.25im) : T(0.75)
    for side in (side,)
        shapes = vcat([(m, NR + 1) for m in 0:(3rows + 1)],
                      [(rows + 1, n) for n in 0:(3NR + 1)])
        # A solve spanning several diagonal blocks also exercises the
        # packed updates between those blocks.
        if packed
            for order in (alg.kc + 1, 2alg.kc + 1)
                push!(shapes, side == 'L' ? (order, NR + 1) : (rows + 1, order))
            end
        end
        shapes = unique(shapes)
        bytes = maximum(IB.trsm_workspace_size(T, side, m, n, alg) for (m, n) in shapes)
        ws = fill(0xff, bytes)
        for (m, n) in shapes, uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
            diag in ('N', 'U')
            A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
            expected = IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), IB.Reference())
            actual = packed ? IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), ws, alg) :
                     IB.trsm!(side, uplo, trans, diag, alpha, A, copy(B), alg)
            @test bits_equal(actual, expected)
        end
    end
end
