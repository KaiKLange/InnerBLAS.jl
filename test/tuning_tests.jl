# Tests of the profiles of `gemm!`: the table of tiles by register file, the
# chooser that times them, and that every profile gives the same bits, those
# of the reference kernel unpacked and those of the reference kernel on blocks
# of `PROFILE_KC` steps packed.

@testitem "gemm profiles: table" tags = [:products] begin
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
        rules = IB.packed_blocks(T, file)
        @test p.bysize === IB.BySize(p.unpacked, p.packed, g.a_columns, g.a_rows, g.both, w, w,
                                     g.rank_k, g.rank_k_transposed, g.rank_k_small,
                                     g.strides; triangle_blocks=rules.triangle,
                                     symmetric_blocks=rules.symmetric, left_blocks=rules.left,
                                     triangle_orders=IB.triangle_orders(T, file))
        # trsm!: the left tile of the register file with the packed algorithm
        # of the profile on both sides, with the named NEON complex right tile.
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
        expected_right = file === :neon && T <: Complex ?
            first(IB.profile_algorithms(T, (32, 2, 4, 1), IB.row_block_bytes(T, file))) : p.unpacked
        @test (p.trsm.right.unpacked, p.trsm.right.packed) === (expected_right, p.packed)
        @test (p.trsm.left.a_columns, p.trsm.left.a_rows, p.trsm.left.both) ==
              (g.a_columns, g.a_rows, g.both)
        # mc is a whole number of micro-panels.
        @test p.packed.mc % (R * W) == 0
    end
    neon = IB.gemm_profile(ComplexF32, :neon).bysize
    for n in (95, 96, 127, 128)
        packed = 96 <= n < 128
        @test IB.rank_k_driver_packs(neon, ComplexF32, IB.ConjTrans(), IB.NoTrans(), n, 5) == packed
        @test !IB.rank_k_driver_packs(neon, ComplexF32, IB.ConjTrans(), IB.ConjTrans(), n, 5)
        @test !IB.rank_k_driver_packs(neon, ComplexF32, IB.NoTrans(), IB.NoTrans(), n, 5)
        @test (IB.syrk_workspace_size(ComplexF32, n, 5, neon) > 0) == packed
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
    # The profile of `:avx512` reads blocks of 64 bytes: whole vectors of
    # the real types, and 8 steps in the edge tiles of ComplexF32.
    @test IB.gemm_profile(Float64, :avx512).unpacked === IB.Unpacked{8,4,6,2,8}()
    @test IB.gemm_profile(Float32, :avx512).unpacked === IB.Unpacked{16,4,6,2,16}()
    @test IB.gemm_profile(ComplexF32, :avx512).unpacked === IB.Unpacked{16,2,6,1,8}()
    @test IB.gemm_profile(ComplexF64, :avx512).unpacked === IB.Unpacked{8,2,6,1,4}()
    # The thresholds of the default except where the tiles were measured.
    @test keys(IB.TRSM_THRESHOLDS) == (:default, keys(IB.GEMM_TILES)...)
    th = IB.TRSM_THRESHOLDS
    @test th.avx2 === th.neon === th.default
end

@testitem "gemm profiles: the test of the first :avx512 tile" tags = [:products] begin
    const IB = InnerBLAS
    types = (Float32, Float64, ComplexF32, ComplexF64)
    for T in types
        p = IB.gemm_profile(T, :avx512)
        tiles = T <: Complex ? IB.GEMM_TILES.avx512.complex : IB.GEMM_TILES.avx512.real
        W, R, NR, KU, KB = typeof(p.unpacked).parameters
        @test (W * sizeof(real(T)), R, NR, KU) === first(tiles)
        # The unpacked and the packed algorithm of the profile and of its
        # `BySize`, and no algorithm without a tile.
        for alg in (p.unpacked, p.packed, p.bysize.unpacked, p.bysize.packed)
            @test IB.first_avx512_tile(alg, T)
        end
        @test !IB.first_avx512_tile(p.bysize, T)
        @test !IB.first_avx512_tile(IB.Reference(), T)
        @test !IB.first_avx512_tile(IB.Fast(p), T)
        # The row block, the spans and the block sizes do not enter, so a
        # measured profile that keeps the tile passes.
        @test IB.first_avx512_tile(IB.Unpacked{W,R,NR,KU,KB == 1 ? 4 : 1}(; row_span=77), T)
        @test IB.first_avx512_tile(IB.Packed{W,R,NR,KU}(2 * W * R, 9, 2 * NR), T)
        # The other tiles of `:avx512`, the tiles of the other register
        # files and of the default algorithm, and the tile with another
        # element type.
        for (bytes, r, nr, ku) in Base.tail(tiles)
            w = bytes ÷ sizeof(real(T))
            @test !IB.first_avx512_tile(IB.Unpacked{w,r,nr,ku}(), T)
            @test !IB.first_avx512_tile(IB.Packed{w,r,nr,ku}(2 * w * r, 9, 2 * nr), T)
        end
        for q in (IB.gemm_profile(T, :default), IB.gemm_profile(T, :avx2),
                  IB.gemm_profile(T, :neon)), alg in (q.unpacked, q.packed)
            @test !IB.first_avx512_tile(alg, T)
        end
        d = IB.default_gemm(T)
        @test !IB.first_avx512_tile(d.unpacked, T) && !IB.first_avx512_tile(d.packed, T)
        for S in types
            S === T || @test !IB.first_avx512_tile(p.unpacked, S)
            S === T || @test !IB.first_avx512_tile(p.packed, S)
        end
        # The test reads types only: its code is a constant.
        for alg in (p.unpacked, p.packed, d.unpacked, IB.Reference())
            code, type = only(Base.code_typed(IB.first_avx512_tile, (typeof(alg), Type{T})))
            @test type === Bool
            @test last(code.code) == Core.ReturnNode(IB.first_avx512_tile(alg, T))
        end
    end
end

@testitem "gemm profiles: equivalent row-block candidates" tags = [:products] begin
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
    # The candidates are a list of their own: an entry of
    # `GEMM_ROW_BLOCK_BYTES` fitted for one register file removes none.
    @test IB.ROW_BLOCK_CANDIDATE_BYTES ===
          (default=(Float64=32, Float32=64, ComplexF64=64, ComplexF32=64),
           avx2=(Float64=16, Float32=16, ComplexF64=16, ComplexF32=16),
           avx512=(Float64=64, Float32=64, ComplexF64=64, ComplexF32=64),
           neon=(Float64=0, Float32=16, ComplexF64=64, ComplexF32=64))
    @test IB.profile_row_steps(Float64, (64, 4, 6, 2), files) == [2, 8, 1, 4]
    @test IB.profile_row_steps(Float32, (64, 4, 6, 2), files) == [4, 16]
    # The panel of rows ranks the blocks of a tile that reads it in blocks:
    # every real tile, and the complex tiles of one vector of 32 bytes. The
    # other ComplexF32 tiles take the block of the table for their register
    # file, which are the tiles of `:avx512` alone: a measurement whose
    # fastest tile is one of `:avx2` or `:neon` times its candidates.
    for file in files, tile in IB.GEMM_TILES[file].real, T in (Float32, Float64)
        @test IB.panel_ranks_row_blocks(T, tile)
    end
    for file in files, tile in IB.GEMM_TILES[file].complex
        @test IB.panel_ranks_row_blocks(ComplexF32, tile) == (file !== :avx512)
        bytes, R, NR, KU = tile
        @test IB.panel_ranks_row_blocks(ComplexF32, tile) == (R == 1 && bytes <= 32)
    end
    for file in files, tile in IB.GEMM_TILES[file].complex
        @test !IB.panel_ranks_row_blocks(ComplexF64, tile)
    end
    @test !any(t -> t in IB.GEMM_TILES.avx512.complex,
               (IB.GEMM_TILES.avx2.complex..., IB.GEMM_TILES.neon.complex...))
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in files,
        tile in (T <: Complex ? IB.GEMM_TILES[file].complex : IB.GEMM_TILES[file].real)

        W = first(tile) ÷ sizeof(real(T))
        @test IB.Unpacked{W,tile[2],tile[3],tile[4],IB.table_row_steps(T, tile, file)}() ===
              first(IB.profile_algorithms(T, tile, IB.row_block_bytes(T, file)))
    end
    @test IB.table_row_steps(ComplexF32, (64, 2, 6, 1), :avx512) == 8
    @test IB.table_row_steps(ComplexF32, (64, 2, 6, 1), :avx2) == 2
end

@testitem "gemm profiles: every profile gives the same bits" tags = [:products] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(120)
    # An inner dimension of two blocks of PROFILE_KC steps, sizes that leave
    # partial tiles, and a pair of flags with transposition and conjugation.
    m, n, k = 37, 29, IB.PROFILE_KC + 45
    for T in (Float32, Float64, ComplexF32, ComplexF64), (ta, tb) in (('N', 'N'), ('C', 'T'))
        A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, m, n)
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
    # With op(A) transposed and a stored B the tiles read the rows of A in
    # the blocks of the profile, KB steps: inner dimensions from none to three
    # blocks and a step, rows and columns around those of a tile, A with a
    # leading dimension above its rows, and beta = 0 with an output of NaN.
    differing = []
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in keys(IB.GEMM_TILES)
        p = IB.gemm_profile(T, file)
        W, R, NR, KU, KB = typeof(p.unpacked).parameters
        for ta in (T <: Complex ? ('T', 'C') : ('T',)), m in (1, W - 1, W, R * W + 1),
            n in (1, NR - 1, NR, NR + 1, 2NR + 1), k in 0:(3KB + 1)

            parent = test_randn(rng, T, k + 3, m)
            A = view(parent, 2:(k + 1), :)
            B = test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, m, n)
            α = T(0.7)
            for β in (real(T)(-0.4), zero(real(T)))
                start = iszero(β) ? fill(T(NaN), m, n) : C0
                reference = IB.gemm!(ta, 'N', α, A, B, β, copy(start), IB.Reference())
                unpacked = IB.gemm!(ta, 'N', α, A, B, β, copy(start), p.unpacked)
                bysize = IB.gemm!(ta, 'N', α, A, B, β, copy(start), p.bysize)
                bits_equal(unpacked, reference) && bits_equal(bysize, reference) ||
                    push!(differing, (T, file, ta, m, n, k, β))
            end
        end
    end
    # The transposed rank-k updates read the rows of A in the same blocks.
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in keys(IB.GEMM_TILES)
        p = IB.gemm_profile(T, file)
        W, R, NR, KU, KB = typeof(p.unpacked).parameters
        for herm in (T <: Complex ? (false, true) : (false,)), uplo in ('U', 'L'),
            n in (1, NR, W + 1, R * W + 1), k in (0, 1, KB - 1, KB, 2KB + 1)

            update! = herm ? IB.herk! : IB.syrk!
            trans = herm ? 'C' : 'T'
            A = test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            reference = update!(uplo, trans, 0.7, A, -0.4, copy(C0), IB.Reference())
            bits_equal(update!(uplo, trans, 0.7, A, -0.4, copy(C0), p.unpacked), reference) &&
                bits_equal(update!(uplo, trans, 0.7, A, -0.4, copy(C0), p.bysize), reference) ||
                push!(differing, (T, file, herm, uplo, n, k))
        end
    end
    @test isempty(differing)
end

@testitem "gemm profiles: measured" tags = [:products] begin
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
        # The first tile within the margin of the fastest.
        chosen = IB.within_margin(last.(seconds))
        (bytes, R, NR, KU) = tiles[chosen]
        # The tile of the fastest, with the blocks of the rows of A of one of
        # the register files or of the default.
        W = bytes ÷ sizeof(real(T))
        steps = [clamp(IB.type_entry(IB.GEMM_ROW_BLOCK_BYTES[f], T) ÷ sizeof(T), 1, W)
                 for f in (files..., :default)]
        @test any(kb -> p.unpacked === IB.Unpacked{W,R,NR,KU,kb}(), steps)
        @test unique(steps) == IB.profile_row_steps(T, (bytes, R, NR, KU), files)
        @test first(seconds[chosen]) === IB.Unpacked{W,R,NR,KU}()
        @test all(s -> s > last(seconds[chosen]) / (1 + IB.PROFILE_MARGIN),
                  last.(seconds[1:(chosen - 1)]))
        @test p.packed.kc == IB.PROFILE_KC
        @test p.packed isa IB.Packed{bytes ÷ sizeof(real(T)),R,NR,KU}
        # Tile selection is independent of the threshold family: AArch64 uses
        # the measured NEON thresholds even when an x86-sized tile wins.
        file = first(f for f in files
                     if (bytes, R, NR, KU) in (T <: Complex ? IB.GEMM_TILES[f].complex :
                                               IB.GEMM_TILES[f].real))
        family = Sys.ARCH === :aarch64 ? :neon : file
        # The triangle orders are the entry of the threshold family for the
        # first tile of `:avx512` alone, the tile that the entries were fitted
        # with.
        @test p.bysize.triangle_orders ===
              (IB.first_avx512_tile(p.unpacked, T) ? IB.triangle_orders(T, family) : (1:0))
        # The block rules of the products on a triangle and of the symmetric
        # products likewise; the rule of the left `trmm!` holds with every
        # tile.
        entry = IB.packed_blocks(T, family)
        fitted_tile = IB.first_avx512_tile(p.packed, T)
        @test p.bysize.triangle_blocks === (fitted_tile ? entry.triangle : IB.PackedBlocks())
        @test p.bysize.symmetric_blocks === (fitted_tile ? entry.symmetric : IB.PackedBlocks())
        @test p.bysize.left_blocks === entry.left
        @test p.trsm.left.unpacked === IB.trsm_left_unpacked(T, family)
        g = IB.type_entry(IB.GEMM_THRESHOLDS[family], T)
        @test (p.bysize.a_columns, p.bysize.a_rows, p.bysize.both, p.bysize.rank_k,
               p.bysize.rank_k_transposed, p.bysize.rank_k_small, p.bysize.strides) ==
              values(g)
        th = IB.type_entry(IB.TRSM_THRESHOLDS[family], T)
        @test (p.trsm.left.trsm, p.trsm.left.trsm_transposed) === th.left
        @test (p.trsm.right.trsm, p.trsm.right.trsm_transposed) === th.right
        # Complex profiles with NEON thresholds solve right sides with 2x4.
        right = p.trsm.right.unpacked
        @test (typeof(right).parameters[2:3]...,) ==
              (family === :neon && T <: Complex ? (2, 4) : (R, NR))
    end
    # Named and measured profiles share the right-side rule.
    p, _ = IB.measure_gemm_profile(ComplexF64; register_files=(:neon,), rounds=1,
                                   threshold_file=:neon)
    @test p.trsm.right.unpacked === IB.gemm_profile(ComplexF64, :neon).trsm.right.unpacked
    p, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   threshold_file=:neon)
    @test p.trsm.right.unpacked === p.unpacked
    # Every ComplexF32 tile of `:avx512` loads elements from the panel of
    # rows, so the measured profile reads the block of the table, whichever
    # of them is the fastest. `:avx2` is first, so that the first of the
    # candidates is not the block of the table.
    @test first(IB.profile_row_steps(ComplexF32, (64, 2, 6, 1), (:avx2, :avx512))) == 2
    p, seconds = IB.measure_gemm_profile(ComplexF32; register_files=(:avx2, :avx512), rounds=1)
    tiles = (IB.GEMM_TILES.avx2.complex..., IB.GEMM_TILES.avx512.complex...)
    tile = tiles[IB.within_margin(last.(seconds))]
    # The profile holds the triangle orders of `:avx512` when its first tile
    # wins on a machine that takes the thresholds of the winner, and no order
    # with every other tile.
    family = IB.measured_threshold_file(nothing, tile in IB.GEMM_TILES.avx2.complex ? :avx2 :
                                                 :avx512)
    @test IB.first_avx512_tile(p.unpacked, ComplexF32) == (tile == (64, 2, 6, 1))
    @test p.bysize.triangle_orders ===
          (tile == (64, 2, 6, 1) ? IB.triangle_orders(ComplexF32, family) : (1:0))
    @test (p.bysize.triangle_blocks, p.bysize.symmetric_blocks) ===
          (tile == (64, 2, 6, 1) ?
           (IB.packed_blocks(ComplexF32, family).triangle,
            IB.packed_blocks(ComplexF32, family).symmetric) :
           (IB.PackedBlocks(), IB.PackedBlocks()))
    if tile in IB.GEMM_TILES.avx512.complex
        @test p.unpacked === first(IB.profile_algorithms(ComplexF32, tile,
                                                         IB.row_block_bytes(ComplexF32, :avx512)))
        @test typeof(p.unpacked).parameters[5] == 8
    else
        @test typeof(p.unpacked).parameters[5] in (2, 8)
    end
    # A single candidate is the choice.
    p, seconds = IB.measure_gemm_profile(ComplexF32; register_files=(:neon,), rounds=1)
    @test p.unpacked === IB.gemm_profile(ComplexF32, :neon).unpacked
    p, seconds = IB.measure_gemm_profile(BigFloat)
    @test p.unpacked === IB.Reference() && isempty(seconds)
    @test_throws ArgumentError IB.measure_gemm_profile(Float64; rounds=0)
    @test_throws ArgumentError IB.measure_gemm_profile(Float64; register_files=(:sse2,))
    # The threshold family follows the order of the register files.
    for files in (:avx2, Set([:avx2, :neon]))
        @test_throws ArgumentError IB.measure_gemm_profile(Float64; register_files=files)
    end
end

@testitem "gemm profiles: weighted row products" tags = [:products, :allocation] setup=[TestUtils] begin
    const IB = InnerBLAS
    shapes = [(3, 2, 5, 2.0), (16, 6, 64, 1.0)]
    @test IB.validate_row_shapes(shapes) == [(3, 2, 5, 1.0), (16, 6, 64, 0.5)]
    @test IB.validate_row_shapes(nothing) === nothing
    # The two candidates trade places when the call frequencies are reversed.
    @test argmin(IB.weighted_row_scores([1., 4., 3., 2.], [2., 1.])) == 1
    @test argmin(IB.weighted_row_scores([1., 4., 3., 2.], [1., 2.])) == 2
    for bad in ([], [(1, 2, 3)], [(0, 2, 3, 1)], [(1.5, 2, 3, 1)],
                [(true, 2, 3, 1)], [(big(typemax(Int)) + 1, 2, 3, 1)],
                [(1, 2, 3, 0)], [(1, 2, 3, -1)], [(1, 2, 3, Inf)],
                [(1, 2, 3, NaN)], [(1, 2, 3, 1im)], [(1, 2, 3, big"1e999")])
        @test_throws ArgumentError IB.measure_gemm_profile(BigFloat; row_shapes=bad)
    end
    for T in (Float64, ComplexF32), kb in (1, 2, 8)
        alg = IB.Unpacked{8,1,6,1,kb}()
        case = IB.RowProductCase(T, alg, 3, 2, 5)
        reference = similar(case.c)
        IB.gemm!('T', 'N', one(real(T)), case.a, case.b, zero(real(T)), reference,
                 IB.Reference())
        @test bits_equal(case.c, reference)
        @test isfinite(IB.tile_seconds(case)) && IB.tile_seconds(case) > 0
        @test @allocated(IB.run_row_product(case)) == 0
    end
    profile, seconds = IB.measure_gemm_profile(ComplexF32;
        register_files=(:avx2,), rounds=1, row_shapes=shapes)
    # The profile takes the first tile within the margin of the least time.
    tile = IB.GEMM_TILES[:avx2].complex[IB.within_margin(last.(seconds))]
    steps = IB.profile_row_steps(ComplexF32, tile, (:avx2,))
    @test any(s -> profile.unpacked === first(IB.profile_algorithms(ComplexF32, tile,
                                                                  s * sizeof(ComplexF32))), steps)
    @test all(s -> isfinite(s) && s > 0, last.(seconds))
end

@testitem "gemm profiles: NEON complex triangular solves" tags = [:products] setup=[TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(955)
    for T in (ComplexF32, ComplexF64), side in ('L', 'R'), uplo in ('L', 'U'),
        flag in ('N', 'T', 'C'), n in (9, 65)
        A = test_randn(rng, T, n, n)
        for i in 1:n
            A[i, i] = T(2n + 2)
        end
        B0 = test_randn(rng, T, (side == 'L' ? (n, 7) : (7, n))...)
        expected = IB.trsm!(side, uplo, flag, 'N', 0.75, A, copy(B0), IB.Reference())
        p = IB.gemm_profile(T, :neon)
        for alg in (p.trsm, p.packed)
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B0)..., alg))
            B = copy(B0)
            IB.trsm!(side, uplo, flag, 'N', 0.75, A, B, ws, alg)
            @test bits_equal(B, expected)
        end
        @test bits_equal(IB.trsm!(side, uplo, flag, 'N', 0.75, A, copy(B0), p.trsm), expected)
    end
end

@testitem "the accessors of the tables" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64), file in keys(IB.GEMM_TILES)
        part = T <: Complex ? :complex : :real
        name = Symbol(T)
        @test IB.gemm_tiles(T, file) === getfield(IB.GEMM_TILES[file], part)
        @test IB.trsm_left_tile(T, file) === getfield(IB.TRSM_LEFT_TILES[file], part)
        for f in (:default, file)
            @test IB.gemm_row_block_bytes(T, f) === getfield(IB.GEMM_ROW_BLOCK_BYTES[f], name)
            @test IB.gemm_thresholds(T, f) === getfield(IB.GEMM_THRESHOLDS[f], name)
            @test IB.trsm_thresholds(T, f) === getfield(IB.TRSM_THRESHOLDS[f], name)
        end
    end
    d = IB.default_algorithm(IB.gemm!, Float64)
    th = IB.gemm_thresholds(Float64, :default)
    @test (d.a_columns, d.a_rows, d.both) === (th.a_columns, th.a_rows, th.both)
    @test_throws ArgumentError IB.gemm_tiles(Float64, :default)
    @test_throws ArgumentError IB.gemm_thresholds(Float64, :sse)
    @test_throws ArgumentError IB.gemm_thresholds(Float16, :default)
    @test_throws ArgumentError IB.trsm_left_tile(BigFloat, :avx2)
end
