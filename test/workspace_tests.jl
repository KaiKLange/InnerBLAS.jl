@testitem "workspace: axes, alignment, exact size and guards" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(903)
    # A workspace of exactly `bytes` bytes at every offset 0:63 gives the bits
    # of a zero-filled one and leaves the guard bytes around it unchanged. A
    # view with offset axes, a strided view and a buffer one byte short raise
    # an ArgumentError before the output or the storage is written. The
    # zero-filled workspace holds data after the call, which shows that the
    # call took the path that needs it.
    function check_workspace_call(call, initial, bytes)
        zero_ws = zeros(UInt8, bytes)
        expected = call(copy(initial), zero_ws)
        @test any(!iszero, zero_ws)
        for offset in 0:63
            guard = GuardedBuffer(bytes; offset)
            result = call(copy(initial), workspace_view(guard))
            @test bits_equal(result, expected)
            @test guards_intact(guard)
        end
        storage = fill(0xa5, 2bytes + 256)
        bad_views = (view(storage, Base.IdentityUnitRange(129:(128 + bytes))),
                     view(storage, 1:2:(2bytes)), view(storage, 1:(bytes - 1)))
        for ws in bad_views
            output = copy(initial)
            @test_throws ArgumentError call(output, ws)
            @test bits_equal(output, initial)
            @test all(==(0xa5), storage)
        end
        return expected
    end
    flag(t) = t == 'N' ? IB.NoTrans() : t == 'T' ? IB.Trans() : IB.ConjTrans()
    # The default algorithm of a kernel with every threshold zero, so that a
    # call with a workspace packs, and blocks smaller than the sizes below, so
    # that the products and solves take several blocks with partial
    # micro-panels. The tiles stay those of the default.
    zero_threshold = IB.PackThreshold(0, 0, 0, 0)
    function forced(alg::IB.BySize)
        W, R, NR = typeof(alg.packed).parameters[1:3]
        packed = typeof(alg.packed)(W * R + 2, 5, NR + 1)
        t, s = zero_threshold, IB.TrsmThreshold(zero_threshold)
        return IB.with_fields(alg; packed, a_columns=t, a_rows=t, both=t, trsm=s,
                              trsm_transposed=s, rank_k=t, rank_k_transposed=t,
                              rank_k_small=t, strides=IB.GEMM_NO_STRIDES)
    end
    forced(alg::IB.Sided) = IB.Sided(forced(alg.left), forced(alg.right))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n, k = 7, 5, 9
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B, C = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
        check_workspace_call((out, ws) -> IB.gemm!('N', 'N', 0.5, A, B, -0.25,
                                                  out, ws, packed),
                             C, IB.gemm_workspace_size(T, m, n, k, packed))
        # Force BySize through packing without requiring large matrices.
        # Its workspace query and flag-dependent dispatch are public paths
        # separate from calling Packed directly.
        bysize = IB.BySize(IB.Unpacked{4,1,3,1}(), packed,
                           zero_threshold, zero_threshold, zero_threshold)
        bytes = IB.gemm_workspace_size(T, m, n, k, bysize)
        @test bytes == IB.gemm_workspace_size(T, m, n, k, packed) > 0
        for ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            a = ta == 'N' ? A : copy(transpose(A))
            b = tb == 'N' ? B : copy(transpose(B))
            @test IB.packs(bysize, flag(ta), flag(tb), m, n, k)
            for beta in (0.0, -0.25)
                initial = iszero(beta) ? nan_filled(T, m, n) : C
                check_workspace_call((out, ws) -> IB.gemm!(ta, tb, 0.5, a, b, beta,
                                                           out, ws, bysize), initial, bytes)
            end
        end
        # syrk! and herk! with Packed and with their default BySize forced to
        # pack, for every triangle and flag; the rows of the default tile
        # leave partial row ranges in both blocks of rows.
        rank_k_default = forced(IB.default_algorithm(IB.syrk!, A, C))
        W, R = typeof(rank_k_default.packed).parameters[1:2]
        nr, kr = 2W * R + 3, 11
        for f in (IB.syrk!, IB.herk!), alg in (packed, rank_k_default), uplo in ('L', 'U'),
            trans in ('N', T <: Complex && f === IB.herk! ? 'C' : 'T'),
            beta in (0.0, -0.25)
            a = trans == 'N' ? test_randn(rng, T, nr, kr) : test_randn(rng, T, kr, nr)
            initial = iszero(beta) ? nan_filled(T, nr, nr) : test_randn(rng, T, nr, nr)
            bytes = IB.syrk_workspace_size(T, nr, kr, alg)
            @test bytes > 0
            check_workspace_call((out, ws) -> f(uplo, trans, 0.5, a, beta, out, ws, alg),
                                 initial, bytes)
        end
        # trsm! with Packed and with its default Sided forced to pack, on both
        # sides for every flag.
        sided = forced(IB.default_algorithm(IB.trsm!, A, C))
        mt, nt = 2W * R + 3, 7
        for side in ('L', 'R'), alg in (packed, sided), uplo in ('L', 'U'),
            trans in ('N', 'T', 'C'), diag in ('N', 'U')
            order = side == 'L' ? mt : nt
            triangle = test_randn(rng, T, order, order) ./ order
            for i in 1:order
                triangle[i, i] = T(2)
            end
            initial = test_randn(rng, T, mt, nt)
            bytes = IB.trsm_workspace_size(T, side, mt, nt, alg)
            @test bytes > 0
            check_workspace_call((out, ws) -> IB.trsm!(side, uplo, trans, diag, 0.5,
                                                       triangle, out, ws, alg),
                                 initial, bytes)
        end
        stream = IB.Streaming{4,2}(0)
        x, y = test_randn(rng, T, k), test_randn(rng, T, m)
        check_workspace_call((out, ws) -> IB.gemv!('N', 0.5, A, x, -0.25, out, ws, stream),
                             y, IB.gemv_workspace_size(T, m, k, stream))
        # The default gemv! takes its column form, whose accumulators are the
        # workspace, for 'N', β != 0 and a matrix of at least
        # GEMV_COLUMNS_BYTES with at least GEMV_COLUMNS_MIN columns.
        ng = IB.GEMV_COLUMNS_MIN
        mg = cld(IB.GEMV_COLUMNS_BYTES, ng * sizeof(T)) + 3
        Ag, xg = test_randn(rng, T, mg, ng), test_randn(rng, T, ng)
        yg = test_randn(rng, T, mg)
        check_workspace_call((out, ws) -> IB.gemv!('N', 0.5, Ag, xg, -0.25, out, ws),
                             yg, IB.gemv_workspace_size(T, mg, ng))
    end
    # The products of the byte counts agree with the checked multiplication of
    # Base on both sides of the bound 2^63 of their plain multiplication.
    c = Int128(1) << 63
    edges = Int128[0, 1, 7, 2^31, typemax(Int), c, c + 1, c << 1, typemax(Int128), -1,
                   typemin(Int), -c - 1, typemin(Int128)]
    for x in edges, y in edges
        @test IB.mul_with_overflow_128(x, y) === Base.Checked.mul_with_overflow(x, y)
    end
    @test IB.bytes_product(typemax(Int), 2, 0) == c
    @test IB.bytes_product(c, 0) == 0
    @test IB.bytes_product(2^40, 2^20, 8) == Int128(2)^63
    @test IB.bytes_product(2^40, 2^20, 9) == c
end

@testitem "workspace: alpha == 0 reads neither operand" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    # With α == 0, gemm! stores β*C and syrk! and herk! store β*C on the
    # triangle, with a real diagonal for herk!, without reading A or B;
    # trsm! sets B to zero without reading A or B. NaN and Inf in the
    # operands that are not read do not reach the output. The workspace is
    # still checked. β = -0.5 scales exactly.
    zero_threshold = IB.PackThreshold(0, 0, 0, 0)
    function forced(alg::IB.BySize)
        t, s = zero_threshold, IB.TrsmThreshold(zero_threshold)
        return IB.with_fields(alg; a_columns=t, a_rows=t, both=t, trsm=s, trsm_transposed=s,
                              rank_k=t, rank_k_transposed=t, rank_k_small=t,
                              strides=IB.GEMM_NO_STRIDES)
    end
    forced(alg::IB.Sided) = IB.Sided(forced(alg.left), forced(alg.right))
    function check_quick(call, initial, expected, bytes)
        for offset in (0, 1, 63)
            guard = GuardedBuffer(bytes; offset)
            @test bits_equal(call(copy(initial), workspace_view(guard)), expected)
            @test guards_intact(guard)
        end
        output = copy(initial)
        @test_throws ArgumentError call(output, zeros(UInt8, bytes - 1))
        @test bits_equal(output, initial)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n, k = 7, 5, 9
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B = nan_filled(T, m, k), fill(T(Inf), k, n)
        A[2:2:end] .= T(-Inf)
        C0 = T[(i - 2j) / 4 + (T <: Complex ? im * i / 8 : 0) for i in 1:m, j in 1:n]
        bysize = IB.BySize(IB.Unpacked{4,1,3,1}(), packed,
                           zero_threshold, zero_threshold, zero_threshold)
        for alg in (packed, bysize, forced(IB.default_algorithm(IB.gemm!, A, B, C0))),
            beta in (0.0, 1.0, -0.5)
            initial = iszero(beta) ? nan_filled(T, m, n) : C0
            expected = iszero(beta) ? zeros(T, m, n) : real(T)(beta) .* C0
            check_quick((out, ws) -> IB.gemm!('N', 'N', 0.0, A, B, beta, out, ws, alg),
                        initial, expected, IB.gemm_workspace_size(T, m, n, k, alg))
        end
        Cs = T[(i - 2j) / 4 + (T <: Complex ? im * j / 8 : 0) for i in 1:m, j in 1:m]
        for f in (IB.syrk!, IB.herk!), uplo in ('L', 'U'),
            alg in (packed, forced(IB.default_algorithm(IB.syrk!, A, Cs))),
            beta in (0.0, 1.0, -0.5)
            initial = iszero(beta) ? nan_filled(T, m, m) : Cs
            expected = copy(initial)
            for j in 1:m, i in 1:m
                (uplo == 'L') == (i >= j) || i == j || continue
                expected[i, j] = iszero(beta) ? zero(T) : real(T)(beta) * Cs[i, j]
                f === IB.herk! && i == j && (expected[i, i] = real(expected[i, i]))
            end
            check_quick((out, ws) -> f(uplo, 'N', 0.0, A, beta, out, ws, alg), initial,
                        expected, IB.syrk_workspace_size(T, m, k, alg))
        end
        for side in ('L', 'R'),
            alg in (packed, forced(IB.default_algorithm(IB.trsm!, A, C0)))
            triangle = nan_filled(T, side == 'L' ? m : n, side == 'L' ? m : n)
            check_quick((out, ws) -> IB.trsm!(side, 'L', 'N', 'N', 0.0, triangle, out, ws,
                                              alg),
                        nan_filled(T, m, n), zeros(T, m, n),
                        IB.trsm_workspace_size(T, side, m, n, alg))
        end
    end
end

@testitem "workspace: the queries check the algorithm as the kernel does, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    pin_tuned_profiles!()
    const IB = InnerBLAS
    ref = IB.Reference()
    V = IB.Vectorized{4,2}()
    P = IB.Packed{8,1,6,1}(16, 16, 16)
    W = IB.Widened{Float32}(ref)
    # An algorithm that the kernel rejects for arrays of element type T raises
    # the kernel's ArgumentError, also from a query that needs no workspace.
    err(kernel, alg) = ArgumentError("$kernel does not support the algorithm " *
                                     string(nameof(typeof(alg))))
    S = IB.Streaming{4,2}(0)
    @test_throws err(:gemm!, S) IB.gemm_workspace_size(Float64, 4, 4, 4, S)
    @test IB.gemm_workspace_size(Float64, 4, 4, 4, V) == 0
    @test_throws err(:gemm!, IB.Widened{Float32}(V)) IB.gemm_workspace_size(Float16, 4, 4, 4,
                                                                            IB.Widened{Float32}(V))
    # gemm! widens the packed algorithm; its query counts the compute type.
    @test IB.gemm_workspace_size(Float16, 4, 4, 4, IB.Widened{Float32}(P)) ==
          IB.gemm_workspace_size(Float32, 4, 4, 4, P)
    @test_throws err(:gemv!, P) IB.gemv_workspace_size(Float64, 4, 4, P)
    @test_throws err(:symv!, IB.Widened{Float32}(V)) IB.symv_workspace_size(Float16, 4,
                                                                             IB.Widened{Float32}(V))
    @test_throws err(:symm!, V) IB.symm_workspace_size(Float64, 'L', 4, 4, V)
    @test_throws err(:syrk!, V) IB.syrk_workspace_size(Float64, 4, 4, V)
    @test_throws err(:gemmt!, V) IB.gemmt_workspace_size(Float64, 4, 4, V)
    @test_throws err(:trsm!, V) IB.trsm_workspace_size(Float64, 'L', 4, 4, V)
    @test_throws err(:trsm!, V) IB.potrs_workspace_size(Float64, 4, 4, V)
    @test_throws err(:trsm!, V) IB.getrs_workspace_size(Float64, 4, 4, V)
    @test_throws err(:potrf!, V) IB.potrf_workspace_size(Float64, 4, V)
    @test_throws err(:getrf!, V) IB.getrf_workspace_size(Float64, 4, 4, V)
    @test_throws err(:geqrf!, V) IB.geqrf_workspace_size(Float64, 4, 4, V)
    @test_throws err(:trtri!, P) IB.trtri_workspace_size(Float64, 4, P)
    @test_throws err(:potri!, V) IB.potri_workspace_size(Float64, 4, V)
    # The element type decides as in the kernel: a packed algorithm needs a
    # BLAS type, a factorization rejects a widening inner algorithm.
    for query in (() -> IB.gemm_workspace_size(BigFloat, 4, 4, 4, P),
                  () -> IB.trsm_workspace_size(BigFloat, 'R', 4, 4, P),
                  () -> IB.gemv_workspace_size(Int, 4, 4, V),
                  () -> IB.potrs_workspace_size(Float64, 4, 4, W),
                  () -> IB.potrf_workspace_size(Float64, 4, IB.Blocked(8, ref, W)))
        @test_throws ArgumentError query()
    end
    # Checked and Saturating take machine integers, and no solve takes them:
    # the queries raise as the kernels do, and Sided rejects them.
    for alg in (IB.Checked(), IB.Saturating())
        for query in (() -> IB.gemm_workspace_size(Float64, 4, 4, 4, alg),
                      () -> IB.symm_workspace_size(Float64, 'L', 4, 4, alg),
                      () -> IB.syrk_workspace_size(Float64, 4, 4, alg),
                      () -> IB.gemmt_workspace_size(Float64, 4, 4, alg),
                      () -> IB.trmm_workspace_size(Float64, 'L', 4, 4, alg),
                      () -> IB.gemv_workspace_size(Float64, 4, 4, alg),
                      () -> IB.symv_workspace_size(Float64, 4, alg),
                      () -> IB.trsv_workspace_size(Float64, 4, alg),
                      () -> IB.gemm3_workspace_size(Float64, 'L', 4, 4, 4, 4, alg),
                      () -> IB.gemm_pullback_workspace_size(Float64, 4, 4, 4, alg),
                      () -> IB.trsm_workspace_size(Float64, 'L', 4, 4, alg),
                      () -> IB.trsm_workspace_size(Int32, 'L', 4, 4, alg),
                      () -> IB.potrs_workspace_size(Float64, 4, 4, alg),
                      () -> IB.Sided(alg, ref), () -> IB.Sided(ref, alg))
            @test_throws ArgumentError query()
        end
        @test_throws err(:trsm!, alg) IB.trsm!('L', 'U', 'N', 'N', 1, Int32[1 0; 0 1],
                                               Int32[1 2; 3 4], alg)
        @test IB.gemm_workspace_size(Int32, 4, 4, 4, alg) == 0
        @test IB.gemv_workspace_size(Int8, 4, 4, alg) == 0
        @test IB.trsv_workspace_size(Int64, 4, alg) == 0
    end
    # Accepted algorithms keep their sizes.
    @test IB.gemm_workspace_size(Float16, 4, 4, 4, W) == 0
    @test IB.gemv_workspace_size(Float16, 4, 4, IB.Widened{Float32}(V)) ==
          IB.gemv_workspace_size(Float32, 4, 4, V)
    @test IB.trtri_workspace_size(Float64, 4, V) == 0
    @test IB.trsm_workspace_size(Float64, 'L', 4, 4, IB.Sided(P, ref)) ==
          IB.trsm_workspace_size(Float64, 'L', 4, 4, P)
    @test IB.gemm_workspace_size(Float64, 40, 40, 40, IB.Tuned()) >= 0
    @test isempty(allocations(IB.gemm_workspace_size, Type{Float64}, Int, Int, Int, typeof(P)))
    @test isempty(allocations(IB.potrf_workspace_size, Type{Float64}, Int))
end

@testitem "workspace: Memory{UInt8} and its views, and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(905)
    # A Memory{UInt8} workspace, or a range view of one at any offset, gives
    # the bits of a Vector{UInt8}; a short one raises the error of the size.
    function check_memory(call, initial, bytes)
        expected = call(copy(initial), zeros(UInt8, bytes))
        @test bits_equal(call(copy(initial), Memory{UInt8}(undef, bytes)), expected)
        for offset in (1, 17, 63)
            m = Memory{UInt8}(undef, bytes + offset + 5)
            @test bits_equal(call(copy(initial), view(m, (offset + 1):(offset + bytes))),
                             expected)
        end
        if bytes > 0
            out = copy(initial)
            @test_throws ArgumentError call(out, Memory{UInt8}(undef, bytes - 1))
            @test bits_equal(out, initial)
        end
    end
    for T in (Float64, ComplexF32)
        m, n, k = 9, 7, 11
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        A, B, C = test_randn(rng, T, m, k), test_randn(rng, T, k, n), test_randn(rng, T, m, n)
        check_memory((out, ws) -> IB.gemm!('N', 'T', 0.5, A, copy(transpose(B)), -0.25, out,
                                           ws, packed),
                     C, IB.gemm_workspace_size(T, m, n, k, packed))
        S = test_randn(rng, T, m, k)
        check_memory((out, ws) -> IB.syrk!('L', 'N', 0.5, S, -0.25, out, ws, packed),
                     test_randn(rng, T, m, m), IB.syrk_workspace_size(T, m, k, packed))
        U = Matrix(UpperTriangular(test_randn(rng, T, m, m) ./ m)) + 2I
        check_memory((out, ws) -> IB.trsm!('L', 'U', 'C', 'N', 0.5, U, out, ws, packed),
                     test_randn(rng, T, m, n), IB.trsm_workspace_size(T, 'L', m, n, packed))
        stream = IB.Streaming{4,2}(0)
        x, y = test_randn(rng, T, k), test_randn(rng, T, m)
        check_memory((out, ws) -> IB.gemv!('N', 0.5, A, x, -0.25, out, ws, stream),
                     y, IB.gemv_workspace_size(T, m, k, stream))
        H = test_randn(rng, T, m, m)
        check_memory((out, ws) -> IB.symv!('U', 0.5, H, view(x, 1:m), -0.25, out, ws,
                                           IB.Vectorized{4,2}()),
                     y, IB.symv_workspace_size(T, m, IB.Vectorized{4,2}()))
        # The factorizations pass views of the workspace to their inner
        # kernels.
        Q = test_randn(rng, T, 40, 23)
        for alg in (IB.vectorized_geqrf(T), IB.Blocked(8, IB.blocked_geqrf(T).update,
                                                       IB.blocked_geqrf(T).solve,
                                                       IB.vectorized_geqrf(T)))
            check_memory((out, ws) -> first(IB.geqrf!(out, zeros(T, 23), ws, alg)), Q,
                         IB.geqrf_workspace_size(T, 40, 23, alg))
        end
        P = test_randn(rng, T, 70, 70)
        P = P * P' + 70I
        d = IB.default_algorithm(IB.potrf!, P)
        pk = IB.Blocked(16, d.update.packed, IB.Sided(d.solve.left.packed, d.solve.right.packed))
        check_memory((out, ws) -> first(IB.potrf!('L', out, ws, pk)), P,
                     IB.potrf_workspace_size(T, 70, pk))
        M = Matrix{T}
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), M, M, real(T), M,
                                  Memory{UInt8}, typeof(packed)))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, real(T), M, M,
                                  typeof(view(Memory{UInt8}(undef, 8), 1:4)), typeof(packed)))
    end
end

@testitem "workspace: the queries without dimensions bound every call" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(907)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        packed = IB.Packed{4,1,3,1}(8, 4, 6)
        d = IB.default_algorithm(IB.gemm!, T)
        t = IB.PackThreshold(0, 0, 0, 0)
        forced = IB.BySize(d.unpacked, packed; a_columns=t, a_rows=t, both=t)
        dims = [0:20; 40; 300; random_sizes(rng, 3, 1, 600)]
        for alg in (IB.Reference(), d.unpacked, packed, forced, d)
            bound = IB.gemm_workspace_size(T, alg)
            sizes = [IB.gemm_workspace_size(T, m, n, k, alg) for m in dims, n in (1, 7, 300),
                     k in (1, 5, 300)]
            @test maximum(sizes) <= bound
            # The bound is the query at dimensions beyond every block, or for
            # a BySize the largest copy of op(A), if larger.
            big = alg isa IB.Algorithm && IB.bounding_packed(alg) !== nothing ?
                  IB.block_bound(IB.bounding_packed(alg)) : 1
            @test bound == (alg isa IB.BySize ?
                            max(IB.gemm_workspace_size(T, big, big, big, alg),
                                IB.GEMM_COPY_A_BYTES + 63) :
                            IB.gemm_workspace_size(T, big, big, big, alg))
            @test IB.syrk_workspace_size(T, alg) == IB.gemmt_workspace_size(T, alg) == bound
            @test maximum(IB.syrk_workspace_size(T, n, k, alg) for n in dims, k in dims) <= bound
            # A BySize product of symm! of a small order also holds the dense
            # matrix of the largest such order.
            sbound = alg isa IB.BySize ?
                     bound + IB.symm_dense_bytes(T, IB.symm_dense_max_order(T, alg)) : bound
            @test IB.symm_workspace_size(T, alg) == sbound
            @test maximum(IB.symm_workspace_size(T, s, m, n, alg) for s in ('L', 'R'),
                          m in dims, n in (1, 9, 300)) <= sbound
        end
        @test IB.gemm_workspace_size(T) == IB.gemm_workspace_size(T, d)
        @test IB.gemm_workspace_size(T, IB.Reference()) == 0
        sided = IB.default_algorithm(IB.trsm!, T)
        for alg in (IB.Reference(), packed, sided, IB.Sided(packed, IB.Reference()))
            bound = IB.trsm_workspace_size(T, alg)
            @test maximum(IB.trsm_workspace_size(T, s, m, n, alg) for s in ('L', 'R'),
                          m in dims, n in dims) <= bound
            @test IB.potrs_workspace_size(T, alg) == IB.getrs_workspace_size(T, alg) <= bound
            @test maximum(IB.potrs_workspace_size(T, n, m, alg) for n in dims, m in dims) <=
                  IB.potrs_workspace_size(T, alg)
        end
        @test IB.trsm_workspace_size(T, IB.Sided(packed, IB.Reference())) ==
              IB.trsm_workspace_size(T, 'L', 64, 64, packed)
        # The factorizations: the bound of the default and of an algorithm
        # with packed inner kernels, and a call with a workspace of the bound.
        df = IB.default_algorithm(IB.potrf!, T)
        pk = IB.Blocked(16, df.update.packed, IB.Sided(df.solve.left.packed,
                                                       df.solve.right.packed))
        for alg in (df, pk)
            @test maximum(IB.potrf_workspace_size(T, n, alg) for n in dims) <=
                  IB.potrf_workspace_size(T, alg)
        end
        dg = IB.default_algorithm(IB.getrf!, T)
        @test maximum(IB.getrf_workspace_size(T, m, n, dg) for m in dims, n in dims) <=
              IB.getrf_workspace_size(T, dg)
        dt = IB.default_algorithm(IB.trtri!, T)
        @test maximum(IB.trtri_workspace_size(T, n, dt) for n in dims) <=
              IB.trtri_workspace_size(T, dt)
        @test maximum(IB.potri_workspace_size(T, n, dt) for n in dims) <=
              IB.potri_workspace_size(T, dt)
        # A Tuned() panel resolves as in the queries with dimensions.
        for inv in (IB.Blocked(4, IB.Reference(), IB.Reference(), IB.Tuned()),
                    IB.Blocked(16, IB.Tuned(), IB.Tuned(), IB.Tuned()))
            @test maximum(IB.trtri_workspace_size(T, n, inv) for n in dims) <=
                  IB.trtri_workspace_size(T, inv)
            @test maximum(IB.potri_workspace_size(T, n, inv) for n in dims) <=
                  IB.potri_workspace_size(T, inv)
        end
        @test IB.potrf_workspace_size(T, IB.Reference()) == IB.trtri_workspace_size(T, IB.Reference()) == 0
        ws = zeros(UInt8, IB.potrf_workspace_size(T, pk))
        for n in (3, 40, 130)
            P = test_randn(rng, T, n, n)
            P = P * P' + n * I
            @test bits_equal(first(IB.potrf!('U', copy(P), ws, pk)),
                             first(IB.potrf!('U', copy(P), zeros(UInt8, IB.potrf_workspace_size(T, n, pk)), pk)))
        end
        # An algorithm that the kernel rejects raises its error.
        @test_throws ArgumentError IB.gemm_workspace_size(T, IB.Streaming{4,2}(0))
        @test IB.gemm_workspace_size(T, IB.Vectorized{4,2}()) == 0
        @test_throws ArgumentError IB.trsm_workspace_size(T, IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.potrf_workspace_size(T, IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.potrs_workspace_size(T, IB.Widened{Float64}(IB.Reference()))
    end
    @test IB.gemm_workspace_size(Float16, IB.Widened{Float32}(IB.Reference())) == 0
    @test_throws ArgumentError IB.gemm_workspace_size(BigFloat, IB.Packed{4,1,3,1}(8, 4, 6))
    # A Tuned() inverse panel of a type without a profile measurement.
    tuned_panel = IB.Blocked(4, IB.Reference(), IB.Reference(), IB.Tuned())
    @test IB.trtri_workspace_size(Float16, tuned_panel) ==
          IB.trtri_workspace_size(Float16, 9, tuned_panel) == 0
    @test IB.potri_workspace_size(Float16, tuned_panel) ==
          IB.potri_workspace_size(Float16, 9, tuned_panel) == 0
end

@testitem "workspace: dimensions of every Integer type beyond Int" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    # A dimension beyond typemax(Int) of any Integer type, here a BigInt
    # beyond Int128, an Int128 and a UInt64, gives a size in bytes or the
    # ArgumentError of the query, never an InexactError of a conversion.
    c = Int128(1) << 63
    @test IB.bytes_product(big(2)^200, 0) == 0
    @test IB.bytes_product(big(2)^200, 1) == IB.bytes_product(3, typemax(UInt64)) == c
    @test_throws ArgumentError IB.trsv_workspace_size(Float16, big(2)^200,
                                                      IB.Widened{Float32}(IB.Vectorized{8,2}()))
    @test_throws ArgumentError IB.trsv_workspace_size(Float64, typemax(Int) ÷ 8,
                                                      IB.Widened{Float64}(IB.Vectorized{8,2}()))
    @test IB.trsv_workspace_size(Float64, (typemax(Int) - 63) ÷ 8,
                                 IB.Widened{Float64}(IB.Vectorized{8,2}())) ==
          (typemax(Int) - 63) ÷ 8 * 8 + 63
    queries = [(IB.gemv_workspace_size, (), 2), (IB.symv_workspace_size, (), 1),
               (IB.trsv_workspace_size, (), 1), (IB.syr_workspace_size, (), 1),
               (IB.gemm_workspace_size, (), 3),
               (IB.gemmt_workspace_size, (), 2), (IB.gemmw_workspace_size, (), 3),
               (IB.syrk_workspace_size, (), 2), (IB.syrkw_workspace_size, (), 2),
               (IB.symm_workspace_size, ('L',), 2), (IB.symm_workspace_size, ('R',), 2),
               (IB.trsm_workspace_size, ('L',), 2), (IB.trsm_workspace_size, ('R',), 2),
               (IB.trmm_workspace_size, ('L',), 2), (IB.trmm_workspace_size, ('R',), 2),
               (IB.gemm3_workspace_size, ('L',), 4), (IB.gemm3_workspace_size, ('R',), 4),
               (IB.potrf_workspace_size, (), 1), (IB.potri_workspace_size, (), 1),
               (IB.potrs_workspace_size, (), 2), (IB.getrf_workspace_size, (), 2),
               (IB.getrs_workspace_size, (), 2), (IB.geqrf_workspace_size, (), 2),
               (IB.trtri_workspace_size, (), 1), (IB.hegst_workspace_size, (1,), 1),
               (IB.sycong_workspace_size, ('N',), 2), (IB.sy2cong_workspace_size, ('N',), 2),
               (IB.pocong_workspace_size, (), 2), (IB.gemm_pullback_workspace_size, (), 3),
               (IB.syrk_pullback_workspace_size, (), 2),
               (IB.symm_pullback_workspace_size, ('L',), 2),
               (IB.trsm_pullback_workspace_size, ('L',), 2),
               (IB.trmm_pullback_workspace_size, ('L',), 2),
               (IB.potrf_pullback_workspace_size, (), 1),
               (IB.potri_pullback_workspace_size, (), 1),
               (IB.potrs_pullback_workspace_size, (), 2),
               (IB.getrf_pullback_workspace_size, (), 2),
               (IB.getrs_pullback_workspace_size, (), 2),
               (IB.geqrf_pullback_workspace_size, (), 2),
               (IB.trtri_pullback_workspace_size, (), 1)]
    algorithms = (nothing, IB.Reference(), IB.Fast(), IB.Widened{Float64}(IB.Reference()),
                  IB.Widened{Float64}(IB.Vectorized{8,2}()))
    for (f, lead, nd) in queries, T in (Float64, ComplexF32, Float16), alg in algorithms
        tail = alg === nothing ? () : (alg,)
        # Only the algorithms that the query accepts for small dimensions.
        accepted = try
            f(T, lead..., ntuple(_ -> 5, nd)..., tail...) isa Int
        catch e
            e isa Union{ArgumentError,MethodError} || rethrow()
            false
        end
        accepted || continue
        for pos in 1:nd, h in (big(2)^200, Int128(2)^100, typemax(UInt64))
            r = try
                f(T, lead..., ntuple(i -> i == pos ? h : 5, nd)..., tail...)
            catch e
                e
            end
            @test r isa Union{Int,ArgumentError}
        end
    end
end

@testitem "non-bits product intermediates use typed storage" tags = [:compositions] begin
    const IB = InnerBLAS
    T = BigFloat
    A = T[2 0; 0 2]
    d = T[1,1]
    R = IB.Reference()
    ws = UInt8[]
    for bytes in (IB.gemm3_workspace_size(T,'L',2,2,2,2,R),
                  IB.gemmw_workspace_size(T,2,2,2,R), IB.syrkw_workspace_size(T,2,2,R),
                  IB.sycong_workspace_size(T,'N',2,2,R), IB.sy2cong_workspace_size(T,'N',2,2,R),
                  IB.pocong_workspace_size(T,2,2,R), IB.hegst_workspace_size(T,1,2,R),
                  IB.gemm_pullback_workspace_size(Complex{T},2,2,2,R),
                  IB.symm_pullback_workspace_size(T,'L',2,2,R),
                  IB.syrk_pullback_workspace_size(T,2,2,R))
        @test bytes == 0
    end
    @test IB.gemm3!('L','N','N',1,A,A,A,0,zero(A),ws,R) == 4A
    @test IB.gemmw!('N','N',1,A,d,A,0,zero(A),ws,R) == 2A
    @test IB.sycong!('U','N','U',1,A,A,0,zero(A),ws,R) == 4A
end

@testitem "workspace: every kernel of a family has the family's query under its own name" tags = [:other] begin
    const IB = InnerBLAS
    names_by_query = (symv_workspace_size=(:hemv_workspace_size,),
                      trsv_workspace_size=(:trmv_workspace_size,),
                      syr_workspace_size=(:her_workspace_size, :syr2_workspace_size,
                                          :her2_workspace_size),
                      symm_workspace_size=(:hemm_workspace_size,),
                      syrk_workspace_size=(:herk_workspace_size,),
                      gemmt_workspace_size=(:syr2k_workspace_size, :her2k_workspace_size),
                      hegst_workspace_size=(:sygst_workspace_size,),
                      sycong_workspace_size=(:hecong_workspace_size,
                                             :congruence_workspace_size),
                      sy2cong_workspace_size=(:he2cong_workspace_size,),
                      syrkw_workspace_size=(:herkw_workspace_size,),
                      symm_pullback_workspace_size=(:hemm_pullback_workspace_size,),
                      syrk_pullback_workspace_size=(:herk_pullback_workspace_size,))
    listed = Symbol[]
    for (query, others) in pairs(names_by_query), name in others
        @test getfield(IB, name) === getfield(IB, query)
        @test Base.ispublic(IB, name)
        @test Base.Docs.hasdoc(IB, name)
        push!(listed, name)
    end
    # No other public name is a second binding of a function.
    second = filter(n -> getfield(IB, n) isa Function && nameof(getfield(IB, n)) !== n,
                    names(IB))
    @test Set(second) == Set(listed)
    # A public kernel that takes a workspace has a query under its own name,
    # or under the name without the operand suffix for the pullbacks of the
    # two operands.
    for name in names(IB)
        f = getfield(IB, name)
        f isa Function && endswith(string(name), "!") || continue
        any(m -> any(p -> p isa Type && Vector{UInt8} <: p && p <: AbstractVector{UInt8},
                     Base.unwrap_unionall(m.sig).parameters), methods(f)) || continue
        stem = replace(chop(string(name)), r"_pullback_[ab]$" => "_pullback")
        @test isdefined(IB, Symbol(stem, "_workspace_size"))
    end
    # A name gives the size of the family's query.
    @test IB.hemv_workspace_size(ComplexF64, 9, IB.Fast()) ==
          IB.symv_workspace_size(ComplexF64, 9, IB.Fast())
    @test IB.her2k_workspace_size(ComplexF32, 40, 7) ==
          IB.gemmt_workspace_size(ComplexF32, 40, 7)
    @test IB.herk_workspace_size(Float64) == IB.syrk_workspace_size(Float64)
    @test_throws ArgumentError IB.trmv_workspace_size(Float64, -1)
end
