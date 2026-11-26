# gemm! without an algorithm chooses between the default tile and the wide
# tile once per process (PLAIN_WIDE_TILE). Both tiles give the same bits; a
# call with a workspace never times and allocates nothing. The other Level 3
# kernels without an algorithm read the choice for the shapes of
# PLAIN_WIDE_ORDERS.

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
                    want = IB.gemm!(ta, tb, 1, A, B, 0, similar(A), IB.Fast())
                    @test isequal(IB.gemm!(ta, tb, 1, A, B, 0, similar(A)), want)
                end
                @atomic choice.state = IB.PLAIN_TILE_DEFAULT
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

@testitem "plain tile: the other Level 3 kernels without an algorithm run either tile" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261124)
    rule = IB.PLAIN_WIDE_ORDERS
    work = IB.TASK_WORKSPACE_WORK
    @test work == 64^3
    close(a, b, n) = norm(a - b) <= 64 * n * eps(real(eltype(b))) * max(norm(b), 1)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        choice = IB.plain_tile_choice(T)
        products = IB.plain_wide_products(T)
        @test (choice === nothing) == (products === nothing) == (Sys.ARCH !== :x86_64)
        # The shapes of the rule.
        shape = IB.plain_wide_shape
        tri = IB.type_entry(rule.triangle, T)
        for f in (IB.syrk!, IB.herk!, IB.syr2k!, IB.her2k!, IB.gemmt!)
            @test shape(f, T, false, tri, 1) && !shape(f, T, false, tri - 1, 9999)
            @test shape(f, T, true, 128, 128) && !shape(f, T, true, 127, 128)
        end
        for f in (IB.symm!, IB.hemm!)
            @test shape(f, T, 'L', 64, 64) && !shape(f, T, 'L', 63, 64)
            @test shape(f, T, 'r', 64, 64) && !shape(f, T, 'R', 64, 63)
        end
        @test shape(IB.trmm!, T, 'L', false, rule.trmm_left, 1) == (T <: Real)
        @test !shape(IB.trmm!, T, 'L', false, rule.trmm_left - 1, 999)
        @test shape(IB.trmm!, T, 'l', true, 128, rule.trmm_left_columns) == (T <: Real)
        @test !shape(IB.trmm!, T, 'L', true, 128, rule.trmm_left_columns - 1)
        @test !shape(IB.trmm!, T, 'L', true, 64, rule.trmm_left_columns)
        @test shape(IB.trmm!, T, 'R', false, 1, rule.trmm_right)
        @test !shape(IB.trmm!, T, 'R', true, 999, rule.trmm_right - 1)
        @test shape(IB.trsm!, T, 'L', false, rule.trsm, 1)
        @test !shape(IB.trsm!, T, 'L', true, rule.trsm - 1, 999)
        @test shape(IB.trsm!, T, 'R', true, 1, rule.trsm)
        @test !shape(IB.trsm!, T, 'R', false, 999, 999)
        @test !shape(IB.trsm!, T, 'R', true, 999, rule.trsm - 1)
        order = IB.type_entry(rule.factorization, T)
        @test shape(IB.potrf!, T, order) && !shape(IB.potrf!, T, order - 1)
        for f in (IB.getrf!, IB.geqrf!)
            @test shape(f, T, order, 999) && shape(f, T, 999, order)
            @test !shape(f, T, order - 1, 999)
        end
        order = IB.type_entry(rule.potri, T)
        @test shape(IB.potri!, T, order) && !shape(IB.potri!, T, order - 1)
        @test shape(IB.trtri!, T, rule.trtri) == (T <: Real)
        @test !shape(IB.trtri!, T, rule.trtri - 1)
        # Arrays of two element types, and a process without the choice, keep
        # the default tile.
        @test !IB.plain_kernel_wide(IB.syrk!, nothing, (false, 999, 999), zeros(T, 1, 1),
                                    zeros(BigFloat, 1, 1))
        if choice !== nothing
            # A workspace below the query of the wide tile keeps the default
            # tile, and the call raises no error.
            saved = @atomic choice.state
            @atomic choice.state = IB.PLAIN_TILE_WIDE
            try
                P = test_randn(rng, T, 300, 300)
                bytes = IB.syrk_workspace_size(T, 300, 300, products)
                @test bytes > 0
                @test IB.plain_kernel_wide(IB.syrk!, zeros(UInt8, bytes), (false, 300, 300), P, P)
                @test !IB.plain_kernel_wide(IB.syrk!, zeros(UInt8, bytes - 1),
                                            (false, 300, 300), P, P)
                least = IB.syrk_workspace_size(T, 300, 300, IB.Fast())
                C = IB.syrk!('U', 'N', 1, P, 0, zeros(T, 300, 300), zeros(UInt8, least))
                @test close(C, IB.syrk!('U', 'N', 1, P, 0, zeros(T, 300, 300), IB.Fast()), 300)
            finally
                @atomic choice.state = saved
            end
        end

        n, k, big = 260, 40, 520
        a = one(real(T))
        tc = T <: Complex ? 'C' : 'T'
        K, Kt = test_randn(rng, T, n, k), test_randn(rng, T, k, n)
        C0, B0, R0 = test_randn(rng, T, n, n), test_randn(rng, T, n, k), test_randn(rng, T, k, n)
        A = test_randn(rng, T, n, n) + n * I
        S = Matrix{T}(A * A' + n * I)
        G = test_randn(rng, T, big, big) + big * I
        X0, Y0 = test_randn(rng, T, big, 9), test_randn(rng, T, 9, big)
        first_array(r) = r isa Tuple ? r[1] : r
        calls = [
            (IB.syrk!, (false, n, k), w -> IB.syrk!('U', 'N', a, K, a, copy(C0), w...), n),
            (IB.syrk!, (true, n, k), w -> IB.syrk!('L', 'T', a, Kt, a, copy(C0), w...), n),
            (IB.herk!, (false, n, k), w -> IB.herk!('L', 'N', a, K, a, copy(C0), w...), n),
            (IB.syr2k!, (false, n, k), w -> IB.syr2k!('U', 'N', a, K, K, a, copy(C0), w...), n),
            (IB.her2k!, (true, n, k), w -> IB.her2k!('U', tc, a, Kt, Kt, a, copy(C0), w...), n),
            (IB.gemmt!, (false, n, k), w -> IB.gemmt!('L', 'N', 'N', a, K, Kt, a, copy(C0), w...), n),
            (IB.symm!, ('L', n, k), w -> IB.symm!('L', 'U', a, S, B0, a, copy(B0), w...), n),
            (IB.hemm!, ('R', k, n), w -> IB.hemm!('R', 'L', a, S, R0, a, copy(R0), w...), n),
            (IB.trmm!, ('L', false, n, k), w -> IB.trmm!('L', 'U', 'N', 'N', a, A, copy(B0), w...), n),
            (IB.trmm!, ('L', true, n, k), w -> IB.trmm!('L', 'L', tc, 'U', a, A, copy(B0), w...), n),
            (IB.trmm!, ('R', false, 9, big), w -> IB.trmm!('R', 'U', 'N', 'N', a, G, copy(Y0), w...), big),
            (IB.trsm!, ('L', false, big, 9), w -> IB.trsm!('L', 'U', 'N', 'N', a, G, copy(X0), w...), big),
            (IB.trsm!, ('R', true, 9, big), w -> IB.trsm!('R', 'L', tc, 'N', a, G, copy(Y0), w...), big),
            (IB.trsm!, ('R', false, k, n), w -> IB.trsm!('R', 'U', 'N', 'N', a, A, copy(R0), w...), n),
            (IB.potrf!, (n,), w -> IB.potrf!('L', copy(S), w...), n),
            (IB.getrf!, (n, n), w -> IB.getrf!(copy(A), zeros(Int, n), w...), n),
            (IB.geqrf!, (n, n), w -> IB.geqrf!(copy(A), zeros(T, n), w...), n),
            (IB.trtri!, (big,), w -> IB.trtri!('U', 'N', copy(G), w...), big),
            (IB.potri!, (n,), w -> IB.potri!('U', copy(A), w...), n)]
        ws = zeros(UInt8, 1 << 26)
        saved = choice === nothing ? nothing : (@atomic choice.state)
        try
            for (f, dims, call, order) in calls
                choice === nothing || @atomic choice.state = IB.PLAIN_TILE_DEFAULT
                expected = first_array(call((ws, IB.Fast())))
                for state in (choice === nothing ? (0,) :
                              (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE, IB.PLAIN_TILE_OPEN))
                    choice === nothing || @atomic choice.state = state
                    # A call with a workspace never times.
                    r = first_array(call((ws,)))
                    @test close(r, expected, order)
                    choice === nothing || @test (@atomic choice.state) == state
                    f === IB.trsm! && @test bits_equal(r, expected)
                    state == IB.PLAIN_TILE_OPEN && continue
                    r = first_array(call(()))
                    @test close(r, expected, order)
                    f === IB.trsm! && @test bits_equal(r, expected)
                    choice === nothing || @test (@atomic choice.state) == state
                end
                if choice !== nothing
                    # A call without a workspace times the tiles for a shape of
                    # the rule only.
                    @atomic choice.state = IB.PLAIN_TILE_OPEN
                    @test close(first_array(call(())), expected, order)
                    timed = (@atomic choice.state) != IB.PLAIN_TILE_OPEN
                    @test timed == IB.plain_wide_shape(f, T, dims...)
                end
            end
        finally
            choice === nothing || @atomic choice.state = saved
        end
        # The queries without an algorithm cover both choices.
        for alg in (products === nothing ? (IB.Fast(),) : (IB.Fast(), products))
            @test IB.syrk_workspace_size(T, n, k) >= IB.syrk_workspace_size(T, n, k, alg)
            @test IB.gemmt_workspace_size(T, n, k) >= IB.gemmt_workspace_size(T, n, k, alg)
            @test IB.symm_workspace_size(T, 'L', n, k) >= IB.symm_workspace_size(T, 'L', n, k, alg)
            @test IB.trmm_workspace_size(T, 'L', n, k) >= IB.trmm_workspace_size(T, 'L', n, k, alg)
            @test IB.trsm_workspace_size(T, 'L', big, 9) >=
                  IB.trsm_workspace_size(T, 'L', big, 9, alg)
            @test IB.potrf_workspace_size(T, n) >= IB.potrf_workspace_size(T, n, alg)
            @test IB.getrf_workspace_size(T, n, n) >= IB.getrf_workspace_size(T, n, n, alg)
            @test IB.geqrf_workspace_size(T, n, n) >= IB.geqrf_workspace_size(T, n, n, alg)
            @test IB.trtri_workspace_size(T, big) >= IB.trtri_workspace_size(T, big, alg)
            @test IB.potri_workspace_size(T, n) >= IB.potri_workspace_size(T, n, alg)
            for q in (IB.syrk_workspace_size, IB.gemmt_workspace_size, IB.symm_workspace_size,
                      IB.trsm_workspace_size, IB.potrf_workspace_size, IB.getrf_workspace_size,
                      IB.trtri_workspace_size, IB.potri_workspace_size)
                @test q(T) >= q(T, alg)
            end
        end
    end
end

@testitem "plain tile: the other Level 3 kernels with a workspace allocate nothing" tags = [:products, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        choice = IB.plain_tile_choice(T)
        choice === nothing && continue
        n = 260
        a = one(real(T))
        A = Matrix{T}(I, n, n) .* 4 .+ one(T) / 8
        C, B = zeros(T, n, n), ones(T, n, 40)
        ipiv = zeros(Int, n)
        ws = zeros(UInt8, 1 << 26)
        saved = @atomic choice.state
        try
            for state in (IB.PLAIN_TILE_DEFAULT, IB.PLAIN_TILE_WIDE)
                @atomic choice.state = state
                IB.syrk!('U', 'N', a, B, a, C, ws)
                @test (@allocated IB.syrk!('U', 'N', a, B, a, C, ws)) == 0
                IB.symm!('L', 'U', a, A, B, a, copy(B), ws)
                D = copy(B)
                @test (@allocated IB.symm!('L', 'U', a, A, B, a, D, ws)) == 0
                IB.trmm!('L', 'U', 'N', 'N', a, A, D, ws)
                @test (@allocated IB.trmm!('L', 'U', 'N', 'N', a, A, D, ws)) == 0
                F = copy(A)
                IB.getrf!(F, ipiv, ws)
                copyto!(F, A)
                @test (@allocated IB.getrf!(F, ipiv, ws)) == 0
                copyto!(F, A)
                IB.potrf!('U', F, ws)
                copyto!(F, A)
                @test (@allocated IB.potrf!('U', F, ws)) == 0
            end
        finally
            @atomic choice.state = saved
        end
    end
end
