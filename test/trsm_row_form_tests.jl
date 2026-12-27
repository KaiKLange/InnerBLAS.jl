# A stored right solve with op(A) transposed and few rows of B runs the left
# tiles on the rows of B from the orders of TRSM_ROW_ORDERS, and a Float32
# left solve of an order of TRSM_LEFT_ROWS the right tile on the rows of B.
# Both forms give the bits of the reference. The right tile of the second
# form is that of the default algorithm, or on x86-64 the tile of the packed
# algorithm of a BySize where that is the first tile of `:avx512`
# (`trsm_row_tile`), for the shapes of `TRSM_LEFT_ROWS.tile`.

@testitem "trsm!: right solves of few rows with op(A) transposed give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(11)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        orders = getfield(IB.TRSM_ROW_ORDERS, Symbol(T))
        for m in 2:(length(orders) + 2), n in orders[min(m - 1, end)] .+ (-1, 0, 1),
            uplo in ('L', 'U'), trans in ('T', 'C'), diag in ('N', 'U')
            A = randn(rng, T, n, n) ./ T(2n) + I
            B = randn(rng, T, m, n)
            ref = IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
            @test bits_equal(IB.trsm!('R', uplo, trans, diag, T(0.5), A, copy(B)), ref)
        end
    end
end

# A left solve of Float32 arrays with an order of TRSM_LEFT_ROWS and enough
# right-hand sides runs the right tile on a transposed copy of chunks of B.
@testitem "trsm!: Float32 left solve grid on the rows of B give the reference bits" tags = [:structured, :sweep] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(12)
    T = Float32
    rows = IB.TRSM_LEFT_ROWS
    small, middle, large = IB.TRSM_LEFT_ROW_BYTES .÷ sizeof(T)
    # The orders at both ends of the range and next to them and around the
    # change of the buffer, and for each the counts of right-hand sides at
    # the least one, at the size of the small buffer and around one and two
    # chunks of the larger one.
    for m in (rows.least - 1, rows.least, 16, 17, 33, 64, 255, 256, 257, rows.most,
              rows.most + 1)
        chunk = (middle ÷ m) & -16
        chunk >= 32 || (chunk = (large ÷ m) & -16)
        counts = unique((rows.columns - 1, rows.columns, rows.columns + 1,
                         max(1, small ÷ m), small ÷ m + 1, chunk - 1, chunk, chunk + 1,
                         2chunk + 5))
        for n in counts, uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
            A = randn(rng, T, m, m) ./ T(2m) + I
            B = randn(rng, T, m, n)
            ref = IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
            d = IB.default_algorithm(IB.trsm!, A, B)
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), d), ref)
            # Above the orders of the row form the call without an algorithm
            # can take the blocks of `Fast`, which change the bits
            # (`TRSM_FAST_SINGLE` on x86-64).
            IB.trsm_blocks(T, true, m, n, Sys.ARCH) ||
                @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B)), ref)
            ws = Vector{UInt8}(undef, IB.trsm_workspace_size(T, 'L', m, n, d))
            @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), ws, d), ref)
        end
    end
end

@testitem "trsm!: Float32 left solves on the rows of B give the reference bits" tags = [:structured] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(12)
    T = Float32
    for (m, n, u, t, d) in ((8, 33, 'L', 'N', 'N'), (9, 32, 'U', 'T', 'U'),
                            (448, 65, 'L', 'C', 'N'), (449, 32, 'U', 'N', 'U'))
        A = randn(rng, T, m, m) ./ T(2m) + I
        B = randn(rng, T, m, n)
        ref = IB.trsm!('L', u, t, d, T(0.5), A, copy(B), IB.Reference())
        # Above the orders of the row form, `Fast` takes the blocks of
        # `TRSM_FAST_SINGLE` on x86-64, and the reproducible default gives
        # the bits of the reference.
        alg = IB.trsm_blocks(T, true, m, n) ? IB.default_algorithm(IB.trsm!, A, B) : IB.Fast()
        @test bits_equal(IB.trsm!('L', u, t, d, T(0.5), A, B, alg), ref)
    end
    # Views with a larger leading dimension take the form in place; the
    # elements of the parents outside the views are unchanged.
    m, n = 20, 70
    Ap = randn(rng, T, m + 3, m) ./ T(2m)
    Bp = randn(rng, T, m + 5, n + 2)
    A = view(Ap, 2:(m + 1), :)
    A .+= I(m)
    B = view(Bp, 3:(m + 2), 2:(n + 1))
    ref = IB.trsm!('L', 'L', 'N', 'N', T(2), Matrix(A), Matrix(B), IB.Reference())
    expected = copy(Bp)
    expected[3:(m + 2), 2:(n + 1)] .= ref
    IB.trsm!('L', 'L', 'N', 'N', T(2), A, B, IB.default_algorithm(IB.trsm!, A, B))
    @test bits_equal(Bp, expected)
end

@testitem "trsm!: selection of the row form tile" tags = [:structured] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        default = IB.default_row_tile(T)
        d = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test default === IB.register_tile(d.right.unpacked)
        for arch in (:x86_64, :aarch64)
            @test IB.trsm_row_tile(d.left.packed, T, Val(arch)) === default
            for file in (:avx2, :neon)
                packed = IB.trsm_side_algorithm(IB.gemm_profile(T, file).trsm, Val(true)).packed
                @test IB.trsm_row_tile(packed, T, Val(arch)) === default
            end
        end
        # The first tile of `:avx512` is the tile of the row form on x86-64
        # only, with every block size of the packed algorithm; the second
        # and third tiles keep the default right tile.
        p = IB.gemm_profile(T, :avx512)
        packed = IB.trsm_side_algorithm(p.trsm, Val(true)).packed
        @test IB.first_avx512_tile(packed, T)
        @test IB.trsm_row_tile(packed, T, Val(:x86_64)) === IB.register_tile(packed)
        @test IB.trsm_row_tile(IB.reblocked(packed, packed.mc, 64, 512), T, Val(:x86_64)) ===
              IB.register_tile(packed)
        @test IB.trsm_row_tile(packed, T, Val(:aarch64)) === default
        @test only(Base.return_types(IB.trsm_row_tile,
                                     (typeof(packed), Type{T}, Val{:x86_64}))) ===
              typeof(IB.register_tile(packed))
        tiles = T <: Complex ? IB.GEMM_TILES.avx512.complex : IB.GEMM_TILES.avx512.real
        for (bytes, r, nr, ku) in tiles[2:end]
            w = bytes ÷ sizeof(real(T))
            other = IB.Packed{w,r,nr,ku}(2 * w * r, 9, 2 * nr)
            @test IB.trsm_row_tile(other, T, Val(:x86_64)) === default
        end
        # The shapes of the row form: left solves of Float32 arrays.
        rows = IB.TRSM_LEFT_ROWS
        left, right = IB.TrsmFlags(Val(true), true, false), IB.TrsmFlags(Val(false), true, false)
        B = zeros(T, 0, 0)
        # The shapes with the tile of the packed algorithm: from order 48,
        # and from order 16 with at least 48 right-hand sides. The other
        # shapes run the default right tile, which the types decide for an
        # algorithm with that tile.
        @test rows.tile == (least=16, order=48, columns=48)
        for (m, n, want) in ((rows.least, rows.columns, false), (15, 4096, false),
                             (16, 47, false), (16, 48, true), (47, 47, false),
                             (47, 48, true), (48, rows.columns, true), (rows.most, 47, true))
            @test IB.row_tile_shape(m, n) == want
            @test IB.default_tile_rows(packed, T, Val(:x86_64), m, n) == !want
            @test !IB.default_tile_rows(packed, T, Val(:aarch64), m, n)
            @test !IB.default_tile_rows(d.left.packed, T, Val(:x86_64), m, n)
            for (bytes, r, nr, ku) in tiles[2:end]
                w = bytes ÷ sizeof(real(T))
                @test !IB.default_tile_rows(IB.Packed{w,r,nr,ku}(2 * w * r, 9, 2 * nr), T,
                                            Val(:x86_64), m, n)
            end
        end
        @test only(Base.return_types(IB.default_tile_rows,
                                     (typeof(d.left.packed), Type{T}, Val{:x86_64}, Int,
                                      Int))) === Bool
        for (m, n, want) in ((rows.least - 1, rows.columns, false),
                             (rows.least, rows.columns, true), (rows.most, rows.columns, true),
                             (rows.most + 1, rows.columns, false),
                             (rows.least, rows.columns - 1, false), (rows.most, 4096, true))
            @test IB.left_row_form(left, T, B, m, n) == (want && T === Float32)
            @test !IB.left_row_form(right, T, B, m, n)
            @test !IB.left_row_form(left, T, zeros(ComplexF16, 0, 0), m, n)
        end
        # The shapes of the row form of Float64 with the first tile of
        # `:avx512` on x86-64: the orders of each flag of `op(A)`, and with
        # `op(A) = A` at most as many columns as rows.
        wide = IB.TRSM_PROFILE_ROWS
        for fa in (IB.NoTrans(), IB.Trans(), IB.ConjTrans())
            orders = fa isa IB.NoTrans ? wide.plain : wide.transposed
            form(alg, arch, flags, m, n, C=B) =
                IB.profile_row_form(alg, Val(arch), flags, fa, T, C, m, n)
            for (m, n, want) in ((first(orders) - 1, wide.columns, false),
                                 (first(orders), wide.columns, true),
                                 (last(orders), wide.columns, true),
                                 (last(orders) + 1, wide.columns, false),
                                 (first(orders), wide.columns - 1, false),
                                 (last(orders), last(orders), true),
                                 (last(orders), last(orders) + 1, !(fa isa IB.NoTrans)))
                @test form(packed, :x86_64, left, m, n) == (want && T === Float64)
                @test !form(packed, :aarch64, left, m, n)
                @test !form(packed, :x86_64, right, m, n)
                @test !form(packed, :x86_64, left, m, n, zeros(Float32, 0, 0))
                @test !form(d.left.packed, :x86_64, left, m, n)
                for (bytes, r, nr, ku) in tiles[2:end]
                    w = bytes ÷ sizeof(real(T))
                    @test !form(IB.Packed{w,r,nr,ku}(2 * w * r, 9, 2 * nr), :x86_64, left, m, n)
                end
            end
        end
    end
end

# The orders cover the remainders of the six columns of the tile of the
# profile and both buffers above the small one; the counts of right-hand
# sides in the support file cover the remainders of the rows of the tile.
# The item runs the kernel entry with the tile of the profile for Float64,
# whose selection is by flag and shape, and `Fast()`: the one item outside
# the sweeps that compiles a row form absent from the package image. The
# grid below adds Float32, the default right tile for Float64 and the
# entries with the algorithms of the profile.
@testitem "trsm!: left solves on the rows of B with the tile of a profile give the reference bits" tags = [:structured, :allocation] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    started = time()
    wide = IB.TRSM_PROFILE_ROWS
    check_trsm_row_tile(Float64, (first(wide.transposed), 97, 98, 99, 100, 101,
                                  last(wide.plain), last(wide.plain) + 1, 193,
                                  last(wide.transposed)); kernel=(:wide,))
    @info "row form with the tile of a profile: seconds" seconds = round(time() - started; digits=1)
end

@testitem "trsm!: left solve grid on the rows of B with the tile of a profile" tags = [:structured, :sweep] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    rows = IB.TRSM_LEFT_ROWS
    check_trsm_row_tile(Float32, vcat((rows.least - 1):130, 131:5:rows.most, 250,
                                      (rows.most - 2):(rows.most + 1)); entries=true,
                        edges=true)
    wide = IB.TRSM_PROFILE_ROWS
    check_trsm_row_tile(Float64, vcat((first(wide.transposed) - 1):130,
                                      131:5:last(wide.transposed), 193,
                                      (last(wide.plain) - 1):(last(wide.plain) + 1),
                                      (last(wide.transposed) - 2):(last(wide.transposed) + 1));
                        entries=true, edges=true)
end
