# The blocks of Fast `trsm!` for one element type: the left side from the
# order `TRSM_FAST_ORDER` and the right side with op(A) transposed against
# the documented composition, the bits with a profile and with the workspace
# of the task, the solve without blocks outside the shapes, the residual, and
# for two of the types the
# queries, the depth and allocation, and the left shapes that take the
# blocks on x86-64 only, through the entry for one architecture. One item
# per element type bounds the compilation of an item.
using LinearAlgebra, StableRNGs
const IB = InnerBLAS
# The left shapes that take the blocks on x86-64 only, as rows and columns
# of `B` and the flags of `op(A)`.
function x86_shapes(::Type{T}) where {T}
    S = IB.TRSM_FAST_SINGLE
    T === Float32 && return ((S.least, 32, ('N', 'T')), (S.least + 15, S.least + 15, ('N', 'T')),
                             (S.most, S.most ÷ 2, ('N', 'T')))
    H = IB.TRSM_FAST_THIN
    T === Float64 && return ((first(H.orders), H.columns, ('T',)), (513, 31, ('T',)),
                             (last(H.orders), 31, ('T',)))
    return ()
end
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
    # The left shapes that take the blocks on x86-64 only: the documented
    # composition with the rules of that architecture, the bits of the
    # reference with those of another, the workspace of the query of each,
    # and the residual within the Fast depth.
    entry(uplo, trans, α, A, B, ws, alg, arch) =
        IB.trsm_checked!(true, uplo == 'U', IB.op_flag(trans, T), false, α, A, B, ws, alg,
                         Val(arch))
    for (m, n, transes) in x86_shapes(T), uplo in ('U', 'L'), trans in transes
        @test IB.trsm_blocks(T, true, m, n, :x86_64)
        @test !IB.trsm_blocks(T, true, m, n, :aarch64)
        A, _ = triangular_operands(rng, T, uplo, 'N', m)
        B = test_randn(rng, T, m, n)
        α = T(-0.5)
        expected = IB.trsm!('L', uplo, trans, 'N', α, A, copy(B), IB.Reference())
        large = zeros(UInt8, IB.trsm_workspace_size(T, IB.Fast()))
        composed = blocked(uplo, trans, 'N', α, A, copy(B), large)
        @test !bits_equal(composed, expected)
        for alg in (IB.Fast(), IB.Fast(IB.gemm_profile(T, :avx512)))
            bytes = IB.trsm_fast_workspace(T, 'L', m, n, alg, :x86_64)
            other = IB.trsm_fast_workspace(T, 'L', m, n, alg, :aarch64)
            @test bytes >= other
            @test IB.trsm_workspace_size(T, 'L', m, n, alg) ==
                  IB.trsm_fast_workspace(T, 'L', m, n, alg, Sys.ARCH)
            X = entry(uplo, trans, α, A, copy(B), zeros(UInt8, bytes), alg, :x86_64)
            @test bits_equal(X, composed)
            @test bits_equal(entry(uplo, trans, α, A, copy(B), zeros(UInt8, other), alg, :aarch64),
                             expected)
            for short in (bytes > 0 ? unique((bytes - 1, 0)) : ())
                C = copy(B)
                @test_throws ArgumentError entry(uplo, trans, α, A, C, zeros(UInt8, short), alg,
                                                 :x86_64)
                @test bits_equal(C, B)
            end
        end
        R = real(reference_type(T))
        M = op_dense(to_reference, A, uplo, trans, 'N')
        Xr, Br = to_reference(composed), to_reference(α) .* to_reference(B)
        S = abs.(M) * abs.(Xr) + abs.(Br)
        D = IB.rounding_depth(IB.trsm!, IB.Fast(), T, m)
        @test D > IB.rounding_depth(IB.trsm!, IB.Reference(), T, m)
        μ = IB.underflow_weight(IB.trsm!, IB.Fast(), T, α, m) + maximum(i -> abs(M[i, i]), 1:m)
        @test residual_ratio(Br - M * Xr, product_bound(S, D, one(R), μ, T)) <= 1
        # The public entry takes the rules of the host.
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', m, n, IB.Fast()))
        @test bits_equal(IB.trsm!('L', uplo, trans, 'N', α, A, copy(B), ws, IB.Fast()),
                         entry(uplo, trans, α, A, copy(B), ws, IB.Fast(), Sys.ARCH))
        @test bits_equal(IB.trsm!('L', uplo, trans, 'N', α, A, copy(B), IB.Fast()),
                         entry(uplo, trans, α, A, copy(B), ws, IB.Fast(), Sys.ARCH))
    end
    # With `op(A) = A` the thin Float64 shapes keep the solve without blocks
    # on both architectures and require the workspace of that solve, the
    # query of the algorithm that `Fast` resolves to. The query of `Fast`
    # covers the blocks, which the transposed call takes on x86-64; where it
    # holds more bytes than the solve without blocks needs, the transposed
    # call requires them.
    grown = 0
    for (m, n) in (T === Float64 ? ((480, 24), (512, 24), (513, 31)) : ())
        A, _ = triangular_operands(rng, T, 'L', 'N', m)
        B = test_randn(rng, T, m, n)
        expected = IB.trsm!('L', 'L', 'N', 'N', -0.5, A, copy(B), IB.Reference())
        transposed = IB.trsm!('L', 'L', 'T', 'N', -0.5, A, copy(B), IB.Reference())
        for alg in (IB.Fast(), IB.Fast(IB.gemm_profile(T, :avx512))), arch in (:x86_64, :aarch64)
            resolved = IB.fast_tiles(alg, IB.default_algorithm(IB.trsm!, A, B), T)
            own = IB.trsm_workspace_size(T, 'L', m, n, resolved)
            bytes = IB.trsm_fast_workspace(T, 'L', m, n, alg, arch)
            @test IB.trsm_fast_workspace(T, 'L', m, n, alg, arch, false) == own
            @test arch === :x86_64 ? bytes >= own : bytes == own
            for len in unique((own, bytes))
                @test bits_equal(entry('L', 'N', -0.5, A, copy(B), zeros(UInt8, len), alg, arch),
                                 expected)
            end
            if own > 0
                C = copy(B)
                @test_throws ArgumentError entry('L', 'N', -0.5, A, C, zeros(UInt8, own - 1), alg,
                                                 arch)
                @test bits_equal(C, B)
            end
            if bytes > own
                grown += 1
                C = copy(B)
                @test_throws ArgumentError entry('L', 'T', -0.5, A, C, zeros(UInt8, own), alg, arch)
                @test bits_equal(C, B)
            elseif arch === :aarch64
                @test bits_equal(entry('L', 'T', -0.5, A, copy(B), zeros(UInt8, own), alg, arch),
                                 transposed)
            end
        end
        # Where `Fast()` solves the shape without a workspace, the public
        # entry takes an empty one, also for arrays of two element types,
        # which take the reference kernel and the same check.
        fast = IB.Fast()
        if IB.trsm_fast_workspace(T, 'L', m, n, fast, :x86_64, false) == 0
            @test IB.trsm_fast_workspace(T, 'L', m, n, fast, :x86_64) > 0
            @test bits_equal(IB.trsm!('L', 'L', 'N', 'N', -0.5, A, copy(B), UInt8[], fast),
                             expected)
            A32 = Matrix{Float32}(A)
            mixed = IB.trsm!('L', 'L', 'N', 'N', -0.5, A32, copy(B), IB.Reference())
            @test bits_equal(entry('L', 'N', -0.5, A32, copy(B), UInt8[], fast, :x86_64), mixed)
        end
    end
    T === Float64 && @test grown > 0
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
