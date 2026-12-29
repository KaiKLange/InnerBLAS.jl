# Outputs of 8 columns and at most one vector of rows with `op(A) = A` and
# `op(B) = B` of a real type: the unpacked driver of the first tile of
# `:avx512` runs the 8 columns in one pass with a tile of 1 vector by 8
# columns (`gemm_few_rows!`), with the bits of every other schedule.

@testsetup module FewRowsCases
using Test, InnerBLAS, LinearAlgebra
const IB = InnerBLAS
export check_few_rows, warmed_bytes

# The bytes that a warmed call allocates, behind a function barrier.
@noinline function warmed_bytes(f::F, args::Vararg{Any,N}) where {F,N}
    f(args...)
    return @allocated f(args...)
end

# The products of `m` rows, `n` columns and `k` steps with the unpacked
# algorithm `unpacked` and the `BySize` algorithm `bysize` of one profile
# against the reference kernel, the default algorithm and BLAS, on matrices,
# with `views >= 1` also on views with a larger leading dimension, and with
# `views >= 2` also on a `C` with strided rows. `tools` holds the helpers of
# `TestUtils`.
function check_few_rows(rng, ::Type{T}, unpacked, bysize, rows, columns, steps, flags,
                        views::Int, tools) where {T}
    default = IB.default_gemm(T)
    for m in rows, n in columns, k in steps, (ta, tb) in flags
        α, β = ((T(0.7), zero(T)), (T(0.3), one(T)), (T(-1.2), T(0.4)))[rand(rng, 1:3)]
        A = ta == 'N' ? tools.test_randn(rng, T, m, k) : tools.test_randn(rng, T, k, m)
        B = tb == 'N' ? tools.test_randn(rng, T, k, n) : tools.test_randn(rng, T, n, k)
        C0 = iszero(β) ? tools.nan_filled(T, m, n) : tools.test_randn(rng, T, m, n)
        reference = IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference())
        got = IB.gemm!(ta, tb, α, A, B, β, copy(C0), unpacked)
        @test isequal(got, reference)
        blocked = tools.blocked_reference(ta, tb, α, A, B, β, copy(C0), bysize.packed.kc)
        ws = zeros(UInt8, max(IB.gemm_workspace_size(T, m, n, k, bysize),
                              IB.gemm_workspace_size(T, m, n, k, default)))
        @test isequal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), bysize), blocked)
        @test isequal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, bysize), blocked)
        @test isequal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, default), blocked)
        # BLAS at one thread, with the bound of an inner product of k steps.
        start = iszero(β) ? zeros(T, m, n) : copy(C0)
        blas = BLAS.gemm!(ta, tb, α, A, B, β, copy(start))
        bound = (k + 3) * eps(T) .* (abs(α) .* (abs.(tools.op_matrix(ta, A)) *
                                               abs.(tools.op_matrix(tb, B))) .+
                                     abs(β) .* abs.(start))
        @test all(abs.(got .- blas) .<= bound)
        views >= 1 || continue
        # Views with a larger leading dimension take the same route.
        PA, PB = zeros(T, size(A, 1) + 3, size(A, 2) + 1), zeros(T, size(B, 1) + 2, size(B, 2))
        VA = view(PA, 2:(size(A, 1) + 1), 1:size(A, 2))
        VB = view(PB, 1:size(B, 1), 1:size(B, 2))
        copyto!(VA, A)
        copyto!(VB, B)
        PC = fill(T(7), m + 5, n + 2)
        VC = view(PC, 3:(m + 2), 2:(n + 1))
        copyto!(VC, C0)
        IB.gemm!(ta, tb, α, VA, VB, β, VC, unpacked)
        @test isequal(VC, reference)
        @test all(==(T(7)), PC[1:2, :]) && all(==(T(7)), PC[(m + 3):end, :]) &&
              all(==(T(7)), PC[:, 1]) && all(==(T(7)), PC[:, n + 2])
        views >= 2 || continue
        # A `C` whose rows are not contiguous takes the tiles of the
        # algorithm.
        SC = fill(T(7), 2m + 1, n)
        VS = view(SC, 1:2:(2m - 1), 1:n)
        copyto!(VS, C0)
        IB.gemm!(ta, tb, α, A, B, β, VS, unpacked)
        @test isequal(VS, reference)
    end
    return nothing
end
end

@testitem "gemm!: the pass of 8 columns for outputs of few rows, the rule" tags = [:products] begin
    const IB = InnerBLAS
    unit, strided, N, Tr = IB.UnitStride(), IB.NonUnitStride(), IB.NoTrans(), IB.Trans()
    # The argument types of an instance of a call with concrete types.
    # Inference of callers with abstract arguments, which other items of a
    # process run, leaves instances with abstract signatures, also for
    # complex arrays; no call runs them, and they have no types here.
    signature(mi) = (t = mi.specTypes; t isa DataType && isconcretetype(t)) ? t.parameters :
                    Core.svec()
    for T in (Float32, Float64)
        W = 64 ÷ sizeof(T)
        profile = IB.gemm_profile(T, :avx512).unpacked
        @test profile isa IB.Unpacked{W,4,6,2} && IB.first_avx512_tile(profile, T)
        # The tile of the pass is that of the route of the triangle orders,
        # 3 vectors by 8 columns with 1 step, of which the pass runs one
        # vector. The blocks of rows and the spans of the algorithm do not
        # enter.
        tile = IB.few_rows_tile(profile, T, unit, N, N)
        @test tile === IB.Unpacked{W,3,8,1,W}() === IB.triangle_tile(IB.Unpacked{W,4,6,2,W}(), T)
        @test IB.few_rows_tile(IB.Unpacked{W,4,6,2,4}(), T, unit, N, N) === tile
        # Exactly 8 columns and at most one vector of rows.
        @test [(m, n) for m in 0:(4W + 1), n in 0:40 if IB.few_rows(tile, m, n)] ==
              [(m, 8) for m in 0:W]
        @test !IB.few_rows(nothing, 8, 8)
        # Every other tile of the tables, the default tile and the pattern
        # of the first tile with vectors of another width keep the groups
        # of their columns.
        for file in keys(IB.GEMM_TILES), (bytes, R, NR, KU) in IB.gemm_tiles(T, file)
            (bytes, R, NR, KU) == first(IB.gemm_tiles(T, :avx512)) && continue
            other = IB.Unpacked{bytes ÷ sizeof(T),R,NR,KU}()
            @test IB.few_rows_tile(other, T, unit, N, N) === nothing
        end
        @test IB.few_rows_tile(IB.default_gemm(T).unpacked, T, unit, N, N) === nothing
        @test IB.few_rows_tile(IB.Unpacked{W ÷ 2,4,6,2}(), T, unit, N, N) === nothing
        # A transposed operand and arrays without unit-stride columns, among
        # them a `C` whose rows are not contiguous, keep them as well.
        for (fa, fb) in ((N, Tr), (Tr, N), (Tr, Tr), (N, IB.ConjTrans()))
            @test IB.few_rows_tile(profile, T, unit, fa, fb) === nothing
        end
        @test IB.few_rows_tile(profile, T, strided, N, N) === nothing
        # The driver of the tile holds the pass and its tile of one vector
        # by 8 columns: after a product of the shape on matrices, the pass
        # has a compiled instance for the tile and the element type, and so
        # have the whole and the masked tile on three column panels. No
        # other function calls the pass.
        A, B, C = ones(T, W, 5), ones(T, 5, 8), zeros(T, W, 8)
        IB.gemm!('N', 'N', one(T), A, B, zero(T), C, profile)
        @test all(==(T(5)), C)
        IB.gemm!('N', 'N', one(T), view(A, 1:(W - 1), :), B, zero(T), view(C, 1:(W - 1), :),
                 profile)
        compiled(f, types...) = any(methods(f)) do method
            any(Base.specializations(method)) do mi
                all(any(p -> p <: S, signature(mi)) for S in types)
            end
        end
        panel = IB.ColumnPanel{T}
        @test compiled(IB.gemm_few_rows!, typeof(tile), AbstractMatrix{T})
        @test compiled(IB.gemm_tile!, IB.RegisterTile{W,1,8,1}, panel)
        @test compiled(IB.gemm_tile_edge!, IB.RegisterTile{W,1,8,1}, panel)
    end
    # Complex types have no such pass, with their first tile of `:avx512`
    # or with the real pattern.
    for T in (ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(real(T))
        profile = IB.gemm_profile(T, :avx512).unpacked
        @test IB.first_avx512_tile(profile, T)
        @test IB.few_rows_tile(profile, T, unit, N, N) === nothing
        @test IB.few_rows_tile(IB.Unpacked{W,4,6,2}(), T, unit, N, N) === nothing
    end
    complex_calls = [mi for mi in Base.specializations(only(methods(IB.gemm_few_rows!)))
                     if any(p -> p <: AbstractMatrix{<:Complex}, signature(mi))]
    @test isempty(complex_calls)
end

@testitem "gemm!: the pass of 8 columns for outputs of few rows gives the bits of the reference kernel" tags = [
    :products, :allocation,
] setup = [TestUtils, FewRowsCases] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2811)
    tools = (; test_randn, nan_filled, blocked_reference, op_matrix)
    # Both real types with the tile of `:avx512`: every count of rows of the
    # pass and next to it, 8 columns and the counts next to them, and inner
    # dimensions around the block of `kc` steps of `BySize`; then the rows
    # around one vector on views with a larger leading dimension.
    for T in (Float64, Float32)
        W = 64 ÷ sizeof(T)
        p = IB.gemm_profile(T, :avx512)
        check_few_rows(rng, T, p.unpacked, p.bysize, 0:(3W + 2), (7, 8, 9),
                       (0, 1, 2, 7, 255, 256, 257, 600), (('N', 'N'),), 0, tools)
        check_few_rows(rng, T, p.unpacked, p.bysize, (0, 1, W - 1, W, W + 1), (7, 8, 9),
                       (1, 7, 257), (('N', 'N'),), 1, tools)
        # The pass allocates nothing.
        A, B, C = test_randn(rng, T, W, 40), test_randn(rng, T, 40, 8), test_randn(rng, T, W, 8)
        ws = zeros(UInt8, IB.gemm_workspace_size(T, W, 8, 40, p.bysize))
        @test warmed_bytes(IB.gemm!, 'N', 'N', T(0.7), A, B, T(0.5), C, p.unpacked) == 0
        @test warmed_bytes(IB.gemm!, 'N', 'N', T(0.7), A, B, T(0.5), C, ws, p.bysize) == 0
    end
end

@testitem "gemm!: the pass of 8 columns for outputs of few rows, both real types, views and flags" tags = [
    :sweep, :products,
] setup = [TestUtils, FewRowsCases] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2812)
    tools = (; test_randn, nan_filled, blocked_reference, op_matrix)
    for T in (Float32, Float64)
        W = 64 ÷ sizeof(T)
        p = IB.gemm_profile(T, :avx512)
        check_few_rows(rng, T, p.unpacked, p.bysize, 0:(3W + 2), 0:17,
                       (0, 1, 2, 7, 255, 256, 257, 600), (('N', 'N'),), 2, tools)
        # A transposed operand keeps its route.
        check_few_rows(rng, T, p.unpacked, p.bysize, (1, W, 3W), (7, 8, 9), (7, 257),
                       (('N', 'T'), ('T', 'N'), ('T', 'T')), 2, tools)
    end
end
