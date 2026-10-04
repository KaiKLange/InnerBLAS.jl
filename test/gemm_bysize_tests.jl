# Tests of `gemm!` with `BySize`, the default algorithm: the same bits with and
# without a workspace, below and above the thresholds, for every pair of flags,
# those of the reference kernel on blocks of `kc` steps; the choice of the
# packed driver by shape; the workspace size and its errors; the parameter
# checks, depth and allocation.

@testitem "gemm!: BySize gives the same bits with and without a workspace" setup = [
    TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(130)
    # The reference kernel on blocks of kc steps.
    function blocked(ta, tb, α, A, B, β, C, kc)
        k = ta == 'N' ? size(A, 2) : size(A, 1)
        pc = 1
        while pc <= k
            kb = min(kc, k - pc + 1)
            Ab = ta == 'N' ? A[:, pc:(pc + kb - 1)] : A[pc:(pc + kb - 1), :]
            Bb = tb == 'N' ? B[pc:(pc + kb - 1), :] : B[:, pc:(pc + kb - 1)]
            IB.gemm!(ta, tb, α, Ab, Bb, pc == 1 ? β : one(real(β)), C, IB.Reference())
            pc += kb
        end
        return C
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        default = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
        @test default isa IB.BySize
        # Small thresholds and blocks, so that small shapes take each driver.
        small = IB.BySize(IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(12, 9, 10), 6, 3, 100)
        shapes = ((7, 6, 5), (3, 20, 20), (20, 3, 20), (20, 20, 2), (25, 22, 31),
                  (70, 65, 300), (64, 16, 600))
        for alg in (default, small), (m, n, k) in shapes, ta in ('N', 'T', 'C'),
            tb in ('N', 'T', 'C')

            α, β = rand(rng, ((R(0.7), zero(R)), (T(0.3), one(R)), (R(-1.2), T(0.4))))
            A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
            B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : randn(rng, T, m, n)
            expected = blocked(ta, tb, α, A, B, β, copy(C0), alg.packed.kc)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg), expected)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg), expected)
            # A larger workspace changes nothing.
            big = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), big, alg), expected)
            # Up to kc steps, the bits of the reference kernel.
            k <= alg.packed.kc && @test bits_equal(expected,
                                                   IB.gemm!(ta, tb, α, A, B, β, copy(C0),
                                                            IB.Reference()))
        end
    end
end

@testitem "gemm!: BySize chooses the packed driver by shape" setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.BySize(IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(192, 256, 2048), 64, 16,
                    64^3)
    N, T, C = IB.NoTrans(), IB.Trans(), IB.ConjTrans()
    # The rows of the tiles are m, or n when both operands are transposed.
    @test IB.packs(alg, N, N, 64, 64, 64)
    @test !IB.packs(alg, N, N, 63, 512, 512)
    @test IB.packs(alg, N, T, 512, 16, 512) && IB.packs(alg, T, N, 512, 512, 16)
    @test !IB.packs(alg, N, N, 512, 15, 512) && !IB.packs(alg, N, N, 512, 512, 15)
    @test !IB.packs(alg, T, T, 512, 63, 512) && IB.packs(alg, C, T, 16, 512, 512)
    # Enough work as well: 64 × 16 × 64 is below 64^3.
    @test !IB.packs(alg, N, N, 64, 16, 64) && IB.packs(alg, N, N, 64, 16, 256)
    # The workspace covers the products that pack with some pair of flags.
    @test IB.gemm_workspace_size(Float64, 16, 512, 512, alg) ==
          IB.gemm_workspace_size(Float64, 16, 512, 512, alg.packed)
    @test IB.gemm_workspace_size(Float64, 63, 63, 512, alg) == 0
    @test IB.gemm_workspace_size(Float64, 100, 100, 100) ==
          IB.gemm_workspace_size(Float64, 100, 100, 100,
                                 IB.default_algorithm(IB.gemm!, zeros(1, 1), zeros(1, 1),
                                                      zeros(1, 1)).packed)
    @test IB.gemm_workspace_size(BigFloat, 100, 100, 100) == 0
    # A short workspace raises an error for a product that packs, before
    # anything is written; no workspace runs the unpacked driver.
    A, B, C0 = randn(80, 70), randn(70, 90), randn(80, 90)
    bytes = IB.gemm_workspace_size(Float64, 80, 90, 70)
    @test bytes > 0
    Cw = copy(C0)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, A, B, 0.5, Cw,
                                        zeros(UInt8, bytes - 1))
    @test Cw == C0
    @test bits_equal(IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0)),
                     IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0), zeros(UInt8, bytes)))
end

@testitem "gemm!: BySize parameters, depth and allocation" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(16, 10, 12)
    for t in ((-1, 0, 0), (0, -1, 0), (0, 0, -1))
        @test_throws ArgumentError IB.BySize(U, P, t...)
    end
    @test_throws ArgumentError IB.dot(randn(3), randn(3), IB.BySize(U, P, 1, 1, 1))
    alg = IB.BySize(U, P, 1, 1, 1)
    for (m, n, k) in ((3, 2, 0), (3, 2, 5), (3, 2, 25))
        @test IB.rounding_depth(IB.gemm!, alg, ComplexF64, m, n, k) ==
              IB.rounding_depth(IB.gemm!, P, ComplexF64, m, n, k)
        @test IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, m, n, k) ==
              IB.underflow_weight(IB.gemm!, P, Float64, -0.5, m, n, k)
    end
    for T in (Float64, ComplexF32)
        M, Ws = Matrix{T}, Vector{UInt8}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Ws))
        @test isempty(allocations(IB.gemm!, T, Transpose{T,M}, M, T, M, Ws))
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), M, M, real(T), Ms, Ws))
    end
end
