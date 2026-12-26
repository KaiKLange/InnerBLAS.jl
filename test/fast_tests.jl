@testitem "Fast: QR residuals, crossover and layouts" tags = [:other] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    alg = IB.Fast(qr_crossover=7)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        shapes = [(n, n + 2) for n in 0:25]
        append!(shapes, [(35, 17), (17, 35), (65, 65)])
        for (m, n) in shapes
            A = test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.geqrf_workspace_size(T, m, n, alg))
            for supplied in (false, true)
                F, tau = copy(A), zeros(T, min(m, n))
                supplied ? IB.geqrf!(F, tau, ws, alg) : IB.geqrf!(F, tau, alg)
                R = T <: Complex ? ComplexF64 : Float64
                err, scale = qr_residuals(R, A, F, tau)
                @test all(err .<= 50max(m, n, 1) * eps(real(T)) .* max.(scale, 1))
                # A large call without a workspace takes the workspace of its task.
                blocked = supplied || IB.task_work(m, n, min(m, n))
                if !blocked || min(m, n) <= alg.qr_crossover
                    E, et = copy(A), similar(tau)
                    IB.geqrf!(E, et, IB.vectorized_geqrf(T))
                    # Wide matrices have a trailing update in a blocked call
                    # only when the crossover does not select the whole panel.
                    @test bits_equal(F, E)
                    @test bits_equal(tau, et)
                end
            end
        end
        A = test_randn(rng, T, 19, 11)
        for (_, F) in matrix_variants(A)
            tau = zeros(T, 11)
            ws = zeros(UInt8, IB.geqrf_workspace_size(T, 19, 11, alg))
            IB.geqrf!(F, tau, ws, alg)
            R = T <: Complex ? ComplexF64 : Float64
            err, scale = qr_residuals(R, A, F, tau)
            @test all(err .<= 1000eps(real(T)) .* max.(scale, 1))
        end
    end
end

@testitem "Fast: TRMM flags, thresholds and layouts" tags = [:other] setup = [TestUtils, TrmmCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261026)
    alg = IB.Fast(trmm_pack_order=4, trmm_pack_columns=4)
    for T in (Float32, Float64, ComplexF32, ComplexF64), m in 0:25,
        side in ('L', 'R'), uplo in ('L', 'U'), trans in ('N', 'T', 'C'), diag in ('N', 'U')
        n = 5
        A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
        alpha = T <: Complex ? T(0.7, -0.2) : T(0.7)
        M = op_triangle(T, A, uplo, trans, diag)
        expected = alpha * (side == 'L' ? M * B : B * M)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, side, m, n, alg))
        for supplied in (false, true)
            out = copy(B)
            supplied ? IB.trmm!(side, uplo, trans, diag, alpha, A, out, ws, alg) :
                       IB.trmm!(side, uplo, trans, diag, alpha, A, out, alg)
            @test isapprox(out, expected; rtol=50max(m, n) * eps(real(T)),
                           atol=50max(m, n) * eps(real(T)) * max(norm(expected), 1))
        end
    end
    for T in (Float64, ComplexF64), operand in (:A, :B), trans in ('N', 'T', 'C')
        A, B = trmm_operands(rng, T, 'L', 'U', 'N', 11, 7)
        expected = op_triangle(T, A, 'U', trans, 'N') * B
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', 11, 7, alg))
        for (_, v) in matrix_variants(operand === :A ? A : B)
            a, b = operand === :A ? (v, copy(B)) : (A, v)
            IB.trmm!('L', 'U', trans, 'N', 1, a, b, ws, alg)
            @test isapprox(b, expected; rtol=1000eps(real(T)), atol=1000eps(real(T)))
        end
    end
end

@testitem "Fast: selected arithmetic and conservative bounds" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261027)
    alg = IB.Fast(trmm_pack_order=4, trmm_pack_columns=4)
    for T in (Float64, ComplexF64), n in (3, 4, 5, 9, 10)
        A, B = test_randn(rng, T, n, n), test_randn(rng, T, n, n)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', n, n, alg))
        result = IB.trmm!('L', 'U', 'C', 'U', 0.7, A, copy(B), ws, alg)
        inner = T <: Real && n >= 4 ? IB.gemm_profile(T, :default).packed :
                IB.default_algorithm(IB.trmm!, T)
        expected = T <: Complex && n <= 9 ?
            IB.trmm!('L', 'U', 'C', 'U', 0.7, A, copy(B), inner) :
            IB.trmm!('L', 'U', 'C', 'U', 0.7, A, copy(B), ws, inner)
        @test bits_equal(result, expected)
        for inner in (IB.Reference(), IB.default_algorithm(IB.trmm!, T))
            @test IB.rounding_depth(IB.trmm!, alg, T, n) >=
                  IB.rounding_depth(IB.trmm!, inner, T, n)
            @test IB.underflow_weight(IB.trmm!, alg, T, 0.7, n) >=
                  IB.underflow_weight(IB.trmm!, inner, T, 0.7, n)
        end
    end
    for T in (Float64, ComplexF64), n in (0, 7, 65)
        for inner in (IB.vectorized_geqrf(T), IB.blocked_geqrf(T))
            @test IB.rounding_depth(IB.geqrf!, IB.Fast(), T, n, n) >=
                  IB.rounding_depth(IB.geqrf!, inner, T, n, n)
            @test IB.underflow_weight(IB.geqrf!, IB.Fast(), T, n, n) >=
                  IB.underflow_weight(IB.geqrf!, inner, T, n, n)
        end
    end
end

@testitem "Fast: validation, fallback types and zero scalars" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    for field in (:qr_crossover, :trmm_pack_order, :trmm_pack_columns, :gemv_batch_rows,
                  :gemm_dots_max)
        @test_throws ArgumentError IB.Fast(; (field => -1,)...)
        @test_throws ArgumentError IB.Fast(; (field => big(typemax(Int)) + 1,)...)
    end
    @test_throws MethodError IB.Fast(trmm_unpacked_max=0)
    alg = IB.Fast(qr_crossover=0, trmm_pack_order=1, trmm_pack_columns=1)
    A = ones(8, 8)
    B = ones(8, 5)
    tau = zeros(5)
    for (f, args) in ((IB.geqrf_workspace_size, (Float64, -1, 5)),
                      (IB.trmm_workspace_size, (Float64, 'L', 8, -1)),
                      (IB.trmm_workspace_size, (Float64, 'X', 8, 5)))
        @test_throws ArgumentError f(args..., alg)
    end
    qbytes = IB.geqrf_workspace_size(Float64, 8, 5, alg)
    tbytes = IB.trmm_workspace_size(Float64, 'L', 8, 5, alg)
    @test qbytes > 0 && tbytes > 0
    @test_throws ArgumentError IB.geqrf!(B, tau, zeros(UInt8, qbytes - 1), alg)
    @test B == ones(8, 5) && tau == zeros(5)
    @test_throws ArgumentError IB.trmm!('L', 'U', 'T', 'N', 1, A, B,
                                       zeros(UInt8, tbytes - 1), alg)
    @test B == ones(8, 5)
    @test_throws DimensionMismatch IB.trmm!('L', 'U', 'T', 'N', 1, ones(7, 7), B, alg)
    @test_throws DimensionMismatch IB.geqrf!(B, zeros(4), alg)
    @test_throws ArgumentError IB.trmm!('L', 'U', 'T', 'N', 1im, A, B, alg)
    fill!(A, NaN)
    fill!(B, NaN)
    IB.trmm!('L', 'U', 'T', 'N', 0, A, B, zeros(UInt8, tbytes), alg)
    @test all(iszero, B)
    for (TA, TB) in ((Float32, Float64), (Int, Int), (Float16, Float16))
        A, B = ones(TA, 4, 4), ones(TB, 4, 3)
        T = promote_type(TA, TB)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', 4, 3, alg))
        @test IB.trmm!('L', 'U', 'T', 'N', 1, A, B, ws, alg) ==
              [TB(i) for i in 1:4, j in 1:3]
    end
    @test IB.geqrf_workspace_size(Float16, 4, 3, alg) == 0
    F, tau = ones(Float16, 4, 3), zeros(Float16, 3)
    E, et = copy(F), copy(tau)
    IB.geqrf!(F, tau, UInt8[], alg)
    IB.geqrf!(E, et)
    @test bits_equal(F, E) && bits_equal(tau, et)
end

@testitem "Fast: lowercase workspace flags" tags = [:other] begin
    const IB = InnerBLAS
    alg = IB.Fast(trmm_pack_order=4, trmm_pack_columns=4)
    m, n = 8, 5
    @test IB.trmm_workspace_size(Float64, 'L', m, n, alg) > 0
    for side in ('L', 'R')
        bytes = IB.trmm_workspace_size(Float64, lowercase(side), m, n, alg)
        @test bytes == IB.trmm_workspace_size(Float64, side, m, n, alg)
        k = side == 'L' ? m : n
        A, B = ones(k, k), ones(m, n)
        IB.trmm!(lowercase(side), 'U', 'T', 'N', 1, A, B, zeros(UInt8, bytes), alg)
        @test B == [Float64(side == 'L' ? i : n - j + 1) for i in 1:m, j in 1:n]
    end
end

@testitem "Fast: allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, V, W = Matrix{T}, Vector{T}, Vector{UInt8}
        @test isempty(allocations(IB.geqrf!, M, V, W, typeof(IB.Fast())))
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, W, typeof(IB.Fast())))
    end
    rng = StableRNG(20261028)
    alg = IB.Fast(qr_crossover=4, trmm_pack_order=4, trmm_pack_columns=4)
    A, B = test_randn(rng, Float64, 17, 17), test_randn(rng, Float64, 17, 11)
    bytes = IB.trmm_workspace_size(Float64, 'L', 17, 11, alg)
    call(out) = IB.trmm!('L', 'U', 'T', 'N', 0.7, A, copyto!(out.B, B), out.ws, alg)
    @test concurrent_results_match(call, () -> (; B=copy(B), ws=zeros(UInt8, bytes)), (A, B))
end

@testitem "Fast: complex transposed TRMM gives the bits of the default" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261029)
    for T in (ComplexF32, ComplexF64), n in (9, 130), trans in ('T', 'C')
        A, B = test_randn(rng, T, n, n), test_randn(rng, T, n, 7)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', n, 7, IB.Fast()))
        @test bits_equal(IB.trmm!('L', 'U', trans, 'N', 0.7, A, copy(B), ws, IB.Fast()),
                         IB.trmm!('L', 'U', trans, 'N', 0.7, A, copy(B),
                                  IB.default_algorithm(IB.trmm!, A, B)))
    end
end

# A complex left product with op(A) = A keeps the default tile under a profile
# of the `:avx512` register file from the orders of `TRMM_WIDE_PROFILE_ORDERS`
# up to the packing order: the selection, the bits, which are those of the
# default with either tile, and a query that covers the call.
@testitem "Fast: complex left TRMM under an AVX-512 profile" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261203)
    for T in (ComplexF32, ComplexF64)
        least = IB.type_entry(IB.TRMM_WIDE_PROFILE_ORDERS, T)
        wide = IB.Fast(IB.gemm_profile(T, :avx512))
        @test !IB.keeps_default_tile(wide, T, least - 1)
        @test IB.keeps_default_tile(wide, T, least)
        @test IB.keeps_default_tile(wide, T, IB.TRMM_LEFT_PACK_ORDER - 1)
        @test !IB.keeps_default_tile(wide, T, IB.TRMM_LEFT_PACK_ORDER)
        @test !IB.keeps_default_tile(IB.Fast(IB.gemm_profile(T, :avx2)), T, least)
        @test !IB.keeps_default_tile(IB.Fast(), T, least)
        @test !IB.keeps_default_tile(IB.Fast(IB.gemm_profile(real(T), :avx512)), real(T), least)
        # A profile of another label with the first unpacked tile of
        # `:avx512`, as a measured profile holds it, keeps the default tile
        # on x86-64; the profile of the table keeps it on every architecture.
        p = IB.gemm_profile(T, :avx512)
        measured = IB.Fast(IB.GemmProfile(:measured, p.unpacked, p.packed, p.bysize, p.trsm))
        @test IB.measured_left_tile(p.bysize, T)
        for arch in (:x86_64, :aarch64)
            @test IB.keeps_default_tile(wide, T, least, arch)
            @test IB.keeps_default_tile(measured, T, least, arch) == (arch === :x86_64)
            @test !IB.keeps_default_tile(measured, T, least - 1, arch)
            @test !IB.keeps_default_tile(measured, T, IB.TRMM_LEFT_PACK_ORDER, arch)
        end
        # The row block of the tile does not enter.
        for row_bytes in (16, 32, 64)
            u = IB.profile_algorithms(T, first(IB.gemm_tiles(T, :avx512)), row_bytes)[1]
            rows = IB.with_fields(p.bysize; unpacked=u)
            @test IB.keeps_default_tile(
                IB.Fast(IB.GemmProfile(:measured, u, p.packed, rows, p.trsm)), T, least, :x86_64)
        end
        # No other tile was measured against the default left tile.
        others = Any[IB.gemm_profile(T, file).bysize for file in (:avx2, :neon, :default)]
        for tile in IB.gemm_tiles(T, :avx512)[2:end]
            push!(others, IB.with_fields(p.bysize; unpacked=IB.profile_algorithms(T, tile)[1]))
        end
        for other in others
            @test !IB.measured_left_tile(other, T)
            @test !IB.keeps_default_tile(
                IB.Fast(IB.GemmProfile(:measured, other.unpacked, p.packed, other, p.trsm)), T,
                least, :x86_64)
        end
        @test !IB.measured_left_tile(IB.Reference(), T)
        @test !IB.keeps_default_tile(IB.Fast(IB.Tuned()), T, least, :x86_64)
        for m in (least - 1, least, least + 5), n in (3, 17), uplo in ('U', 'L'), diag in ('N', 'U')
            A, B = test_randn(rng, T, m, m), test_randn(rng, T, m, n)
            d = IB.default_algorithm(IB.trmm!, A, B)
            expected = IB.trmm!('L', uplo, 'N', diag, T(0.7), A, copy(B), d)
            ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', m, n, wide))
            @test length(ws) >= IB.trmm_workspace_size(T, 'L', m, n, d)
            @test bits_equal(IB.trmm!('L', uplo, 'N', diag, T(0.7), A, copy(B), wide), expected)
            @test bits_equal(IB.trmm!('L', uplo, 'N', diag, T(0.7), A, copy(B), ws, wide),
                             expected)
            for arch in (:x86_64, :aarch64)
                bytes = IB.trmm_workspace_bytes(T, 'L', m, n, measured, arch)
                @test bytes >= IB.trmm_workspace_size(T, 'L', m, n, d)
                run(w) = IB.trmm_checked!(true, uplo == 'U', IB.NoTrans(), diag == 'U', T(0.7),
                                          A, copy(B), w, measured, Val(arch))
                @test bits_equal(run(nothing), expected)
                @test bits_equal(run(zeros(UInt8, bytes)), expected)
            end
        end
        M = Matrix{T}
        @test isempty(allocations(IB.trmm!, Char, Char, Char, Char, T, M, M, Vector{UInt8},
                                  typeof(measured)))
    end
end

@testitem "Fast: the real transposed TRMM packing rule" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261030)
    alg = IB.Fast()
    @test (alg.trmm_pack_order, alg.trmm_pack_columns) == (4, 128)
    @test IB.TRMM_TRANSPOSED_TILES ==
          (upper=384, lower=256, lower_columns=12, narrow=64, narrow_columns=4)
    for T in (Float32, Float64),
        (m, n) in ((0, 3), (3, 0), (15, 64), (16, 4), (16, 3), (16, 16), (64, 8), (64, 11),
                   (64, 12), (64, 15), (64, 16), (100, 24), (100, 32), (192, 11), (192, 12),
                   (193, 12), (256, 4), (257, 4), (512, 31), (512, 32), (512, 63), (512, 64),
                   (600, 128), (100, 1), (3, 16), (4, 7), (4, 8), (8, 15), (8, 16), (11, 12),
                   (12, 12), (32, 8), (33, 8), (33, 16), (65, 16), (65, 3), (64, 3), (65, 4),
                   (256, 12), (257, 12), (384, 2), (385, 2), (385, 11), (400, 12))
        A, B = test_randn(rng, T, m, m), test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', m, n, alg))
        for uplo in ('U', 'L'), trans in ('T', 'C'), diag in ('N', 'U'), supplied in (true, false)
            # op(A) is lower triangular for an upper A.
            lower = uplo == 'U'
            columns = lower ? max(m <= 32 ? 8 : m <= 64 ? 16 : 24, m ÷ 8) :
                      max(m < 12 ? 16 : 12, m ÷ 32)
            # A large call without a workspace takes the workspace of its task.
            packs = (supplied || IB.task_work(m, n, m)) && m >= 4 && n >= min(128, columns)
            tiles = lower ? (m <= 256 && n >= 12) || (m <= 64 && n >= 4) : m <= 384
            inner = packs ? IB.gemm_profile(T, :default).packed :
                    IB.default_algorithm(IB.trmm!, T)
            # Inside the tile bounds the default runs the reference order.
            tiles == IB.trmm_real_tiles(T, lower, m, n) || error("tile rule")
            if tiles && !packs && m > 0 && n > 0
                @test bits_equal(IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B)),
                                 IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B),
                                          IB.Reference()))
            end
            expected = packs ? IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), ws, inner) :
                       IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), inner)
            out = supplied ? IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), ws, alg) :
                  IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), alg)
            @test bits_equal(out, expected)
            # A profile gives the bits of `Fast()`.
            p = IB.Fast(IB.gemm_profile(T, :avx2))
            outp = supplied ? IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), ws, p) :
                   IB.trmm!('L', uplo, trans, diag, 0.7, A, copy(B), p)
            @test bits_equal(outp, out)
        end
    end
    # The tiles keep the zero scalar, the quick paths and the scalar checks.
    A, B = fill(NaN, 9, 9), fill(NaN, 9, 13)
    @test IB.trmm!('L', 'L', 'T', 'N', 0, A, B, alg) == zeros(9, 13)
    @test_throws ArgumentError IB.trmm!('L', 'L', 'T', 'N', 1im, ones(9, 9), ones(9, 13), alg)
end

@testitem "Fast: QR heads of the reflector products" tags = [:other, :allocation] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    r = IB.QR_PEEL_ROWS
    # A matrix whose columns all start at the offset `off` within a cache line.
    function placed(T, m, n, off)
        e = 64 ÷ sizeof(T)
        P = test_randn(rng, T, e * cld(m + e, e), n)
        first = Int((-UInt(pointer(P))) & UInt(63)) ÷ sizeof(T) + off
        return view(P, (first + 1):(first + m), :)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in ((r - 1, 24), (r, 40), (r + 37, 9)),
        off in (0, 1)
        A = placed(T, m, n, off)
        A0 = copy(A)
        tau = zeros(T, n)
        for ws in (nothing, zeros(UInt8, IB.geqrf_workspace_size(T, m, n, IB.Fast())))
            copyto!(A, A0)
            w = ws === nothing ? () : (ws,)
            IB.geqrf!(A, tau, w..., IB.Fast())
            inner = IB.fast_qr(T, ws, IB.Fast(), m, n)
            expected = m >= r ? IB.peeled_panel(inner) : inner
            E, et = placed(T, m, n, off), zeros(T, n)
            copyto!(E, A0)
            IB.geqrf!(E, et, w..., expected)
            @test bits_equal(A, E) && bits_equal(tau, et)
            R = T <: Complex ? ComplexF64 : Float64
            err, scale = qr_residuals(R, A0, A, tau)
            @test all(err .<= 50max(m, n) * eps(real(T)) .* max.(scale, 1))
        end
    end
    @test IB.peeled_panel(IB.vectorized_geqrf(Float64)).product isa IB.Peeled
    @test IB.peeled_panel(IB.blocked_geqrf(Float64)).panel.product isa IB.Peeled
    @test IB.peeled_panel(IB.Reference()) === IB.Reference()
    A = randn(rng, r, 8)
    M, V = typeof(A), Vector{Float64}
    @test isempty(allocations(IB.geqrf!, M, V, Vector{UInt8}, typeof(IB.Fast())))
end
