# The diagonal blocks of the packed solves of `trsm!` with `Fast` and the
# `:avx512` profile (`TRSM_FAST_DIAGONAL`) for one element type and the
# sides of `sides`: through the entry for one architecture, the bits of the
# solve with the `kc` of the algorithm and of the reference, the written part
# of the workspace, a short workspace, the call without one, `α = 0` and
# allocation, and the same selection for an algorithm without a static
# type, as the cache of `Tuned` holds it. One item per element type bounds
# the compilation of an item.
using LinearAlgebra, StableRNGs
const IB = InnerBLAS

# The rule as documented, for the packed tile of the `:avx512` profile with
# `kc` unknowns per block.
function documented_kc(::Type{T}, left, trans, m, n, kc) where {T}
    D = IB.TRSM_FAST_DIAGONAL
    k = left ? m : n
    k > kc || return kc
    left && return T <: Complex && n < D.columns && k in D.orders ? D.thin : kc
    m >= D.rows || return kc
    trans == 'N' && m > k && return kc
    orders = trans == 'N' ? (T <: Complex ? D.plain : D.real) :
             (T <: Complex ? D.transposed : 1:0)
    return k in orders ? D.right : kc
end

function check_fast_trsm_diagonal(::Type{T}, sides) where {T}
    rng = StableRNG(20261225)
    D = IB.TRSM_FAST_DIAGONAL
    alg = IB.Fast(IB.gemm_profile(T, :avx512))
    # The entry of `trsm!` with `Fast` for one architecture.
    entry(side, uplo, trans, diag, α, A, B, ws, arch) =
        IB.trsm_checked!(side == 'L', uplo == 'U', IB.op_flag(trans, T), diag == 'U', α, A, B,
                         ws, alg, Val(arch))
    function written(side, uplo, trans, diag, α, A, B, bytes, arch)
        ws = fill(0xa5, bytes)
        X = entry(side, uplo, trans, diag, α, A, copy(B), ws, arch)
        return X, count(!=(0xa5), ws)
    end
    # Returns whether a rule applies to the solve and the solve packs.
    function check_solve(side, uplo, trans, diag, m, n)
        k = side == 'L' ? m : n
        A, _ = triangular_operands(rng, T, uplo, diag, k)
        B = test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.5 - 0.25im) : T(-0.5)
        expected = IB.trsm!(side, uplo, trans, diag, α, A, copy(B), IB.Reference())
        bytes = IB.trsm_workspace_size(T, side, m, n, alg)
        X, x = written(side, uplo, trans, diag, α, A, B, bytes, :x86_64)
        Y, y = written(side, uplo, trans, diag, α, A, B, bytes, :aarch64)
        # The bits of the solve with the `kc` of the algorithm and of the reference.
        @test bits_equal(X, Y)
        @test bits_equal(X, expected)
        s = IB.trsm_side_algorithm(alg.profile.trsm, Val(side == 'L'))
        ruled = documented_kc(T, side == 'L', trans, m, n, s.packed.kc) != s.packed.kc
        # A packed solve with a rule leaves a part of the queried workspace unwritten.
        if ruled && y > 0
            @test 0 < x < y <= bytes
        else
            @test x == y
        end
        reference = LinearAlgebra.BLAS.trsm(side, uplo, trans, diag, α, A, B)
        @test isapprox(X, reference; rtol=64 * k * eps(real(T)))
        for short in (bytes > 0 ? unique((bytes - 1, 0)) : ())
            C = copy(B)
            @test_throws ArgumentError entry(side, uplo, trans, diag, α, A, C,
                                             zeros(UInt8, short), :x86_64)
            @test bits_equal(C, B)
        end
        # Without a workspace the call takes that of the task or runs unpacked.
        @test bits_equal(IB.trsm!(side, uplo, trans, diag, α, A, copy(B), alg), expected)
        # `α = 0` writes zeros over NaNs.
        Z = entry(side, uplo, trans, diag, 0, A, fill(T(NaN), m, n), zeros(UInt8, bytes),
                  :x86_64)
        @test all(iszero, Z)
        return ruled && y > 0
    end
    LinearAlgebra.BLAS.set_num_threads(1)
    ruled = 0
    if 'R' in sides
        # A real `B` with `op(A)` transposed takes the blocks of
        # `TRSM_FAST_BLOCK` at these shapes, and not the packed solve.
        lo, hi = extrema(T <: Complex ? D.plain : D.real)
        for uplo in ('L', 'U'), trans in (T <: Complex ? ('N', 'T', 'C') : ('N',)),
            diag in ('N', 'U')

            ruled += check_solve('R', uplo, trans, diag, D.rows, lo)
            ruled += check_solve('R', uplo, trans, diag, lo + 1, lo + 1)
        end
        # The ends of the rows and of the orders.
        for (m, n) in ((D.rows - 1, lo), (D.rows, lo - 1), (D.rows, hi), (D.rows, hi + 1),
                       (D.rows, last(D.transposed) + 1))
            ruled += check_solve('R', 'L', T <: Complex ? 'C' : 'N', 'N', m, n)
            ruled += check_solve('R', 'U', 'N', 'U', m, n)
        end
        # With `op(A) = A` the rule ends at as many rows of `B` as the
        # order; with `op(A)` conjugated a complex `B` of more rows keeps it.
        for (m, n) in ((lo, lo), (lo + 1, lo), (2 * lo, lo))
            before = ruled
            ruled += check_solve('R', 'L', 'N', 'N', m, n)
            @test (ruled > before) == (m == lo)
            if T <: Complex
                before = ruled
                ruled += check_solve('R', 'U', 'C', 'N', m, n)
                @test ruled > before
            end
        end
    end
    if 'L' in sides
        # A thin `B`; with `op(A)` transposed the profile solves it unpacked.
        lo, hi = extrema(D.orders)
        for uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            ruled += check_solve('L', uplo, trans, diag, 513, 16)
            ruled += check_solve('L', uplo, trans, diag, 640, D.columns - 1)
        end
        # The ends of the orders and of the columns.
        for (m, n) in ((lo - 1, 16), (lo, 16), (480, D.columns), (hi, 8), (hi + 1, 8))
            ruled += check_solve('L', 'L', 'N', 'N', m, n)
            ruled += check_solve('L', 'U', 'N', 'U', m, n)
        end
    end
    if 'R' in sides
        # The profile with another label keeps the rule, which is decided by
        # the tile. An algorithm of `Fast{Tuned}` takes the out-of-line
        # solve on x86-64 whatever it resolves to, and the solve selects the
        # blocks of an algorithm without a static type as of a typed one.
        lo = first(T <: Complex ? D.plain : D.real)
        A, _ = triangular_operands(rng, T, 'L', 'N', lo)
        B = test_randn(rng, T, lo, lo)
        p = alg.profile
        bytes = IB.trsm_workspace_size(T, 'R', lo, lo, alg)
        fa = IB.op_flag('N', T)
        function side_written(solve)
            ws = fill(0xa5, bytes)
            return solve(copy(B), ws), count(!=(0xa5), ws)
        end
        X, x = side_written((C, ws) -> IB.trsm_checked!(false, false, fa, false, 0.5, A, C, ws,
                                                        alg, Val(:x86_64)))
        Y, y = side_written((C, ws) -> IB.trsm_checked!(false, false, fa, false, 0.5, A, C, ws,
                                                        alg, Val(:aarch64)))
        @test 0 < x < y <= bytes
        measured = IB.Fast(IB.GemmProfile(:measured, p.unpacked, p.packed, p.bysize, p.trsm))
        Z, z = side_written((C, ws) -> IB.trsm_checked!(false, false, fa, false, 0.5, A, C, ws,
                                                        measured, Val(:x86_64)))
        @test z == x
        @test bits_equal(Z, X)
        boxed = Base.inferencebarrier(p.trsm)
        @test IB.fast_side_call(IB.Fast(IB.Tuned()), boxed, T, Val(:x86_64))
        @test !IB.fast_side_call(IB.Fast(IB.Tuned()), boxed, T, Val(:aarch64))
        for (arch, bytes_written) in ((:x86_64, x), (:aarch64, y))
            V, v = side_written((C, ws) -> IB.trsm_fast_side!(false, false, fa, false, 0.5, A, C,
                                                              ws, boxed, Val(arch)))
            @test v == bytes_written
            @test bits_equal(V, X)
        end
        # `Fast(Tuned())` with the `:avx512` profile stored for `Tuned`,
        # which holds in a process whose first stored profile is this one.
        pin_tuned_profiles!(:avx512)
        if IB.tuned_profile(T) === p
            W, w = side_written((C, ws) -> IB.trsm_checked!(false, false, fa, false, 0.5, A, C,
                                                            ws, IB.Fast(IB.Tuned()),
                                                            Val(:x86_64)))
            @test w == x
            @test bits_equal(W, X)
        end
    end
    # The solves with a rule allocate nothing.
    solve!(side, trans, α, A, B, ws) = IB.trsm!(side, 'L', trans, 'N', α, A, B, ws, alg)
    A, _ = triangular_operands(rng, T, 'L', 'N', 512)
    if 'R' in sides
        B = test_randn(rng, T, 512, 512)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'R', 512, 512, alg))
        solve!('R', 'N', 0.5, A, B, ws)
        @test (@allocated solve!('R', 'N', 0.5, A, B, ws)) == 0
    end
    if 'L' in sides
        B = test_randn(rng, T, 512, 16)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', 512, 16, alg))
        solve!('L', 'N', 0.5, A, B, ws)
        @test (@allocated solve!('L', 'N', 0.5, A, B, ws)) == 0
    end
    return ruled
end
