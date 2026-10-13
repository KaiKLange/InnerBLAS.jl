# Tests of the profiles of `gemm!`: the table of tiles by register file, the
# chooser that times them, and that every profile gives the same bits, those
# of the reference kernel unpacked and those of the reference kernel on blocks
# of `PROFILE_KC` steps packed.

@testitem "gemm profiles: table" begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in keys(IB.GEMM_TILES)
        p = IB.gemm_profile(T, file)
        @test p.register_file === file
        tiles = T <: Complex ? IB.GEMM_TILES[file].complex : IB.GEMM_TILES[file].real
        bytes, R, NR, KU = first(tiles)
        W = bytes ÷ sizeof(real(T))
        # The blocks of the rows of A of the register file, from 1 to W steps.
        row_bytes = IB.type_entry(IB.GEMM_ROW_BLOCK_BYTES[file], T)
        KB = clamp(row_bytes ÷ sizeof(T), 1, W)
        if T === ComplexF64
            KB = clamp(IB.type_entry(IB.GEMM_ROW_BLOCK_BYTES.default, T) ÷ sizeof(T), 1, W)
        end
        @test p.unpacked === IB.Unpacked{W,R,NR,KU,KB}()
        @test p.packed isa IB.Packed{W,R,NR,KU}
        @test p.packed.kc == IB.PROFILE_KC
        g = IB.type_entry(IB.GEMM_THRESHOLDS[file], T)
        w = IB.TrsmThreshold(IB.TRSM_PACK_THRESHOLD)
        @test p.bysize === IB.BySize(p.unpacked, p.packed, g.a_columns, g.a_rows, g.both, w, w,
                                     g.rank_k, g.rank_k_transposed)
        # trsm!: the left tile of the register file with the packed algorithm
        # of the profile on the left, and the profile's BySize on the right.
        lb, lR, lNR, lKU = (T <: Complex ? IB.TRSM_LEFT_TILES[file].complex :
                            IB.TRSM_LEFT_TILES[file].real)
        lW = lb ÷ sizeof(real(T))
        lKB = T === ComplexF64 ? min(4, lW) : lW
        @test p.trsm isa IB.Sided
        @test p.trsm.left.unpacked === IB.Unpacked{lW,lR,lNR,lKU,lKB}()
        @test p.trsm.left.packed === p.packed
        th = IB.type_entry(IB.TRSM_THRESHOLDS[file], T)
        @test (p.trsm.left.trsm, p.trsm.left.trsm_transposed) === th.left
        @test (p.trsm.right.trsm, p.trsm.right.trsm_transposed) === th.right
        @test (p.trsm.right.unpacked, p.trsm.right.packed) === (p.unpacked, p.packed)
        @test (p.trsm.left.a_columns, p.trsm.left.a_rows, p.trsm.left.both) ==
              (g.a_columns, g.a_rows, g.both)
        # mc is a whole number of micro-panels.
        @test p.packed.mc % (R * W) == 0
    end
    # Every tile of the table is a valid tile for every type.
    for file in keys(IB.GEMM_TILES), T in (Float32, Float64, ComplexF32, ComplexF64)
        tiles = T <: Complex ? IB.GEMM_TILES[file].complex : IB.GEMM_TILES[file].real
        for (bytes, R, NR, KU) in tiles
            @test IB.RegisterTile{bytes ÷ sizeof(real(T)),R,NR,KU}() isa IB.RegisterTile
        end
    end
    # Other element types take the reference kernel.
    p = IB.gemm_profile(BigFloat, :avx2)
    @test p.unpacked === IB.Reference() && p.packed === IB.Reference() &&
          p.bysize === IB.Reference()
    @test p.trsm === IB.Reference()
    @test_throws ArgumentError IB.gemm_profile(Float64, :sse2)
    @test keys(IB.TRSM_LEFT_TILES) == keys(IB.GEMM_TILES)
    @test keys(IB.GEMM_ROW_BLOCK_BYTES) == (:default, keys(IB.GEMM_TILES)...)
    # The default reads blocks of 32 bytes of the rows of A in Float64 and
    # whole vectors in the other types.
    @test IB.default_gemm(Float64).unpacked === IB.Unpacked{8,1,6,1,4}()
    @test IB.default_gemm(Float32).unpacked === IB.Unpacked{16,1,6,1,16}()
    @test IB.default_gemm(ComplexF32).unpacked === IB.Unpacked{8,1,6,1,8}()
    @test typeof(IB.gemm_profile(Float64, :neon).unpacked) === IB.Unpacked{8,1,6,1,1}
    @test typeof(IB.gemm_profile(Float32, :neon).unpacked) === IB.Unpacked{16,1,6,1,4}
    @test typeof(IB.gemm_profile(Float32, :avx2).unpacked) === IB.Unpacked{16,1,6,1,4}
    # The thresholds of the default except where the tiles were measured.
    @test keys(IB.TRSM_THRESHOLDS) == (:default, keys(IB.GEMM_TILES)...)
    th = IB.TRSM_THRESHOLDS
    @test th.avx2 === th.neon === th.default
end

@testitem "gemm profiles: equivalent row-block candidates" begin
    const IB = InnerBLAS
    files = keys(IB.GEMM_TILES)
    # The AVX2 ComplexF64 profile can reuse the complete portable algorithm.
    @test IB.gemm_profile(ComplexF64, :avx2).bysize === IB.default_gemm(ComplexF64)
    @test IB.default_gemm(ComplexF64).unpacked === IB.Unpacked{4,1,6,1,4}()
    # ComplexF64 has one candidate, independent of
    # the requested row-byte count. Explicit Unpacked constructors stay literal.
    for T in (ComplexF32, ComplexF64), file in files, tile in IB.GEMM_TILES[file].complex
        bytes, R, NR, KU = tile
        W = bytes ÷ sizeof(real(T))
        fallback = T === ComplexF64
        if fallback
            steps = IB.profile_row_steps(T, tile, files)
            @test length(steps) == 1
            canonical = first(IB.profile_algorithms(T, tile, 0))
            for row_bytes in (16, 32, 64, 128)
                @test first(IB.profile_algorithms(T, tile, row_bytes)) === canonical
            end
        end
        @test IB.Unpacked{W,R,NR,KU,1}() isa IB.Unpacked{W,R,NR,KU,1}
    end
    # Real tiles and the one-vector ComplexF32 AVX2 tile still measure distinct
    # row loads; their block settings are not interchangeable.
    @test IB.profile_row_steps(Float64, (64, 1, 6, 1), files) == [2, 8, 1, 4]
    @test IB.profile_row_steps(ComplexF32, (32, 1, 6, 1), files) == [2, 8]
    # Full-tile scalar fallback does not imply that edge tiles ignore KB.
    @test IB.profile_row_steps(ComplexF32, (64, 2, 6, 1), files) == [2, 8]
    @test IB.profile_row_steps(ComplexF32, (32, 2, 4, 1), files) == [2, 8]
end

@testitem "gemm profiles: every profile gives the same bits" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(120)
    # An inner dimension of two blocks of PROFILE_KC steps, sizes that leave
    # partial tiles, and a pair of flags with transposition and conjugation.
    m, n, k = 37, 29, IB.PROFILE_KC + 45
    for T in (Float32, Float64, ComplexF32, ComplexF64), (ta, tb) in (('N', 'N'), ('C', 'T'))
        A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
        B = tb == 'N' ? randn(rng, T, k, n) : randn(rng, T, n, k)
        C0 = randn(rng, T, m, n)
        α, β = T(0.7), real(T)(-0.4)
        reference = IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference())
        # The reference kernel on blocks of PROFILE_KC steps.
        Ab = ta == 'N' ? A[:, 1:IB.PROFILE_KC] : A[1:IB.PROFILE_KC, :]
        Bb = tb == 'N' ? B[1:IB.PROFILE_KC, :] : B[:, 1:IB.PROFILE_KC]
        At = ta == 'N' ? A[:, (IB.PROFILE_KC + 1):k] : A[(IB.PROFILE_KC + 1):k, :]
        Bt = tb == 'N' ? B[(IB.PROFILE_KC + 1):k, :] : B[:, (IB.PROFILE_KC + 1):k]
        blocked = IB.gemm!(ta, tb, α, Ab, Bb, β, copy(C0), IB.Reference())
        IB.gemm!(ta, tb, α, At, Bt, one(real(T)), blocked, IB.Reference())
        for file in keys(IB.GEMM_TILES)
            p = IB.gemm_profile(T, file)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), p.unpacked), reference)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, p.packed))
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, p.packed), blocked)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, p.bysize), blocked)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), p.bysize), blocked)
        end
    end
end

@testitem "gemm profiles: measured" begin
    const IB = InnerBLAS
    for (T, files) in ((Float64, (:avx2, :neon)), (ComplexF32, (:neon,)))
        p, seconds = IB.measure_gemm_profile(T; register_files=files, rounds=2)
        @test p.register_file === :measured
        # One time per distinct tile of the register files, in the order of
        # the table, and the profile of the fastest.
        tiles = unique([t for f in files
                        for t in (T <: Complex ? IB.GEMM_TILES[f].complex :
                                  IB.GEMM_TILES[f].real)])
        @test length(seconds) == length(tiles)
        @test all(s -> 0 < s < Inf, last.(seconds))
        (bytes, R, NR, KU) = tiles[argmin(last.(seconds))]
        # The tile of the fastest, with the blocks of the rows of A of one of
        # the register files or of the default.
        W = bytes ÷ sizeof(real(T))
        steps = [clamp(IB.type_entry(IB.GEMM_ROW_BLOCK_BYTES[f], T) ÷ sizeof(T), 1, W)
                 for f in (files..., :default)]
        @test any(kb -> p.unpacked === IB.Unpacked{W,R,NR,KU,kb}(), steps)
        @test first(seconds[argmin(last.(seconds))]) === IB.Unpacked{W,R,NR,KU}()
        @test p.packed.kc == IB.PROFILE_KC
        @test p.packed isa IB.Packed{bytes ÷ sizeof(real(T)),R,NR,KU}
        # Tile selection is independent of the threshold family: AArch64 uses
        # the measured NEON thresholds even when an x86-sized tile wins.
        file = first(f for f in files
                     if (bytes, R, NR, KU) in (T <: Complex ? IB.GEMM_TILES[f].complex :
                                               IB.GEMM_TILES[f].real))
        family = Sys.ARCH === :aarch64 ? :neon : file
        @test p.trsm.left.unpacked === IB.trsm_left_unpacked(T, family)
        g = IB.type_entry(IB.GEMM_THRESHOLDS[family], T)
        @test (p.bysize.a_columns, p.bysize.a_rows, p.bysize.both, p.bysize.rank_k,
               p.bysize.rank_k_transposed) == values(g)
        th = IB.type_entry(IB.TRSM_THRESHOLDS[family], T)
        @test (p.trsm.left.trsm, p.trsm.left.trsm_transposed) === th.left
        @test (p.trsm.right.trsm, p.trsm.right.trsm_transposed) === th.right
    end
    # A single candidate is the choice.
    p, seconds = IB.measure_gemm_profile(ComplexF32; register_files=(:neon,), rounds=1)
    @test p.unpacked === IB.gemm_profile(ComplexF32, :neon).unpacked
    p, seconds = IB.measure_gemm_profile(BigFloat)
    @test p.unpacked === IB.Reference() && isempty(seconds)
    @test_throws ArgumentError IB.measure_gemm_profile(Float64; rounds=0)
    @test_throws ArgumentError IB.measure_gemm_profile(Float64; register_files=(:sse2,))
end
