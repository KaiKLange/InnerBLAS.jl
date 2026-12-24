# Tests of `gemm!` with `Packed`: the bits of the reference kernel applied to
# the blocks of `kc` steps one after the other, for every pair of flags,
# several block sizes that leave partial blocks and micro-panels, layouts and
# complex types with real and complex scalars; packing by vectors against
# packing by elements, with conjugation; accuracy with its depth; the
# workspace, its size and its errors; allocation, concurrent calls and the
# parameter checks.

@testsetup module PackedCases
using InnerBLAS
const IB = InnerBLAS
export packed_algorithms, op_dims

# Block sizes that leave partial micro-panels and several blocks in each
# dimension, a single step per block, and blocks larger than the matrices.
function packed_algorithms(::Type{T}) where {T}
    W = 64 ÷ sizeof(real(T))
    return (IB.Packed{W,1,6,1}(13, 7, 11), IB.Packed{W,1,6,1}(3, 1, 2),
            IB.Packed{W,2,4,2}(2W, 16, 8), IB.Packed{4,3,5,1}(12, 9, 10),
            IB.Packed{W,1,6,1}(1000, 1000, 1000))
end

op_dims(trans, m, n) = trans == 'N' ? (m, n) : (n, m)
end

@testitem "gemm!: Packed equals the reference by blocks" tags = [:products] setup = [TestUtils, PackedCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(110)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in packed_algorithms(T),
        (m, n, k) in ((1, 1, 1), (7, 6, 5), (13, 11, 7), (30, 25, 40), (8, 0, 3), (5, 4, 0)),
        ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
        R = real(T)
        scalars = Any[(R(0.7), zero(R)), (R(-1.3), one(R)), (R(0.4), R(-2.1))]
        T <: Complex && push!(scalars, (T(0.3 - 1.1im), zero(T)), (R(0.8), T(-0.5 + 0.9im)),
                              (T(-1.2 + 0.4im), R(0.6)))
        α, β = rand(rng, scalars)
        A = test_randn(rng, T, op_dims(ta, m, k)...)
        B = test_randn(rng, T, op_dims(tb, k, n)...)
        C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg)
        @test bits_equal(C, blocked_reference(ta, tb, α, A, B, β, copy(C0), alg.kc))
        # With kc >= k the blocks are the whole inner dimension, the reference.
        k <= alg.kc &&
            @test bits_equal(C, IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference()))
    end
end

@testitem "gemm!: Packed vector packing equals packing by elements" tags = [:products] setup = [
    TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(114)
    # A unit-stride matrix is packed by vectors and transposes of blocks of
    # pack_lanes steps, the same values as a generic matrix, packed one
    # element at a time, for every remainder of the steps, of the rows and of
    # the micro-panels copied together. A complex op(A) is packed into
    # micro-panels of separate parts, and both operands are conjugated for
    # ConjTrans. Every element of the micro-panels is written, the missing
    # rows or columns of a partial one with zeros, and nothing after them, the
    # space that `gemm_workspace_size` provides.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        PW = IB.pack_lanes(real(T))
        P = test_randn(rng, T, 3PW + 60, 3PW + 60)
        for (MR, NR) in ((PW, 6), (2PW, 4), (12, 5), (3, 2)),
            X in (P, view(P, 2:(3PW + 58), 3:(3PW + 59)))
            G = GenericMatrix(collect(X))
            mrs = (0, 1, MR - 1, MR, MR + 1, 3MR + 1)
            nrs = (0, 1, NR - 1, NR, NR + 1, (2IB.PACK_GROUP + 1) * NR + 1)
            flags = T <: Real ? (IB.NoTrans(), IB.Trans()) :
                    (IB.NoTrans(), IB.Trans(), IB.ConjTrans())
            for fl in flags, kb in 0:(3PW + 1)
                for mb in mrs
                    mb + 2 <= size(X, fl isa IB.NoTrans ? 1 : 2) || continue
                    len = cld(mb, MR) * MR * kb
                    v, g = fill(T(NaN), len + 64), fill(T(NaN), len + 64)
                    GC.@preserve X v g begin
                        IB.pack_a!(Val(MR), fl, X, pointer(v), 2, 2, mb, kb)
                        IB.pack_a!(Val(MR), fl, G, pointer(g), 2, 2, mb, kb)
                    end
                    @test isequal(v, g) && all(isnan, view(v, (len + 1):(len + 64)))
                    @test !any(isnan, view(v, 1:len))
                    @test count(iszero, reinterpret(real(T), v[1:len])) ==
                          (T <: Complex ? 2 : 1) * (cld(mb, MR) * MR - mb) * kb
                end
                for nb in nrs
                    nb + 2 <= size(X, fl isa IB.NoTrans ? 2 : 1) || continue
                    len = cld(nb, NR) * NR * kb
                    v, g = fill(T(NaN), len + 64), fill(T(NaN), len + 64)
                    GC.@preserve X v g begin
                        IB.pack_b!(Val(NR), fl, X, pointer(v), 2, 2, kb, nb)
                        IB.pack_b!(Val(NR), fl, G, pointer(g), 2, 2, kb, nb)
                    end
                    @test isequal(v, g) && all(isnan, view(v, (len + 1):(len + 64)))
                    @test !any(isnan, view(v, 1:len))
                    @test count(iszero, reinterpret(real(T), v[1:len])) ==
                          (T <: Complex ? 2 : 1) * (cld(nb, NR) * NR - nb) * kb
                end
            end
        end
    end
end

@testitem "gemm!: Packed accuracy, layouts and wrapper form" tags = [:products] setup = [TestUtils,
                                                                       PackedCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(111)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64), ta in ('N', 'T', 'C'),
        tb in ('N', 'T', 'C')
        # 'C' is 'T' for a real type.
        T <: Real && 'C' in (ta, tb) && continue
        alg = IB.Packed{64 ÷ sizeof(real(T)),1,6,1}(17, 13, 23)
        m, n, k = 37, 29, 61
        α, β = real(T)(0.7), real(T)(-0.4)
        A = test_randn(rng, T, op_dims(ta, m, k)...)
        B = test_randn(rng, T, op_dims(tb, k, n)...)
        C0 = test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
        C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg)
        exact = IB.gemm!(ta, tb, to_reference(α), to_reference(A), to_reference(B),
                         to_reference(β), to_reference(C0))
        opA, opB = op_matrix(ta, A), op_matrix(tb, B)
        S = abs(to_reference(α)) .* (abs.(to_reference(collect(opA))) *
                                     abs.(to_reference(collect(opB)))) .+
            abs(to_reference(β)) .* abs.(to_reference(C0))
        D = IB.rounding_depth(IB.gemm!, alg, T, m, n, k)
        μ = IB.underflow_weight(IB.gemm!, alg, T, α, m, n, k)
        bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
        @test record!(worst, (T, ta, tb), error_ratio(C, exact, bound)) <= 1
        # The wrapper form gives the same bits, and so does every layout of A,
        # B and C; a C without unit-stride columns runs the reference loops on
        # the same blocks.
        @test bits_equal(IB.gemm!(α, opA, opB, β, copy(C0), ws, alg), C)
        As, Bs = matrix_variants(A), matrix_variants(B)
        for (i, (_, Cv)) in enumerate(matrix_variants(C0))
            Av = As[mod1(i + 1, length(As))][2]
            Bv = Bs[mod1(i + 2, length(Bs))][2]
            IB.gemm!(ta, tb, α, Av, Bv, β, Cv, ws, alg)
            @test bits_equal(collect(Cv), C)
        end
    end
    report(worst, "gemm! Packed")
end

@testitem "gemm!: Packed workspace" tags = [:products] setup = [TestUtils, PackedCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(112)
    alg = IB.Packed{8,2,6,1}(20, 10, 14)
    # The packed blocks: min(mc, m) rows rounded up to 16 by min(kc, k)
    # steps, and min(kc, k) steps by min(nc, n) columns rounded up to 6, with
    # 63 bytes of slack for each.
    @test IB.gemm_workspace_size(Float64, 50, 40, 30, alg) == (32 * 10 + 10 * 18) * 8 + 126
    @test IB.gemm_workspace_size(Float64, 5, 4, 3, alg) == (16 * 3 + 3 * 6) * 8 + 126
    @test IB.gemm_workspace_size(Float32, 0, 0, 0, alg) == 126
    @test IB.gemm_workspace_size(Float64, 50, 40, 30, IB.Reference()) == 0
    @test IB.gemm_workspace_size(Float64, 50, 40, 30, IB.Unpacked{8,1,6,1}()) == 0
    for dims in ((-1, 1, 1), (1, -1, 1), (1, 1, -1))
        @test_throws ArgumentError IB.gemm_workspace_size(Float64, dims..., alg)
    end
    big = IB.Packed{8,1,1,1}(typemax(Int), typemax(Int), typemax(Int))
    @test_throws ArgumentError IB.gemm_workspace_size(Float64, typemax(Int), typemax(Int),
                                                      typemax(Int), big)
    m, n, k = 23, 19, 25
    A, B, C0 = test_randn(rng, Float64, m, k), test_randn(rng, Float64, k, n), test_randn(rng, Float64, m, n)
    expected = blocked_reference('N', 'N', 0.5, A, B, -1.5, copy(C0), alg.kc)
    bytes = IB.gemm_workspace_size(Float64, m, n, k, alg)
    # Any contents and any address of the workspace give the same bits, and
    # nothing beyond the required bytes is written.
    for offset in (0, 1, 7, 63)
        g = GuardedBuffer(bytes; offset)
        fill!(workspace_view(g), 0xff)
        @test bits_equal(IB.gemm!('N', 'N', 0.5, A, B, -1.5, copy(C0), workspace_view(g), alg),
                         expected)
        @test guards_intact(g)
    end
    # With fewer steps than kc and at least PACKED_WIDE_COLUMNS columns in a
    # block, the query holds more rows than mc: 50 rows, at most mc kc = 200
    # elements over 3 steps in multiples of 16 rows, 64, rounded up from
    # min(64, 50). A call also accepts the block of mc rows, and any size
    # between gives the same bits and writes nothing beyond it.
    wide = IB.Packed{8,2,6,1}(20, 10, 120)
    @test IB.PACKED_WIDE_COLUMNS == 96
    @test IB.gemm_workspace_size(Float64, 50, 100, 3, wide) == (64 * 3 + 3 * 102) * 8 + 126
    @test IB.gemm_minimum_workspace(Float64, 50, 100, 3, wide) == (32 * 3 + 3 * 102) * 8 + 126
    @test IB.gemm_workspace_size(Float64, 50, 95, 3, wide) == (32 * 3 + 3 * 96) * 8 + 126
    @test IB.gemm_workspace_size(Float64, 50, 100, 9, wide) == (32 * 9 + 9 * 102) * 8 + 126
    @test IB.gemm_workspace_size(Float64, 50, 40, 3, alg) == (32 * 3 + 3 * 18) * 8 + 126
    @test IB.gemm_workspace_size(Float64, wide) >= IB.gemm_workspace_size(Float64, 50, 100, 3, wide)
    for (ms, ns, ks) in ((50, 100, 3), (130, 97, 4), (77, 100, 9), (64, 130, 1), (64, 95, 2),
                         (200, 250, 23))
        As, Bs = test_randn(rng, Float64, ms, ks), test_randn(rng, Float64, ks, ns)
        Cs0 = test_randn(rng, Float64, ms, ns)
        ref = blocked_reference('N', 'N', 0.5, As, Bs, -1.5, copy(Cs0), wide.kc)
        lo = IB.gemm_minimum_workspace(Float64, ms, ns, ks, wide)
        hi = IB.gemm_workspace_size(Float64, ms, ns, ks, wide)
        @test lo <= hi
        for len in unique((lo, (lo + hi) ÷ 2, hi, 2hi)), offset in (0, 5)
            g = GuardedBuffer(len; offset)
            fill!(workspace_view(g), 0xff)
            @test bits_equal(IB.gemm!('N', 'N', 0.5, As, Bs, -1.5, copy(Cs0),
                                      workspace_view(g), wide), ref)
            @test guards_intact(g)
        end
        @test_throws ArgumentError IB.gemm!('N', 'N', 0.5, As, Bs, -1.5, copy(Cs0),
                                            zeros(UInt8, lo - 1), wide)
    end
    # A missing, short or strided workspace raises before anything is written.
    C = copy(C0)
    @test_throws ArgumentError IB.gemm!('N', 'N', 0.5, A, B, -1.5, C, alg)
    @test_throws ArgumentError IB.gemm!(0.5, A, B, -1.5, C, alg)
    @test_throws ArgumentError IB.gemm!('N', 'N', 0.5, A, B, -1.5, C,
                                        zeros(UInt8, bytes - 1), alg)
    @test_throws ArgumentError IB.gemm!('N', 'N', 0.5, A, B, -1.5, C,
                                        view(zeros(UInt8, 2bytes), 1:2:(2bytes)), alg)
    @test C == C0
    # The other algorithms accept a workspace and do not use it.
    U = IB.Unpacked{8,1,6,1}()
    @test bits_equal(IB.gemm!('N', 'N', 0.5, A, B, -1.5, copy(C0), UInt8[], U),
                     IB.gemm!('N', 'N', 0.5, A, B, -1.5, copy(C0), U))
    @test bits_equal(IB.gemm!('N', 'N', 0.5, A, B, -1.5, copy(C0), UInt8[], IB.Reference()),
                     IB.gemm!('N', 'N', 0.5, A, B, -1.5, copy(C0), IB.Reference()))
    # The quick paths check the workspace and do not read A and B.
    An, Bn = nan_filled(Float64, m, k), fill(Inf, k, n)
    @test IB.gemm!('N', 'N', 0.0, An, Bn, 2.0, copy(C0), zeros(UInt8, bytes), alg) == 2 .* C0
    @test_throws ArgumentError IB.gemm!('N', 'N', 0.0, An, Bn, 2.0, copy(C0), UInt8[], alg)
end

@testitem "gemm!: Packed parameters, depth, allocation and concurrent calls" tags = [:products, :allocation] setup = [
    TestUtils, PackedCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    for (mc, kc, nc) in ((0, 1, 1), (1, 0, 1), (1, 1, 0), (-1, 1, 1))
        @test_throws ArgumentError IB.Packed{8,1,6,1}(mc, kc, nc)
    end
    @test_throws ArgumentError IB.Packed{3,1,6,1}(8, 8, 8)
    @test_throws ArgumentError IB.dot(ones(3), ones(3), IB.Packed{8,1,6,1}(8, 8, 8))
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, ones(Float32, 2, 2), ones(2, 2),
                                        0.0, zeros(2, 2), zeros(UInt8, 10^4),
                                        IB.Packed{8,1,6,1}(8, 8, 8))
    # Depth: the first block's products and one store per block.
    alg = IB.Packed{8,1,6,1}(16, 10, 12)
    @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 2, 0) == 1
    @test IB.rounding_depth(IB.gemm!, alg, Float64, 0, 2, 5) == 0
    @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 2, 5) == 6
    @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 2, 25) == 13
    @test IB.rounding_depth(IB.gemm!, alg, ComplexF64, 3, 2, 25) == 26
    μ = IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, 3, 2, 25)
    @test 16.5 <= μ <= 16.5 * (1 + 1e-14)
    @test IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, 3, 2, 5) >=
          IB.underflow_weight(IB.gemm!, IB.Reference(), Float64, -0.5, 3, 2, 5)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        Wv = SubArray{UInt8,1,Vector{UInt8},Tuple{UnitRange{Int}},true}
        P = IB.Packed{64 ÷ sizeof(real(T)),1,6,1}
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Ws, P))
        @test isempty(allocations(IB.gemm!, T, Transpose{T,M}, M, T, M, Wv, P))
        # A C without unit-stride columns runs the reference loops on blocks.
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, Ms, Ws, P))
    end
    rng = StableRNG(113)
    A, B = test_randn(rng, Float64, 40, 30), test_randn(rng, Float64, 25, 30)
    alg = IB.Packed{8,1,6,1}(16, 8, 12)
    bytes = IB.gemm_workspace_size(Float64, 40, 25, 30, alg)
    # Each task owns its output and its workspace.
    call(out) = IB.gemm!('N', 'T', 0.5, A, B, 0.0, out[1], out[2], alg)
    @test concurrent_results_match(call, () -> (fill(NaN, 40, 25), zeros(UInt8, bytes)),
                                   (A, B))
end

@testitem "gemm!: Packed tiles of several vectors on padded column groups" tags = [:products] setup = [
    TestUtils, PackedCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(118)
    threads = BLAS.get_num_threads()
    BLAS.set_num_threads(1)
    # The tiles of the profile `:avx512`, of four vectors by six columns for
    # a real type and of two for a complex one, with blocks that are not
    # multiples of the tile. The tile of the last columns of `C` covers six
    # columns for every `n`, and stores the existing ones: the bits are those
    # of the reference kernel by blocks for a matrix, for columns twice the
    # leading dimension apart, for columns in reverse order and for rows two
    # elements apart, and every other element of the parent keeps its bits.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(real(T))
        alg = T <: Real ? IB.Packed{W,4,6,2}(4W + 2, 7, 11) : IB.Packed{W,2,6,1}(2W + 2, 7, 11)
        MR, NR = (T <: Real ? 4W : 2W), 6
        F = real(T)
        flags = T <: Real ? ('N', 'T') : ('N', 'T', 'C')
        scalars = Any[(F(0.7), zero(F)), (F(-1.3), one(F)), (F(0.4), F(-2.1))]
        T <: Complex && push!(scalars, (T(0.3 - 1.1im), zero(T)), (F(0.8), T(-0.5 + 0.9im)),
                              (T(-1.2 + 0.4im), F(0.6)))
        # The rows include those of a padded tile of three vectors.
        for m in unique([0:(W + 1); 2W + 1; 3W - 1; MR - 1; MR; MR + 1; 2MR + 3; 3MR]),
            n in 0:(3NR), k in (0, 1, alg.kc - 1, alg.kc + 1)

            pairs = (m, n) == (MR + 1, NR + 2) ? [(ta, tb) for ta in flags for tb in flags] :
                    [(rand(rng, flags), rand(rng, flags))]
            for (ta, tb) in pairs
                α, β = rand(rng, scalars)
                A = test_randn(rng, T, op_dims(ta, m, k)...)
                B = test_randn(rng, T, op_dims(tb, k, n)...)
                P0 = iszero(β) ? nan_filled(T, 2m + 1, 2n + 2) : test_randn(rng, T, 2m + 1, 2n + 2)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
                for region in ((1:m, 1:n), (1:m, 1:2:(2n)), (1:m, n:-1:1), (1:2:(2m), 1:n))
                    expected = blocked_reference(ta, tb, α, A, B, β, P0[region...], alg.kc)
                    P = copy(P0)
                    IB.gemm!(ta, tb, α, A, B, β, view(P, region...), ws, alg)
                    @test bits_equal(P[region...], expected)
                    P[region...] .= P0[region...]
                    @test bits_equal(P, P0)
                end
                # BLAS at one thread, within the rounding of `k + 2` operations.
                (iszero(β) || k == 0) && continue
                C0 = P0[1:m, 1:n]
                C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg)
                library = BLAS.gemm!(ta, tb, T(α), A, B, T(β), copy(C0))
                scale = abs(α) .* (abs.(op_matrix(ta, A)) * abs.(op_matrix(tb, B))) .+
                        abs(β) .* abs.(C0)
                @test all(abs.(C .- library) .<= 8 * (k + 2) * eps(F) .* scale)
            end
        end
    end
    BLAS.set_num_threads(threads)
end

@testitem "rank-k and symmetric products: Packed tiles of several vectors on padded column groups" tags = [
    :products] setup = [TestUtils, PackedCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(119)
    # The same tiles in the packed drivers of the products of a triangle and
    # of the products with a symmetric or Hermitian operand. Their tiles of
    # the last columns, and the tiles on the diagonal of a triangle, store a
    # range of rows per column that is empty for some columns. The bits are
    # those of the tile of one vector with the same blocks of the inner
    # dimension, and for `syrk!` and `herk!` within one block those of the
    # reference kernel.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(real(T))
        wide = T <: Real ? IB.Packed{W,4,6,2}(4W + 2, 7, 11) : IB.Packed{W,2,6,1}(2W + 2, 7, 11)
        single = IB.Packed{W,1,6,1}(W + 2, 7, 11)
        MR, NR = (T <: Real ? 4W : 2W), 6
        F = real(T)
        ws = zeros(UInt8, 1 << 20)
        for n in [0:(3NR); MR + 1], k in (1, wide.kc - 1, wide.kc + 1), uplo in ('U', 'L'),
            (α, β) in ((F(0.7), zero(F)), (F(-1.3), F(0.4)))

            A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
            At = permutedims(A)
            C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
            calls = Any[alg -> IB.syrk!(uplo, 'N', α, A, β, copy(C0), ws, alg),
                        alg -> IB.syrk!(uplo, 'T', α, At, β, copy(C0), ws, alg),
                        alg -> IB.herk!(uplo, 'N', α, A, β, copy(C0), ws, alg),
                        alg -> IB.syr2k!(uplo, 'N', α, A, B, β, copy(C0), ws, alg),
                        alg -> IB.her2k!(uplo, 'N', α, A, B, β, copy(C0), ws, alg),
                        alg -> IB.gemmt!(uplo, 'N', 'T', α, A, B, β, copy(C0), ws, alg)]
            for call in calls
                @test bits_equal(call(wide), call(single))
            end
            if k < wide.kc
                @test bits_equal(calls[1](wide),
                                 IB.syrk!(uplo, 'N', α, A, β, copy(C0), IB.Reference()))
                @test bits_equal(calls[2](wide),
                                 IB.syrk!(uplo, 'T', α, At, β, copy(C0), IB.Reference()))
                @test bits_equal(calls[3](wide),
                                 IB.herk!(uplo, 'N', α, A, β, copy(C0), IB.Reference()))
            end
            for m in (3, MR + 1), side in ('L', 'R')
                order = side == 'L' ? m : n
                S, D = test_randn(rng, T, order, order), test_randn(rng, T, m, n)
                E0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
                for f in (IB.symm!, IB.hemm!)
                    @test bits_equal(f(side, uplo, α, S, D, β, copy(E0), ws, wide),
                                     f(side, uplo, α, S, D, β, copy(E0), ws, single))
                end
            end
        end
    end
end
