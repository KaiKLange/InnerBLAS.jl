# gemm! with unprofiled Fast, which a call without an algorithm also runs,
# chooses between the default tile and the wide tile once per process
# (PLAIN_WIDE_TILE). Both tiles give the same bits; a call with a workspace
# never times and allocates nothing.

@testitem "plain tile: gemm! with unprofiled Fast gives the bits of the default tile with either tile" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261114)
    states = (IB.PLAIN_TILE_OPEN, IB.PLAIN_TILE_TIMING, IB.PLAIN_TILE_DEFAULT,
              IB.PLAIN_TILE_WIDE)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        choice = IB.plain_tile_choice(T)
        wide = IB.plain_wide(T)
        dflt = IB.Fast(IB.gemm_profile(T, :default))
        @test (choice === nothing) == (wide === nothing) == (Sys.ARCH !== :x86_64)
        saved = choice === nothing ? nothing : (@atomic choice.state)
        try
            # For transposed Float32 A the default tile can require packing
            # while the wide tile accepts an empty workspace. Check both
            # spellings of the operation and both public Fast entry points.
            if T === Float32
                A, B, C = ones(T, 32, 48), ones(T, 32, 12), zeros(T, 48, 12)
                required = IB.gemm_minimum_workspace(T, 48, 12, 32, IB.default_gemm(T))
                @test required > 0
                room = zeros(UInt8, required)
                if choice !== nothing
                    @test IB.gemm_minimum_workspace(T, 48, 12, 32, wide.profile.bysize) == 0
                end
                for state in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE)
                    choice === nothing || (@atomic choice.state = state)
                    for args in ((), (IB.Fast(),))
                        fill!(C, -1)
                        @test_throws ArgumentError IB.gemm!('T', 'N', 1, A, B, 0, C, UInt8[], args...)
                        @test_throws ArgumentError IB.gemm!(1, transpose(A), B, 0, C, room[2:end], args...)
                        @test all(==(-1), C)
                        IB.gemm!(1, transpose(A), B, 0, C, room, args...)
                        @test all(==(32), C)
                    end
                end
            end
            for (m, n, k) in ((0, 3, 2), (1, 1, 1), (3, 5, 4), (8, 8, 8), (9, 7, 13),
                              (17, 16, 33), (40, 23, 31), (70, 65, 129), (130, 70, 300))
                A, B = test_randn(rng, T, m, k), test_randn(rng, T, k, n)
                At = permutedims(A)
                C0 = test_randn(rng, T, m, n)
                bytes = IB.gemm_workspace_size(T, m, n, k)
                # The queries without an algorithm and of unprofiled Fast
                # cover both tiles.
                small = IB.gemm_workspace_size(T, m, n, k, dflt)
                @test bytes == IB.gemm_workspace_size(T, m, n, k, IB.Fast()) >= small
                @test IB.gemm_workspace_size(T) == IB.gemm_workspace_size(T, IB.Fast()) >=
                      IB.gemm_workspace_size(T, dflt)
                wide === nothing ? (@test bytes == small) :
                (@test bytes == max(small, IB.gemm_workspace_size(T, m, n, k, wide)))
                ws = zeros(UInt8, bytes)
                short = zeros(UInt8, small)
                expected = IB.gemm!(0.7, A, B, 0.3, copy(C0), short, dflt)
                for state in (choice === nothing ? (0,) : states)
                    choice === nothing || @atomic choice.state = state
                    @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), ws), expected)
                    @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0), ws), expected)
                    @test bits_equal(IB.gemm!(0.7, transpose(At), B, 0.3, copy(C0), ws), expected)
                    for alg in (IB.Fast(), IB.Fast(gemm_dots_max=0))
                        @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), ws, alg), expected)
                        @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0), ws, alg),
                                         expected)
                        # A workspace for the default tile alone is accepted
                        # whatever the process chose.
                        @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), short, alg), expected)
                        @test bits_equal(IB.gemm!('N', 'N', 0.7, A, B, 0.3, copy(C0), short, alg),
                                         expected)
                    end
                    @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), short), expected)
                    # A call with a workspace never times.
                    choice === nothing || @test (@atomic choice.state) == state
                    # Fast with a profile does not read the choice and never times.
                    @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), dflt), expected)
                    choice === nothing || @test (@atomic choice.state) == state
                    if state != IB.PLAIN_TILE_OPEN
                        @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0)), expected)
                        @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0)), expected)
                        @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), IB.Fast()), expected)
                        @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0), IB.Fast()),
                                         expected)
                        # A call during the timing of another caller keeps the
                        # default tile and does not change the state.
                        choice === nothing || @test (@atomic choice.state) == state
                    end
                end
            end
            if choice !== nothing
                # The first call without a workspace times the tiles once.
                @atomic choice.state = IB.PLAIN_TILE_OPEN
                A = test_randn(rng, T, 5, 5)
                IB.gemm!(1, A, A, 0, similar(A))
                first_choice = @atomic choice.state
                @test first_choice in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE)
                IB.gemm!(1, A, A, 0, similar(A))
                @test (@atomic choice.state) == first_choice
                # A call with Fast() and without a workspace times them as well.
                @atomic choice.state = IB.PLAIN_TILE_OPEN
                IB.gemm!('N', 'N', 1, A, A, 0, similar(A), IB.Fast())
                @test (@atomic choice.state) in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE)
                @atomic choice.state = IB.PLAIN_TILE_OPEN
                IB.gemm!(1, A, A, 0, similar(A), IB.Fast())
                @test (@atomic choice.state) in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE)
                # The wide tile serves the shapes of the rule of PLAIN_WIDE_TILE.
                @atomic choice.state = IB.PLAIN_TILE_WIDE
                rule = IB.PLAIN_WIDE_TILE
                rows = rule.row_bytes ÷ sizeof(T)
                wide(ta, tb, m, n, k=99) = IB.plain_gemm_wide(ta, tb, k, zeros(T, 1, 1),
                                                              zeros(T, 1, 1), zeros(T, m, n),
                                                              false)
                for tb in (false, true)
                    @test !wide(false, tb, rows, 99)
                    @test wide(false, tb, rows + 1, 1)
                end
                @test !wide(true, true, 99, rows)
                @test wide(true, true, 1, rows + 1)
                inner = IB.type_entry(rule.transposed_inner, T)
                @test wide(true, true, 1, rows + 1, inner)
                inner > 1 && @test !wide(true, true, 1, rows + 1, inner - 1)
                @test IB.plain_inner('N', zeros(T, 2, 3)) == 3
                @test IB.plain_inner('c', zeros(T, 2, 3)) == 2
                @test IB.plain_inner(transpose(zeros(T, 2, 3))) == 2
                tall = rule.transposed_row_bytes ÷ sizeof(T)
                columns = IB.type_entry(rule.transposed_columns, T)
                @test !wide(true, false, tall - 1, 99)
                @test wide(true, false, tall, columns)
                columns > 1 && @test !wide(true, false, 99, columns - 1)
                @test IB.plain_transposed('T') && IB.plain_transposed('c')
                @test !IB.plain_transposed('N') && !IB.plain_transposed('n')
                long = zeros(T, tall, 2)
                @test IB.plain_transposed(transpose(long)) && IB.plain_transposed(long')
                @test !IB.plain_transposed(long)
                # A call of each form runs the selected tile with the bits of the
                # default tile.
                A, B = test_randn(rng, T, 40, 40), test_randn(rng, T, 40, 40)
                for (ta, tb) in (('N', 'N'), ('T', 'N'), ('N', 'T'), ('T', 'T'), ('n', 'c'))
                    want = IB.gemm!(ta, tb, 1, A, B, 0, similar(A), dflt)
                    @test isequal(IB.gemm!(ta, tb, 1, A, B, 0, similar(A)), want)
                    @test isequal(IB.gemm!(ta, tb, 1, A, B, 0, similar(A), IB.Fast()), want)
                end
                # The public call with unprofiled Fast takes the wide tile, with
                # the thresholds of the caller, when a workspace holds its blocks.
                C = zeros(T, 99, 99)
                room = zeros(UInt8, IB.gemm_workspace_size(T, 99, 99, 99))
                tile = IB.plain_wide(T)
                least = IB.gemm_minimum_workspace(T, 99, 99, 99, tile.profile.bysize)
                @test 0 < least <= length(room)
                tight = zeros(UInt8, least - 1)
                reads(alg, ws) = IB.fast_gemm_wide(alg, false, false, 99, C, C, C, ws)
                custom = IB.Fast(gemm_dots_max=3, qr_crossover=7)
                for alg in (IB.Fast(), custom)
                    @test reads(alg, nothing) && reads(alg, room) && !reads(alg, tight)
                    @test !IB.fast_gemm_wide(alg, false, false, 99, C, C, zeros(T, 2, 99), room)
                end
                # Other algorithms have no such test: a call without a
                # workspace leaves an untimed choice untimed.
                @atomic choice.state = IB.PLAIN_TILE_OPEN
                for alg in (dflt, tile, IB.default_algorithm(IB.gemm!, T), IB.Reference())
                    IB.gemm!(1, A, B, 0, similar(A), alg)
                    IB.gemm!('N', 'N', 1, A, B, 0, similar(A), alg)
                    @test (@atomic choice.state) == IB.PLAIN_TILE_OPEN
                    @test !hasmethod(IB.fast_gemm_wide, Tuple{typeof(alg),Bool,Bool,Int,
                                                              Matrix{T},Matrix{T},Matrix{T},
                                                              Nothing})
                end
                @atomic choice.state = IB.PLAIN_TILE_WIDE
                @test IB.fast_wide(IB.Fast(), T) === tile
                selected = IB.fast_wide(custom, T)
                @test selected.profile === tile.profile && typeof(selected) === typeof(tile)
                @test selected.gemm_dots_max == 3 && selected.qr_crossover == 7
                @atomic choice.state = IB.PLAIN_TILE_DEFAULT
                @test !reads(IB.Fast(), nothing) && !reads(IB.Fast(), room)
                @test !IB.plain_gemm_wide(false, false, 99, long, long, zeros(T, 99, 99), true)
            end
        finally
            choice === nothing || @atomic choice.state = saved
        end
    end
    # Arrays of different element types and other element types have no choice.
    @test !IB.plain_gemm_wide(false, false, 2, zeros(Float32, 99, 2), zeros(99, 2), zeros(99, 2),
                              true)
    @test !IB.plain_gemm_wide(false, false, 2, zeros(Int, 99, 2), zeros(Int, 99, 2), zeros(Int, 99, 2),
                              true)
    @test IB.plain_wide(BigFloat) === nothing
end

@testitem "plain tile: gemm! with a workspace allocates nothing" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, W = Matrix{T}, Vector{UInt8}
        # The form with flags is checked in test/gemm_tests.jl.
        @test isempty(allocations(IB.gemm!, T, M, M, T, M, W))
        @test isempty(allocations(IB.gemm!, T, M, M, T, M, W, typeof(IB.Fast())))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, W, typeof(IB.Fast())))
        choice = IB.plain_tile_choice(T)
        choice === nothing && continue
        saved = @atomic choice.state
        try
            # After the timing, a small call without a workspace allocates nothing.
            A, C = ones(T, 20, 20), zeros(T, 20, 20)
            for state in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE, IB.PLAIN_TILE_TIMING)
                @atomic choice.state = state
                IB.gemm!(one(T), A, A, zero(T), C)
                @test (@allocated IB.gemm!(one(T), A, A, zero(T), C)) == 0
                IB.gemm!(one(T), A, A, zero(T), C, IB.Fast())
                @test (@allocated IB.gemm!(one(T), A, A, zero(T), C, IB.Fast())) == 0
            end
        finally
            @atomic choice.state = saved
        end
    end
end
