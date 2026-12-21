# Tests of `gemm!` with `BySize`, the default algorithm: the same bits with and
# without a workspace, below and above the thresholds, for every pair of flags,
# those of the reference kernel on blocks of `kc` steps; the choice of the
# packed driver by shape; the workspace size and its errors; the parameter
# checks, depth and allocation.

@testitem "gemm!: BySize gives the same bits with and without a workspace" tags = [:products] setup = [
    TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(130)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        default = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
        @test default isa IB.BySize
        # Small thresholds and blocks, so that small shapes take each driver.
        small = IB.BySize(IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(12, 9, 10),
                          IB.PackThreshold(6, 3, 3, 100), IB.PackThreshold(4, 2, 2, 0),
                          IB.PackThreshold(6, 4, 1, 0))
        shapes = ((7, 6, 5), (3, 20, 20), (20, 3, 20), (20, 20, 2), (25, 22, 31),
                  (70, 65, 300), (64, 16, 600))
        neon = IB.gemm_profile(T, :neon).bysize
        for alg in (default, small, neon), (m, n, k) in shapes, ta in ('N', 'T', 'C'),
            tb in ('N', 'T', 'C')

            α, β = ((R(0.7), zero(R)), (T(0.3), one(R)), (R(-1.2), T(0.4)))[rand(rng, 1:3)]
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            expected = blocked_reference(ta, tb, α, A, B, β, copy(C0), alg.packed.kc)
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

@testitem "gemm!: BySize copies a small transposed A" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(131)
    # A product with op(A) transposed, B stored and a wide C copies op(A),
    # conjugated for 'C', by blocks transposed in registers into a workspace
    # that holds it, and runs the unpacked driver of op(A) = A on it: the
    # bits are those of both drivers of op(A) transposed. The shapes cross
    # the blocks of the copy, the rows of a vector and the limits of the rule.
    for T in (Float32, Float64, ComplexF32, ComplexF64), profile in (:default, :avx512)
        alg = profile === :default ? IB.default_gemm(T) : IB.gemm_profile(T, profile).bysize
        P = 64 ÷ sizeof(T)
        V = 64 ÷ sizeof(real(T))
        for m in unique([V - 1, V, V + 1, P + 3, 2V + 1, 33]), n in (4m - 1, 4m, 128, 131),
            k in (1, P - 1, P, P + 1, 2P + 3), ta in ('T', 'C')

            A, B = test_randn(rng, T, k, m), test_randn(rng, T, k, n)
            C = nan_filled(T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
            fa = ta == 'T' ? IB.Trans() : IB.ConjTrans()
            copied = IB.copies_a(alg, IB.layout(A, B, C), fa, IB.NoTrans(), A, m, n, k, ws)
            @test copied == (n >= 128 && n >= 4m && m >= V &&
                             !IB.packs(alg.a_columns, m, n, k))
            got = IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), ws, alg)
            pws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), pws,
                                           alg.packed))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C),
                                           alg.unpacked))
            # The least workspace that the call accepts, which need not hold
            # the copy.
            least = zeros(UInt8, IB.gemm_minimum_workspace(T, m, n, k, alg))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), least, alg))
            length(least) > 0 && @test_throws ArgumentError IB.gemm!(
                ta, 'N', T(0.7), A, B, zero(T), copy(C), zeros(UInt8, length(least) - 1), alg)
        end
    end
end

@testitem "gemm!: BySize chooses the packed driver by shape" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    rng = StableRNG(131)
    const IB = InnerBLAS
    alg = IB.BySize(IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(192, 256, 2048),
                    IB.PackThreshold(64, 16, 16, 64^3), IB.PackThreshold(16, 4, 8, 0),
                    IB.PackThreshold(32, 8, 2, 0))
    N, T, C = IB.NoTrans(), IB.Trans(), IB.ConjTrans()
    # The work test compares exact products: the decision of
    # k >= cld(cld(work, rows), cols) on random and edge values, with work
    # and dimensions near typemax(Int).
    division(t, r, c, k) = r >= t.rows && c >= t.cols && k >= t.k &&
                           (t.work == 0 || (r > 0 && c > 0 && k >= cld(cld(t.work, r), c)))
    edges = (0, 1, 2, 3, 63, 64, 65, typemax(Int) ÷ 2, typemax(Int) - 1, typemax(Int))
    for _ in 1:20_000
        t = IB.PackThreshold(rand(rng, 0:8), rand(rng, 0:8), rand(rng, 0:8),
                             rand(rng, (rand(rng, edges), rand(rng, 0:10^7))))
        r, c, k = (rand(rng, (rand(rng, edges), rand(rng, 0:300))) for _ in 1:3)
        @test IB.packs(t, r, c, k) == division(t, r, c, k)
    end
    t0 = IB.PackThreshold(0, 0, 0, typemax(Int))
    @test IB.packs(t0, typemax(Int), 1, 1) && !IB.packs(t0, typemax(Int) ÷ 2, 1, 1)
    @test IB.packs(t0, typemax(Int) ÷ 2, 2, 2) && !IB.packs(t0, 3, 5, 7)
    # Other integer types, beyond Int, take the divisions.
    for d in (Int128(2)^100, big(2)^200, typemax(UInt64)),
        t in (t0, IB.PackThreshold(1, 1, 1, 64^3))

        @test IB.packs(t, d, 1, 1) == division(t, d, 1, 1)
        @test IB.packs(t, 1, 1, d) == division(t, 1, 1, d)
        @test IB.packs(t, 2, d, 3) == division(t, 2, d, 3)
    end
    # A by columns: m rows, n columns, and enough work.
    @test IB.packs(alg, N, N, 64, 64, 64) && IB.packs(alg, N, T, 512, 16, 512)
    @test !IB.packs(alg, N, N, 63, 512, 512) && !IB.packs(alg, N, C, 512, 15, 512)
    @test !IB.packs(alg, N, N, 512, 512, 15)
    @test !IB.packs(alg, N, N, 64, 16, 64) && IB.packs(alg, N, N, 64, 16, 256)
    # A by rows, with op(B) = B: its own threshold.
    @test IB.packs(alg, T, N, 16, 4, 8) && IB.packs(alg, C, N, 16, 4, 8)
    @test !IB.packs(alg, T, N, 15, 512, 512) && !IB.packs(alg, T, N, 512, 3, 512)
    @test !IB.packs(alg, T, N, 512, 512, 7)
    # Both transposed: the rows are those of transpose(C), n.
    @test IB.packs(alg, T, T, 8, 32, 2) && IB.packs(alg, C, C, 8, 32, 2)
    @test !IB.packs(alg, T, C, 32, 8, 512) && !IB.packs(alg, C, T, 7, 512, 512)
    @test !IB.packs(alg, T, T, 512, 512, 1)
    # The defaults: the thresholds of the type in GEMM_THRESHOLDS, the same for
    # every register file without measured thresholds.
    for T in (Float64, Float32, ComplexF64, ComplexF32)
        d = IB.default_algorithm(IB.gemm!, zeros(T, 1, 1), zeros(T, 1, 1), zeros(T, 1, 1))
        g = IB.type_entry(IB.GEMM_THRESHOLDS.default, T)
        @test (d.a_columns, d.a_rows, d.both, d.rank_k, d.rank_k_transposed,
               d.rank_k_small, d.strides) == values(g)
        # The default is a constant built at load time, equal to a new build.
        @test d === IB.default_gemm(T) === IB.build_default_gemm(T)
        @test IB.GEMM_THRESHOLDS.avx2 === IB.GEMM_THRESHOLDS.default
        @test keys(IB.GEMM_THRESHOLDS) ⊇ keys(IB.GEMM_TILES)
    end
    # The M1 profile avoids packing these small row products, but retains it
    # for large products where packing pays beyond the threshold search range.
    neon64 = IB.gemm_profile(Float64, :neon).bysize
    neon32 = IB.gemm_profile(Float32, :neon).bysize
    neonc32 = IB.gemm_profile(ComplexF32, :neon).bysize
    @test !IB.packs(neon64, IB.Trans(), IB.NoTrans(), 12, 8, 96)
    @test !IB.packs(neon32, IB.Trans(), IB.NoTrans(), 6, 12, 24)
    @test IB.packs(neonc32, IB.NoTrans(), IB.NoTrans(), 1024, 1024, 1024)
    @test !IB.rank_k_packs(neon32, IB.Trans(), 63, 4096)
    @test !IB.rank_k_packs(neon32, IB.Trans(), 64, 215)
    @test IB.rank_k_packs(neon32, IB.Trans(), 64, 216)
    @test IB.rank_k_packs(neon32, IB.Trans(), 96, 96)
    @test IB.syrk_workspace_size(Float32, 63, 4096, neon32) == 0
    A = randn(rng, Float32, 96, 96)
    initial = fill(Float32(NaN), 96, 96)
    expected = IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), IB.Reference())
    workspace = zeros(UInt8, IB.syrk_workspace_size(Float32, 96, 96, neon32))
    @test !isempty(workspace)
    @test bits_equal(IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), workspace, neon32), expected)
    @test bits_equal(IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), neon32), expected)
    @test IB.rank_k_packs(neon32, IB.NoTrans(), 1024, 1024)
    @test IB.rank_k_packs(neonc32, IB.NoTrans(), 1024, 1024)
    # The workspace covers the products that pack with some pair of flags.
    @test IB.gemm_workspace_size(Float64, 16, 512, 512, alg) ==
          IB.gemm_workspace_size(Float64, 16, 512, 512, alg.packed)
    @test IB.gemm_workspace_size(Float64, 15, 7, 512, alg) == 0
    # Fast with the default profile takes the size of the packed default;
    # unprofiled Fast on x86-64 covers its wide tile too (`PLAIN_WIDE_TILE`).
    dflt = IB.Fast(IB.gemm_profile(Float64, :default))
    @test IB.gemm_workspace_size(Float64, 100, 100, 100, dflt) ==
          IB.gemm_workspace_size(Float64, 100, 100, 100,
                                 IB.default_algorithm(IB.gemm!, zeros(1, 1), zeros(1, 1),
                                                      zeros(1, 1)).packed)
    @test IB.gemm_workspace_size(Float64, 100, 100, 100, IB.Fast()) >=
          IB.gemm_workspace_size(Float64, 100, 100, 100, dflt)
    @test (IB.gemm_workspace_size(Float64, 100, 100, 100, IB.Fast()) ==
           IB.gemm_workspace_size(Float64, 100, 100, 100, dflt)) == (Sys.ARCH !== :x86_64)
    @test IB.gemm_workspace_size(BigFloat, 100, 100, 100) == 0
    # A short workspace raises an error for a product that packs, before
    # anything is written; no workspace runs the unpacked driver.
    A, B, C0 = test_randn(rng, Float64, 80, 70), test_randn(rng, Float64, 70, 90),
                test_randn(rng, Float64, 80, 90)
    bytes = IB.gemm_workspace_size(Float64, 80, 90, 70, dflt)
    @test 0 < bytes <= IB.gemm_workspace_size(Float64, 80, 90, 70, IB.Fast())
    for alg in (IB.Fast(), dflt)
        Cw = copy(C0)
        @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, A, B, 0.5, Cw,
                                            zeros(UInt8, bytes - 1), alg)
        @test Cw == C0
    end
    @test bits_equal(IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0), IB.Fast()),
                     IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0), zeros(UInt8, bytes),
                              IB.Fast()))
end

@testitem "gemm!: BySize parameters, depth and allocation" tags = [:products, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(16, 10, 12)
    for t in ((-1, 0, 0, 0), (0, -1, 0, 0), (0, 0, -1, 0), (0, 0, 0, -1),
              (typemax(UInt), 0, 0, 0))
        @test_throws ArgumentError IB.PackThreshold(t...)
    end
    one = IB.PackThreshold(1, 1, 1, 1)
    @test_throws ArgumentError IB.dot(zeros(3), zeros(3), IB.BySize(U, P, one, one, one))
    alg = IB.BySize(U, P, one, one, one)
    for (m, n, k) in ((3, 2, 0), (3, 2, 5), (3, 2, 25))
        @test IB.rounding_depth(IB.gemm!, alg, ComplexF64, m, n, k) ==
              IB.rounding_depth(IB.gemm!, P, ComplexF64, m, n, k)
        @test IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, m, n, k) ==
              IB.underflow_weight(IB.gemm!, P, Float64, -0.5, m, n, k)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.gemm!, T, Transpose{T,M}, M, T, M, Ws))
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), M, M, real(T), Ms, Ws))
    end
end

@testitem "gemm!: BySize packs blocks of a parent by their strides with the same bits" tags = [:products, :allocation] setup = [
    TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(20261108)
    @test_throws ArgumentError IB.StrideThreshold(0, IB.PackThreshold(0, 0, 0, 0))
    never = IB.GEMM_NO_STRIDES.nn
    @test never.unaligned == never.aliased == IB.PackThreshold(typemax(Int), 0, 0, 0)
    @test IB.StrideThreshold(1, never.aliased).unaligned == never.unaligned
    # Every stride threshold of the tables needs 16 rows and columns: outputs
    # of a few rows or columns run slower packed.
    for file in keys(IB.GEMM_THRESHOLDS), T in (Float32, Float64, ComplexF32, ComplexF64),
        s in IB.gemm_thresholds(T, file).strides, p in (s.aliased, s.unaligned)

        @test p === never.aliased || (p.rows >= 16 && p.cols >= 16)
    end
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(192, 256, 2048)
    t = IB.PackThreshold(0, 0, 0, typemax(Int))
    @test IB.BySize(U, P, t, t, t).strides === IB.GEMM_NO_STRIDES
    @test IB.BySize(U, P; a_columns=t, a_rows=t, both=t).strides === IB.GEMM_NO_STRIDES
    stride_alg = IB.BySize(U, P; a_columns=t, a_rows=t, both=t,
                           strides=IB.GEMM_THRESHOLDS.default.Float64.strides)
    @test stride_alg.strides === IB.GEMM_THRESHOLDS.default.Float64.strides
    # The parent of `rows` rows, its blocks of rows and columns, and the flags
    # of the threshold that each pair of flags takes.
    block(P, rows, cols, offset) = view(P, 1:rows, (offset + 1):(offset + cols))
    flags(T) = T <: Complex ? (('N', 'N'), ('N', 'T'), ('N', 'C'), ('T', 'N'), ('T', 'T'),
                               ('C', 'C')) : (('N', 'N'), ('N', 'T'), ('T', 'N'), ('T', 'T'))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        d = IB.default_algorithm(IB.gemm!, T)
        @test d.strides === IB.gemm_thresholds(T, :default).strides
        @test IB.gemm_profile(T, :default).bysize.strides === d.strides
        @test IB.gemm_profile(T, :avx512).bysize.strides === IB.GEMM_NO_STRIDES
        W = 64 ÷ sizeof(R)
        shapes = ((0, 5, 4), (5, 0, 4), (5, 4, 0), (1, 1, 1), (W - 1, 7, 5),
                  (3W + 1, 19, 13), (48, 48, 48), (64, 64, 64), (24, 64, 96), (64, 24, 300))
        reached = 0
        for (m, n, k) in shapes, (ta, tb) in flags(T)
            ra, ca = ta == 'N' ? (m, k) : (k, m)
            rb, cb = tb == 'N' ? (k, n) : (n, k)
            rows = max(ra, rb, m, 1)
            # Dense, odd, 4 KiB and 32 KiB between columns.
            for ld in unique((rows, rows + 1, max(rows, 4096 ÷ sizeof(T)),
                              max(rows, 32768 ÷ sizeof(T))))
                ld * sizeof(T) * (ca + cb) > 2^24 && continue
                PA = test_randn(rng, T, ld, ca + cb)
                A, B = block(PA, ra, ca, 0), block(PA, rb, cb, ca)
                α, β = ((R(0.7), zero(R)), (T(0.3), R(0.5)))[rand(rng, 1:2)]
                PC = iszero(β) ? nan_filled(T, ld, max(n, 1)) : test_randn(rng, T, ld, max(n, 1))
                Cof(Q) = block(Q, m, n, 0)
                fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
                lay = IB.layout(A, B, Cof(PC))
                big = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, d.packed))
                reaches = IB.reaches_strides(d.strides, lay, fa, fb, A, B, m, n, k)
                reached += reaches && !IB.packs(d, fa, fb, m, n, k)
                # The workspace of the packed blocks is needed; the condition
                # holds for the dense, aligned columns of no shape.
                @test IB.packs_aliased(d, big, lay, fa, fb, A, B, m, n, k) == reaches
                IB.packs(d, fa, fb, m, n, k) ||
                    IB.gemm_minimum_workspace(T, m, n, k, d.packed) == 0 ||
                    @test !IB.packs_aliased(d, UInt8[], lay, fa, fb, A, B, m, n, k)
                expected = blocked_reference(ta, tb, α, A, B, β, collect(Cof(PC)), d.packed.kc)
                # The workspace of the query, which does not see the strides.
                query = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, d))
                for ws in (nothing, query, big)
                    Q = copy(PC)
                    if ws === nothing
                        IB.gemm!(ta, tb, α, A, B, β, Cof(Q))
                    else
                        IB.gemm!(ta, tb, α, A, B, β, Cof(Q), ws, d)
                    end
                    @test bits_equal(collect(Cof(Q)), expected)
                    # Rows of the parent outside C keep their values.
                    @test bits_equal(Q[(m + 1):end, :], PC[(m + 1):end, :])
                end
                k <= d.packed.kc && @test bits_equal(expected,
                                                     IB.gemm!(ta, tb, α, A, B, β,
                                                              collect(Cof(PC)),
                                                              IB.Reference()))
            end
        end
        # Some blocks pack by their strides alone.
        @test reached > 0
        # Real columns 32 KiB apart, but not dense columns of 512 bytes.
        if T <: Real
            for (ld, expected) in ((64, false), (32768 ÷ sizeof(T), true))
                PA = zeros(T, ld, 128)
                A, B = block(PA, 64, 64, 0), block(PA, 64, 64, 64)
                @test IB.reaches_strides(d.strides, IB.layout(A, B), IB.NoTrans(), IB.Trans(),
                                         A, B, 64, 64, 64) == expected
            end
        end
        M = typeof(view(zeros(T, 4, 4), 1:2, 1:2))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Vector{UInt8}))
    end
end
