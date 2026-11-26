# The blocks of Fast `trsm!` for one element type: the left side from the
# order `TRSM_FAST_ORDER` and the right side with op(A) transposed against
# the documented composition, the bits with a profile and with the workspace
# of the task, the solve without blocks outside the shapes, the residual, and
# for two of the types the
# queries, the depth and allocation. One item per element type bounds the
# compilation of an item.
using LinearAlgebra, StableRNGs
const IB = InnerBLAS
function check_fast_trsm_blocks(::Type{T}) where {T}
    assert_fp_environment()
    rng = StableRNG(2351)
    k0, nb = IB.TRSM_FAST_ORDER, IB.TRSM_FAST_BLOCK
    # The blocks as documented: the solve of each block, then one gemm! of
    # its terms into the rows after (lower op(A)) or before it.
    function blocked(uplo, trans, diag, α, A, B, ws)
        m = size(B, 1)
        ts, g = IB.default_trsm(T), IB.default_gemm(T)
        forward = (uplo == 'U') == (trans != 'N')
        op(r, c) = trans == 'N' ? view(A, r, c) : view(A, c, r)
        # Forward blocks start at the first row, backward ones end at the last.
        blocks = forward ? [i:min(i + nb - 1, m) for i in 1:nb:m] :
                 [max(i - nb + 1, 1):i for i in m:-nb:1]
        for (q, r) in enumerate(blocks)
            a = q == 1 ? α : 1
            IB.trsm!('L', uplo, trans, diag, a, view(A, r, r), view(B, r, :), ws, ts)
            rest = forward ? ((last(r) + 1):m) : (1:(first(r) - 1))
            isempty(rest) || IB.gemm!(trans, 'N', -1, op(rest, r), view(B, r, :), a,
                                      view(B, rest, :), ws, g)
        end
        return B
    end
    for (m, n) in ((k0, 32), (k0 + 1, (k0 + 1) ÷ 4)),
        uplo in ('U', 'L'), trans in ('N', T <: Complex ? 'C' : 'T'), diag in ('N', 'U')
        A, _ = triangular_operands(rng, T, uplo, diag, m)
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.5 - 0.25im) : T(-0.5)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast()))
        X = IB.trsm!('L', uplo, trans, diag, α, A, copy(B), ws, IB.Fast())
        @test bits_equal(X, blocked(uplo, trans, diag, α, A, copy(B), ws))
        @test bits_equal(X, IB.trsm!('L', uplo, trans, diag, α, A, copy(B), ws, IB.Fast()))
        # A profile takes the same blocks with its tiles, and the bits of Fast().
        for p in (IB.gemm_profile(T, :avx512), IB.gemm_profile(T, :neon))
            wp = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast(p)))
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), wp, IB.Fast(p)), X)
        end
        # Without a workspace the call takes that of the task and the same
        # blocks. Outside the shapes, the solve without blocks gives the bits
        # of the reference.
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), IB.Fast()), X)
        Bs = B[:, 1:16]
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(Bs), ws, IB.Fast()),
                         IB.trsm!('L', uplo, trans, diag, α, A, copy(Bs), IB.Reference()))
        # The residual within the Fast depth.
        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        M = op_dense(to_reference, A, uplo, trans, diag)
        Xr, Br = to_reference(X), to_reference(α) .* to_reference(B)
        S = abs.(M) * abs.(Xr) + abs.(Br)
        D = IB.rounding_depth(IB.trsm!, IB.Fast(), T, m)
        μ = IB.underflow_weight(IB.trsm!, IB.Fast(), T, α, m) + maximum(i -> abs(M[i, i]), 1:m)
        @test residual_ratio(Br - M * Xr, product_bound(S, D, K, μ, T)) <= 1
    end
    # From the right with op(A) transposed: blocks of columns, forward for an
    # upper op(A) and backward for a lower one.
    function right_blocked(uplo, trans, diag, α, A, B, ws)
        n = size(B, 2)
        ts, g = IB.default_trsm(T), IB.default_gemm(T)
        forward = (uplo == 'U') == (trans == 'N')
        op(c, r) = trans == 'N' ? view(A, c, r) : view(A, r, c)
        blocks = forward ? [j:min(j + nb - 1, n) for j in 1:nb:n] :
                 [max(j - nb + 1, 1):j for j in n:-nb:1]
        for (q, c) in enumerate(blocks)
            a = q == 1 ? α : 1
            IB.trsm!('R', uplo, trans, diag, a, view(A, c, c), view(B, :, c), ws, ts)
            rest = forward ? ((last(c) + 1):n) : (1:(first(c) - 1))
            isempty(rest) || IB.gemm!('N', trans, -1, view(B, :, c), op(c, rest), a,
                                      view(B, :, rest), ws, g)
        end
        return B
    end
    for (m, n) in ((32, k0), ((k0 + 1) ÷ 4, k0 + 1)),
        uplo in ('U', 'L'), trans in ('N', T <: Complex ? 'C' : 'T'), diag in ('N', 'U')
        A, _ = triangular_operands(rng, T, uplo, diag, n)
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.5 - 0.25im) : T(-0.5)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n, IB.Fast()))
        X = IB.trsm!('R', uplo, trans, diag, α, A, copy(B), ws, IB.Fast())
        if trans == 'N'
            @test bits_equal(X, IB.trsm!('R', uplo, trans, diag, α, A, copy(B), IB.Reference()))
            continue
        end
        @test bits_equal(X, right_blocked(uplo, trans, diag, α, A, copy(B), ws))
        p = IB.gemm_profile(T, :avx2)
        wp = zeros(UInt8, IB.trsm_workspace_size(T, 'R', m, n, IB.Fast(p)))
        @test bits_equal(IB.trsm!('R', uplo, trans, diag, α, A, copy(B), wp, IB.Fast(p)), X)
        @test bits_equal(IB.trsm!('R', uplo, trans, diag, α, A, copy(B[1:16, :]), ws, IB.Fast()),
                         IB.trsm!('R', uplo, trans, diag, α, A, copy(B[1:16, :]), IB.Reference()))
        # The residual X op(A) - α B within the Fast depth.
        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        M = op_dense(to_reference, A, uplo, trans, diag)
        Xr, Br = to_reference(X), to_reference(α) .* to_reference(B)
        S = abs.(Xr) * abs.(M) + abs.(Br)
        D = IB.rounding_depth(IB.trsm!, IB.Fast(), T, n)
        μ = IB.underflow_weight(IB.trsm!, IB.Fast(), T, α, n) + maximum(i -> abs(M[i, i]), 1:n)
        @test residual_ratio(Br - Xr * M, product_bound(S, D, K, μ, T)) <= 1
    end
    if T in (Float64, ComplexF32)
        @test IB.trsm_workspace_size(T, 'R', 64, k0, IB.Fast()) <= IB.trsm_workspace_size(T, IB.Fast())
        @test IB.rounding_depth(IB.trsm!, IB.Fast(), T, k0) ==
              IB.rounding_depth(IB.trsm!, IB.Reference(), T, k0) + (T <: Complex ? 2 : 1) * cld(k0, nb)
        @test IB.trsm_workspace_size(T, 'L', k0, 64, IB.Fast()) <= IB.trsm_workspace_size(T, IB.Fast())
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M, Vector{UInt8},
                                  typeof(IB.Fast())))
    end
    return nothing
end
