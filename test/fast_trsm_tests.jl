@testitem "Fast TRSM: selection and triangular contracts" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261103)
    # Fast against the reference, which takes no workspace: the output agrees
    # up to the order of the sums, and the other operands are unchanged.
    function compare_call(args...)
        a = deepcopy(args)
        operands = args[end] isa Vector{UInt8} ? args[1:(end - 1)] : args
        expected = IB.trsm!(deepcopy(operands)..., IB.Reference())
        out = IB.trsm!(a..., IB.Fast())
        @test rounding_close(out, expected, operands)
        for (x, original) in zip(a, operands)
            x === out || @test isequal(x, original)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('N', 'U'),
        k in ((0:49)..., 65)
        m, n = side == 'L' ? (k, 7) : (7, k)
        A = randn(rng, T, k, k) ./ max(k, 1)
        for j in 1:k, i in 1:k
            if (uplo == 'U' ? i > j : i < j) || (i == j && diag == 'U')
                A[i, j] = T(NaN)
            elseif i == j
                A[i, j] += 3
            end
        end
        B = randn(rng, T, m, n)
        compare_call(side, uplo, trans, diag, 0.7, A, B)
        bytes = IB.trsm_workspace_size(T, side, m, n, IB.Fast())
        @test bytes <= IB.trsm_workspace_size(T, IB.Fast())
        compare_call(side, uplo, trans, diag, 0.7, A, B, zeros(UInt8, bytes))
        @test all(isfinite, IB.trsm!(side, uplo, trans, diag, 0.7, A, copy(B), IB.Fast()))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Float64, ComplexF64), side in ('l', 'r')
        A, B = randn(rng, T, 7, 7), randn(rng, T, 7, 7)
        for i in 1:7
            A[i, i] += 10
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, 7, 7, IB.Fast()))
        compare_call(side, 'l', 'c', 'n', 0.7, strided(A), strided(B), ws)
        compare_call(side, 'u', 't', 'n', 0.7, strided(A), strided(B))
    end
    # A larger right solve exercises the packing query and its mixed fallback.
    k = 257
    A = zeros(Float32, k, k)
    for i in 1:k
        A[i, i] = 2
    end
    B = ones(65, k)
    bytes = IB.trsm_workspace_size(Float64, 'R', 65, k, IB.Fast())
    @test bytes > 0
    @test_throws ArgumentError IB.trsm!('R', 'U', 'N', 'N', 1, A, B,
                                       zeros(UInt8, bytes - 1), IB.Fast())
    @test B == ones(65, k)
    compare_call('R', 'U', 'N', 'N', 1, A, B, zeros(UInt8, bytes))
    compare_call('R', 'U', 'N', 'N', 1, Float64.(A), B, zeros(UInt8, bytes))
    # A short workspace raises the error of the query of `Fast` before `B`
    # changes, with and without the blocks of the left side.
    for (side, m, n) in (('R', 65, k), ('L', 512, 32), ('L', 300, 300))
        a = zeros(m == 65 ? k : m, m == 65 ? k : m)
        for i in axes(a, 1)
            a[i, i] = 2
        end
        b = ones(m, n)
        bytes = IB.trsm_workspace_size(Float64, side, m, n, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError IB.trsm!(side, 'L', 'T', 'N', 1, a, b,
                                           zeros(UInt8, bytes - 1), IB.Fast())
        @test b == ones(m, n)
    end
    compare_call('L', 'U', 'N', 'N', 1, BigFloat[2 1; 0 3], ones(BigFloat, 2, 3))
    compare_call('L', 'U', 'N', 'N', 0, fill(NaN, 3, 3), fill(NaN, 3, 2))
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, ones(Int, 2, 2),
                                      ones(Int, 2, 3), IB.Fast())
    @test_throws DimensionMismatch IB.trsm!('L', 'U', 'N', 'N', 1, A, B, IB.Fast())
    @test_throws ArgumentError IB.trsm!('X', 'U', 'N', 'N', 1, A, B, IB.Fast())
end

@testitem "Fast TRSM: accuracy queries and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for k in (0, 7, 257), alg in (IB.default_algorithm(IB.trsm!, T), IB.Reference())
            @test IB.rounding_depth(IB.trsm!, IB.Fast(), T, k) ==
                  IB.rounding_depth(IB.trsm!, alg, T, k)
            @test IB.underflow_weight(IB.trsm!, IB.Fast(), T, 0.7, k) ==
                  IB.underflow_weight(IB.trsm!, alg, T, 0.7, k)
        end
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M,
                                 Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast TRSM: literal and run-time flags with a profile" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    left!(A, B, ws, alg) = IB.trsm!('L', 'L', 'N', 'N', 0.5, A, B, ws, alg)
    right!(A, B, ws, alg) = IB.trsm!('R', 'U', 'C', 'U', 0.5, A, B, ws, alg)
    @noinline dynamic!(side, uplo, trans, diag, A, B, ws, alg) =
        IB.trsm!(side, uplo, trans, diag, 0.5, A, B, ws, alg)

    function check(f::F, side, uplo, op, diag, alg, rng) where {F}
        T, k = ComplexF64, 19
        A, _ = triangular_operands(rng, T, uplo, diag, k)
        m, n = side == 'L' ? (k, 7) : (7, k)
        B = test_randn(rng, T, m, n)
        X = copy(B)
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg))
        @test f(A, X, ws, alg) === X
        @test bits_equal(X, IB.trsm!(side, uplo, op, diag, 0.5, A, copy(B), IB.Reference()))
        @test (@allocated f(A, X, ws, alg)) == 0
        for trans in ('N', 'T', 'C')
            s, u, t, d = lowercase.((side, uplo, trans, diag))
            copyto!(X, B)
            @test dynamic!(s, u, t, d, A, X, ws, alg) === X
            expected = IB.trsm!(side, uplo, trans, diag, 0.5, A, copy(B), IB.Reference())
            @test bits_equal(X, expected)
            reference = BLAS.trsm(side, uplo, trans, diag, T(0.5), A, B)
            @test isapprox(X, reference; rtol=64 * k * eps(real(T)))
            @test (@allocated dynamic!(s, u, t, d, A, X, ws, alg)) == 0
        end
        copyto!(X, B)
        for flags in (('?', uplo, op, diag), (side, '?', op, diag),
                      (side, uplo, '?', diag), (side, uplo, op, '?'))
            @test_throws ArgumentError dynamic!(flags..., A, X, ws, alg)
            @test bits_equal(X, B)
        end
    end

    rng = StableRNG(20270101)
    alg = IB.Fast(IB.gemm_profile(ComplexF64, :avx2))
    check(left!, 'L', 'L', 'N', 'N', alg, rng)
    check(right!, 'R', 'U', 'C', 'U', alg, rng)
    A, _ = triangular_operands(rng, ComplexF64, 'U', 'U', 320)
    B = test_randn(rng, ComplexF64, 64, 320)
    X = copy(B)
    bytes = IB.trsm_workspace_size(ComplexF64, 'R', size(B)..., alg)
    @test bytes > 0
    @test_throws ArgumentError right!(A, X, zeros(UInt8, bytes - 1), alg)
    @test bits_equal(X, B)
end

@testitem "Fast TRSM: blocks of the left side from an order, Float32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(Float32)
end

@testitem "Fast TRSM: blocks of the left side from an order, Float64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(Float64)
end

@testitem "Fast TRSM: blocks of the left side from an order, ComplexF32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(ComplexF32)
end

@testitem "Fast TRSM: blocks of the left side from an order, ComplexF64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_blocks.jl")
    check_fast_trsm_blocks(ComplexF64)
end

@testitem "Fast TRSM: real blocks below order 512" tags = [:structured] begin
    using LinearAlgebra: I
    const IB = InnerBLAS
    let H = IB.TRSM_FAST_THIN, lo = first(IB.TRSM_FAST_THIN.orders),
        hi = last(IB.TRSM_FAST_THIN.orders)

        for (k, r, blocks) in ((lo, H.columns, true), (lo, 31, true), (hi, H.columns, true),
                               (lo - 1, H.columns, false), (lo, H.columns - 1, false),
                               (hi + 1, 31, false))
            @test IB.trsm_blocks(Float64, true, k, r, :x86_64) == blocks
            @test IB.trsm_thin_blocks(Float64, k, r, :x86_64) == blocks
            @test !IB.trsm_blocks(Float64, true, k, r, :aarch64)
            @test !IB.trsm_thin_blocks(Float64, k, r, :aarch64)
            @test !IB.trsm_blocks(Float32, true, k, r, :x86_64)
            @test !IB.trsm_blocks(ComplexF64, true, k, r, :x86_64)
        end
        # 32 columns take the blocks with every flag.
        @test IB.trsm_blocks(Float64, true, lo, 32, :x86_64)
        @test !IB.trsm_thin_blocks(Float64, lo, 32, :x86_64)
    end
    # The shapes of one architecture: the ends of their orders and columns.
    let S = IB.TRSM_FAST_SINGLE
        for (k, r, blocks) in ((S.least, 32, true), (S.least, S.least, true), (S.most, S.most, true),
                               (S.least - 1, S.least - 1, false), (S.least, 31, false),
                               (S.most + 1, S.most + 1, false), (S.most, S.most + 1, false))
            @test IB.trsm_blocks(Float32, true, k, r, :x86_64) == blocks
            @test !IB.trsm_blocks(Float32, true, k, r, :aarch64)
            @test !IB.trsm_blocks(ComplexF32, true, k, r, :x86_64)
            @test IB.trsm_blocks(Float32, false, k, r, :x86_64) ==
                  IB.trsm_blocks(Float32, false, k, r, :aarch64)
        end
    end
    for (T, side, k, r) in ((Float64, 'L', 384, 32), (Float32, 'R', 511, 255))
        @test IB.trsm_blocks(T, side == 'L', k, r)
        @test !IB.trsm_blocks(T, side == 'L', k, r - 1)
        A = Matrix{T}(I, k, k)
        # A single off-diagonal couples unknowns in different 64-row blocks.
        A[1, k] = 0.5
        B = ones(T, side == 'L' ? (k, r) : (r, k))
        expected = copy(B)
        if side == 'L'
            expected[end, :] .= 0.5
        else
            expected[:, 1] .= 0.5
        end
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B)..., IB.Fast()))
        @test IB.trsm!(side, 'U', 'T', 'N', 1, A, B, ws, IB.Fast()) == expected
    end
end

@testitem "Fast TRSM: selection of the diagonal blocks on x86-64" tags = [:other] begin
    include("support/check_fast_trsm_diagonal.jl")
    D = IB.TRSM_FAST_DIAGONAL
    orders = (256, 257, 447, 448, 449, 511, 512, 640, 641, 896, 897, 1024, 1536, 1537)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        profile = IB.gemm_profile(T, :avx512).trsm
        for left in (true, false)
            s = IB.trsm_side_algorithm(profile, Val(left))
            d = IB.trsm_side_algorithm(IB.default_trsm(T), Val(left))
            kc = s.packed.kc
            @test kc == IB.PROFILE_KC
            for trans in ('N', 'T', 'C'), k in orders,
                r in (1, 31, 32, D.rows - 1, D.rows, k, k + 1, 2 * k)

                m, n = left ? (k, r) : (r, k)
                fa = IB.op_flag(trans, T)
                expected = documented_kc(T, left, trans, m, n, kc)
                @test IB.trsm_fast_kc(:x86_64, s.packed, T, left, fa, m, n) == expected
                # Another architecture and another tile keep the blocks of the algorithm.
                @test IB.trsm_fast_kc(:aarch64, s.packed, T, left, fa, m, n) == kc
                @test IB.trsm_fast_kc(:x86_64, d.packed, T, left, fa, m, n) == d.packed.kc
                a = IB.fast_diagonal(s, T, left, fa, m, n, :x86_64)
                @test typeof(a) === typeof(s)
                @test a.packed.kc == expected
                @test (a === s) == (expected == kc)
                @test IB.with_drivers(a, s.unpacked, s.packed) === s
                @test IB.fast_diagonal(s, T, left, fa, m, n, :aarch64) === s
                # A smaller block packs for the same shapes and needs no more workspace.
                side = left ? 'L' : 'R'
                @test IB.trsm_packs_some(a, T, left, m, n) == IB.trsm_packs_some(s, T, left, m, n)
                @test IB.trsm_workspace_size(T, side, m, n, a) <=
                      IB.trsm_workspace_size(T, side, m, n, s)
            end
        end
        @test IB.fast_diagonal(IB.Reference(), T, false, IB.op_flag('T', T), 512, 512, :x86_64) ===
              IB.Reference()
        # The entry calls the out-of-line solve where a rule can apply: on
        # x86-64, for the first `:avx512` tile, and for `Tuned`, whose
        # algorithm has no static type.
        p, q, d = IB.gemm_profile(T, :avx512), IB.gemm_profile(T, :avx2), IB.default_trsm(T)
        @test IB.fast_side_call(IB.Fast(p), p.trsm, T, Val(:x86_64))
        @test !IB.fast_side_call(IB.Fast(p), p.trsm, T, Val(:aarch64))
        @test !IB.fast_side_call(IB.Fast(q), q.trsm, T, Val(:x86_64))
        @test !IB.fast_side_call(IB.Fast(), d, T, Val(:x86_64))
        @test !IB.fast_side_call(IB.Fast(p), IB.Reference(), T, Val(:x86_64))
        @test IB.fast_side_call(IB.Fast(IB.Tuned()), d, T, Val(:x86_64))
        @test !IB.fast_side_call(IB.Fast(IB.Tuned()), p.trsm, T, Val(:aarch64))
    end
end

@testitem "Fast TRSM: diagonal blocks of the packed solves on x86-64, ComplexF64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_diagonal.jl")
    @test check_fast_trsm_diagonal(ComplexF64, ('R',)) > 0
    @test check_fast_trsm_diagonal(ComplexF64, ('L',)) > 0
end

@testitem "Fast TRSM: diagonal blocks of the packed solves on x86-64, ComplexF32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_diagonal.jl")
    @test check_fast_trsm_diagonal(ComplexF32, ('R',)) > 0
    @test check_fast_trsm_diagonal(ComplexF32, ('L',)) > 0
end

@testitem "Fast TRSM: diagonal blocks of the packed solves on x86-64, Float64" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_diagonal.jl")
    @test check_fast_trsm_diagonal(Float64, ('R',)) > 0
end

@testitem "Fast TRSM: diagonal blocks of the packed solves on x86-64, Float32" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_fast_trsm_diagonal.jl")
    @test check_fast_trsm_diagonal(Float32, ('R',)) > 0
end

@testitem "Fast TRSM: optional packing of thin left ComplexF64 solves, N" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_thin_solve.jl")
    fa = IB.op_flag('N', ComplexF64)
    check_thin_solve(ComplexF64, 'L', 'N', 448, 8, fa)
    check_thin_solve(ComplexF64, 'U', 'N', 512, 8, fa)
end

@testitem "Fast TRSM: optional packing of thin left ComplexF32 solves, N" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_thin_solve.jl")
    fa = IB.op_flag('N', ComplexF32)
    check_thin_solve(ComplexF32, 'L', 'N', 448, 24, fa)
    check_thin_solve(ComplexF32, 'U', 'N', 500, 31, fa)
end

@testitem "Fast TRSM: optional packing of thin left ComplexF64 solves, C" tags = [:other, :allocation] setup = [TestUtils, TriangularCases] begin
    include("support/check_thin_solve.jl")
    fa = IB.op_flag('C', ComplexF64)
    check_thin_solve(ComplexF64, 'L', 'C', 480, 31, fa)
    check_thin_solve(ComplexF64, 'L', 'C', 512, 31, fa)
end

@testitem "Fast TRSM: optional packing of thin left solves by flag" tags = [:other] begin
    const IB = InnerBLAS
    for (T, lo, hi, least, most, trans) in ((ComplexF64, 448, 512, 8, 8, 'N'),
                                            (ComplexF32, 448, 500, 24, 31, 'N'),
                                            (ComplexF64, 480, 512, 31, 31, 'C'))
        for m in (lo - 1, lo, hi, hi + 1), n in (least - 1, least, most, most + 1)
            @test IB.trsm_thin_pack(T, m, n, IB.op_flag(trans, T)) ==
                  (lo <= m <= hi && least <= n <= most)
        end
        @test !IB.trsm_thin_pack(T, lo, least, IB.Trans())
        @test !IB.trsm_thin_pack(T, lo, least, IB.op_flag(trans, T), false, true)
        q = IB.gemm_profile(T, :avx2)
        @test IB.trsm_fast_workspace(T, 'L', lo, least, IB.Fast(q), :x86_64) ==
              IB.trsm_workspace_size(T, 'L', lo, least, q.trsm)
    end
    @test !IB.trsm_thin_pack(ComplexF64, 480, 16, IB.ConjTrans())
    @test !IB.trsm_thin_pack(ComplexF64, 480, 31, IB.ConjTrans(), true)
end

@testitem "Fast TRSM: selection of the row form of complex left solves on x86-64" tags = [:other] begin
    const IB = InnerBLAS
    R = IB.TRSM_FAST_ROWS
    @test R.columns == 32
    ranges = [getfield(getfield(getfield(R, table), type), flag)
              for table in (:profile, :default), type in (:ComplexF32, :ComplexF64),
                  flag in (:plain, :transposed)]
    edges = sort(unique(vcat(1, 512, [[first(r) - 1, first(r), last(r), last(r) + 1]
                                      for r in ranges if !isempty(r)]...)))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        p = IB.gemm_profile(T, :avx512)
        s = IB.trsm_side_algorithm(p.trsm, Val(true))
        d = IB.trsm_side_algorithm(IB.default_trsm(T), Val(true))
        tiles = T <: Complex ? IB.GEMM_TILES.avx512.complex : IB.GEMM_TILES.avx512.real
        (bytes, r, nr, ku) = tiles[2]
        w = bytes ÷ sizeof(real(T))
        other = IB.with_fields(s; packed=IB.Packed{w,r,nr,ku}(2 * w * r, 256, 2 * nr))
        @test IB.fast_row_tile(s, T) === IB.register_tile(s.packed)
        @test IB.fast_row_tile(d, T) === IB.default_row_tile(T)
        @test IB.fast_row_tile(other, T) === IB.default_row_tile(T)
        for (alg, table) in ((s, :profile), (d, :default)), trans in ('N', 'T', 'C')
            fa = IB.op_flag(trans, T)
            flag = fa isa IB.NoTrans ? :plain : :transposed
            orders = T <: Complex ? getfield(getfield(getfield(R, table), Symbol(T)), flag) :
                     (1:0)
            for m in edges, n in (R.columns - 1, R.columns, R.columns + 1, 4096)
                want = n >= R.columns && m in orders
                @test IB.fast_left_rows(alg, T, fa, m, n, :x86_64) == want
                @test !IB.fast_left_rows(alg, T, fa, m, n, :aarch64)
                @test !IB.fast_left_rows(other, T, fa, m, n, :x86_64)
                @test !IB.fast_left_rows(IB.Reference(), T, fa, m, n, :x86_64)
                # The entry of `Fast()` runs the row form itself for the
                # shapes of the default orders; a profile and `Tuned` reach
                # it in the out-of-line solve by `fast_side_call`.
                if table === :default
                    full = IB.default_trsm(T)
                    @test IB.fast_rows_call(IB.Fast(), full, T, fa, m, n, Val(:x86_64)) == want
                    @test !IB.fast_rows_call(IB.Fast(), full, T, fa, m, n, Val(:aarch64))
                    @test !IB.fast_rows_call(IB.Fast(IB.Tuned()), full, T, fa, m, n,
                                             Val(:x86_64))
                    @test !IB.fast_rows_call(IB.Fast(), IB.Reference(), T, fa, m, n,
                                             Val(:x86_64))
                end
            end
        end
    end
end

# The orders cover the remainders of the six columns of the tile of the
# profile, the ends of the orders of each flag and both buffers above the
# small one. The items outside the sweeps run `Fast()`, whose right tile is
# the default one, through the public entry and through the entry with each
# architecture; the grids add the kernel entry with both tiles and the
# algorithms of the profile, which the package image does not hold.
@testitem "Fast TRSM: complex left solves on the rows of B give the reference bits, ComplexF32" tags = [:other, :allocation] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    started = time()
    check_trsm_row_tile(ComplexF32, (8, 9, 10, 11, 12, 13, 64, 129, 320, 448); kernel=())
    @info "complex row form, ComplexF32: seconds" seconds = round(time() - started; digits=1)
end

@testitem "Fast TRSM: complex left solves on the rows of B give the reference bits, ComplexF64" tags = [:other, :allocation] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    started = time()
    check_trsm_row_tile(ComplexF64, (48, 49, 50, 51, 52, 53, 96, 129, 192, 448); kernel=())
    @info "complex row form, ComplexF64: seconds" seconds = round(time() - started; digits=1)
end

@testitem "Fast TRSM: complex left solve grid on the rows of B, ComplexF32" tags = [:other, :sweep] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    check_trsm_row_tile(ComplexF32, vcat(7:80, 81:7:449, 129, 320, 447:449); entries=true,
                        edges=true)
end

@testitem "Fast TRSM: complex left solve grid on the rows of B, ComplexF64" tags = [:other, :sweep] setup = [TestUtils] begin
    include("support/check_trsm_row_tile.jl")
    check_trsm_row_tile(ComplexF64, vcat(23:80, 81:7:449, 96, 129, 192, 447:449); entries=true,
                        edges=true)
end

@testitem "Fast TRSM: optional thin workspace sweep" tags = [:other, :sweep] begin
    const IB = InnerBLAS
    for T in (ComplexF64, ComplexF32), profile in (:avx2, :avx512)
        p = IB.gemm_profile(T, profile)
        a = IB.Fast(p)
        for m in (447, 448, 479, 480, 500, 501, 512, 513), n in 7:31
            original = IB.trsm_workspace_size(T, 'L', m, n, p.trsm)
            selected = T === ComplexF32 ? 448 <= m <= 500 && 24 <= n <= 31 :
                       (448 <= m <= 512 && n == 8) || (480 <= m <= 512 && n == 31)
            opt = IB.trsm_fast_workspace(T, 'L', m, n, a, :x86_64)
            @test IB.trsm_fast_workspace(T, 'L', m, n, a, :x86_64; optional=false) == original
            if selected && profile === :avx512
                s = IB.trsm_side_algorithm(p.trsm, Val(true))
                d = IB.fast_diagonal(s, T, true, IB.NoTrans(), m, n, :x86_64)
                @test opt == max(original, IB.trsm_workspace_size(T, 'L', m, n, d.packed))
            else
                @test opt == original
            end
        end
    end
end
