# gemm! without an algorithm chooses between the default tile and the wide
# tile once per process (PLAIN_WIDE_TILE). Both tiles give the same bits; a
# call with a workspace never times and allocates nothing.

@testitem "plain tile: gemm! without an algorithm gives the bits of Fast() with either tile" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261114)
    states = (IB.PLAIN_TILE_OPEN, IB.PLAIN_TILE_TIMING, IB.PLAIN_TILE_DEFAULT,
              IB.PLAIN_TILE_WIDE)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        choice = IB.plain_tile_choice(T)
        wide = IB.plain_wide(T)
        @test (choice === nothing) == (wide === nothing) == (Sys.ARCH !== :x86_64)
        saved = choice === nothing ? nothing : (@atomic choice.state)
        try
            for (m, n, k) in ((0, 3, 2), (1, 1, 1), (3, 5, 4), (8, 8, 8), (9, 7, 13),
                              (17, 16, 33), (40, 23, 31), (70, 65, 129), (130, 70, 300))
                A, B = test_randn(rng, T, m, k), test_randn(rng, T, k, n)
                At = permutedims(A)
                C0 = test_randn(rng, T, m, n)
                bytes = IB.gemm_workspace_size(T, m, n, k)
                # The query without an algorithm covers both tiles.
                @test bytes >= IB.gemm_workspace_size(T, m, n, k, IB.Fast())
                wide === nothing || @test bytes >= IB.gemm_workspace_size(T, m, n, k, wide)
                ws = zeros(UInt8, bytes)
                expected = IB.gemm!(0.7, A, B, 0.3, copy(C0), IB.Fast())
                for state in (choice === nothing ? (0,) : states)
                    choice === nothing || @atomic choice.state = state
                    @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0), ws), expected)
                    @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0), ws), expected)
                    @test bits_equal(IB.gemm!(0.7, transpose(At), B, 0.3, copy(C0), ws), expected)
                    # A call with a workspace never times.
                    choice === nothing || @test (@atomic choice.state) == state
                    if state != IB.PLAIN_TILE_OPEN
                        @test bits_equal(IB.gemm!(0.7, A, B, 0.3, copy(C0)), expected)
                        @test bits_equal(IB.gemm!('T', 'N', 0.7, At, B, 0.3, copy(C0)), expected)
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
                # The wide tile serves outputs whose columns exceed row_bytes.
                @atomic choice.state = IB.PLAIN_TILE_WIDE
                rows = IB.PLAIN_WIDE_TILE.row_bytes ÷ sizeof(T)
                short, long = zeros(T, rows, 2), zeros(T, rows + 1, 2)
                @test !IB.plain_gemm_wide(short, short, short, false)
                @test IB.plain_gemm_wide(long, long, long, false)
                @test IB.plain_gemm_wide(transpose(long), long, long, false)
                @atomic choice.state = IB.PLAIN_TILE_DEFAULT
                @test !IB.plain_gemm_wide(long, long, long, true)
            end
        finally
            choice === nothing || @atomic choice.state = saved
        end
    end
    # Arrays of different element types and other element types have no choice.
    @test !IB.plain_gemm_wide(zeros(Float32, 99, 2), zeros(99, 2), zeros(99, 2), true)
    @test !IB.plain_gemm_wide(zeros(Int, 99, 2), zeros(Int, 99, 2), zeros(Int, 99, 2), true)
    @test IB.plain_wide(BigFloat) === nothing
end

@testitem "plain tile: gemm! with a workspace allocates nothing" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, W = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.gemm!, T, M, M, T, M, W))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, W))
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
            end
        finally
            @atomic choice.state = saved
        end
    end
end
