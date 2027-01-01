using LinearAlgebra, StableRNGs
const IB = InnerBLAS
function check_thin_solve(::Type{T}, uplo, trans, m, n, fa::F) where {T,F}
    rng = StableRNG(20270101)
    A, _ = triangular_operands(rng, T, uplo, 'N', m)
    B = test_randn(rng, T, m, n)
    α = T(0.5 - 0.25im)
    p = IB.gemm_profile(T, :avx512)
    alg = IB.Fast(p)
    minimum = IB.trsm_workspace_size(T, 'L', m, n, p.trsm)
    bytes = IB.trsm_fast_workspace(T, 'L', m, n, alg, :x86_64)
    @test IB.trsm_fast_workspace(T, 'L', m, n, alg, :aarch64) == minimum
    @test IB.trsm_fast_workspace(T, 'R', m, n, alg, :x86_64) ==
          IB.trsm_workspace_size(T, 'R', m, n, p.trsm)
    @test IB.trsm_workspace_size(T, 'L', m, n, alg) ==
          (Sys.ARCH === :x86_64 ? bytes : minimum)
    @test 0 < bytes <= IB.trsm_workspace_size(T, alg)
    run!(C, ws) = IB.trsm_checked!(Val(true), uplo == 'U', fa, false, α, A, C, ws, alg,
                                  Val(:x86_64))
    storage = fill(0xa5, bytes + 2)
    ws = view(storage, 2:(bytes + 1))
    C = copy(B)
    @test run!(C, ws) === C
    @test any(!=(0xa5), ws)
    @test first(storage) == last(storage) == 0xa5
    old = fill(0xa5, bytes)
    X = IB.trsm_checked!(Val(true), uplo == 'U', fa, false, α, A, copy(B), old, p.trsm)
    @test all(==(0xa5), old)
    IB.trsm_checked!(Val(true), uplo == 'U', fa, true, α, A, copy(B), old, alg,
                     Val(:x86_64))
    @test all(==(0xa5), old)
    @test bits_equal(C, X)
    @test bits_equal(C, IB.trsm!('L', uplo, trans, 'N', α, A, copy(B), IB.Reference()))
    ref = LinearAlgebra.BLAS.trsm('L', uplo, trans, 'N', α, A, B)
    @test isapprox(C, ref; rtol=64 * m * eps(real(T)))
    copyto!(C, B)
    @test (@allocated run!(C, ws)) == 0
    if trans == 'N'
        @test minimum == 0
        # Mixed operands cannot use the packed solve. Its buffers remain optional.
        R = real.(A)
        Y = IB.trsm_checked!(Val(true), uplo == 'U', fa, false, α, R, copy(B), UInt8[],
                             alg, Val(:x86_64))
        @test bits_equal(Y, IB.trsm!('L', uplo, trans, 'N', α, R, copy(B), IB.Reference()))
        for len in (0, bytes - 1)
            short = fill(0xa5, len)
            @test bits_equal(run!(copy(B), short), X)
            @test all(==(0xa5), short)
        end
    else
        # The profile already requires the full buffer for the plain solve.
        @test minimum == bytes
        copyto!(C, B)
        @test_throws ArgumentError run!(C, zeros(UInt8, bytes - 1))
        @test bits_equal(C, B)
    end
end
