# Tests of `gemm!` with `BySize`, the default algorithm: the same bits with and
# without a workspace, below and above the thresholds, for every pair of flags,
# those of the reference kernel on blocks of `kc` steps; the choice of the
# packed driver by shape; the workspace size and its errors; the parameter
# checks, depth and allocation.

@testitem "gemm!: BySize gives the same bits with and without a workspace" tags = [:products] setup = [
    TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(130)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        default = IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;])
        @test default isa IB.BySize
        # Small thresholds and blocks, so that small shapes take each driver.
        small = IB.BySize(IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(12, 9, 10),
                          IB.PackThreshold(6, 3, 3, 100), IB.PackThreshold(4, 2, 2, 0),
                          IB.PackThreshold(6, 4, 1, 0))
        shapes = ((7, 6, 5), (3, 20, 20), (20, 3, 20), (20, 20, 2), (25, 22, 31),
                  (70, 65, 300), (64, 16, 600))
        neon = IB.gemm_profile(T, :neon).bysize
        for alg in (default, small, neon), (m, n, k) in shapes, ta in ('N', 'T', 'C'),
            tb in ('N', 'T', 'C')

            α, β = ((R(0.7), zero(R)), (T(0.3), one(R)), (R(-1.2), T(0.4)))[rand(rng, 1:3)]
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            expected = blocked_reference(ta, tb, α, A, B, β, copy(C0), alg.packed.kc)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg), expected)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, alg), expected)
            # A larger workspace changes nothing.
            big = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), big, alg), expected)
            # Up to kc steps, the bits of the reference kernel.
            k <= alg.packed.kc && @test bits_equal(expected,
                                                   IB.gemm!(ta, tb, α, A, B, β, copy(C0),
                                                            IB.Reference()))
        end
    end
end

@testitem "gemm!: BySize copies a small transposed A" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(131)
    # A product with op(A) transposed, B stored and a wide C copies op(A),
    # conjugated for 'C', by blocks transposed in registers into a workspace
    # that holds it, and runs the unpacked driver of op(A) = A on it: the
    # bits are those of both drivers of op(A) transposed. The shapes cross
    # the blocks of the copy, the rows of a vector and the limits of the rule.
    for T in (Float32, Float64, ComplexF32, ComplexF64), profile in (:default, :avx512)
        alg = profile === :default ? IB.default_gemm(T) : IB.gemm_profile(T, profile).bysize
        P = 64 ÷ sizeof(T)
        V = 64 ÷ sizeof(real(T))
        for m in unique([V - 1, V, V + 1, P + 3, 2V + 1, 33]), n in (4m - 1, 4m, 128, 131),
            k in (1, P - 1, P, P + 1, 2P + 3), ta in ('T', 'C')

            A, B = test_randn(rng, T, k, m), test_randn(rng, T, k, n)
            C = nan_filled(T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
            fa = ta == 'T' ? IB.Trans() : IB.ConjTrans()
            copied = IB.copies_a(alg, IB.layout(A, B, C), fa, IB.NoTrans(), A, m, n, k, ws)
            @test copied == (((n >= 128 && n >= 4m) || IB.packs(alg.a_copy, m, n, k)) &&
                             m >= V && !IB.packs(alg.a_columns, m, n, k))
            got = IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), ws, alg)
            pws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), pws,
                                           alg.packed))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C),
                                           alg.unpacked))
            # The least workspace that the call accepts, which need not hold
            # the copy.
            least = zeros(UInt8, IB.gemm_minimum_workspace(T, m, n, k, alg))
            @test bits_equal(got, IB.gemm!(ta, 'N', T(0.7), A, B, zero(T), copy(C), least, alg))
            length(least) > 0 && @test_throws ArgumentError IB.gemm!(
                ta, 'N', T(0.7), A, B, zero(T), copy(C), zeros(UInt8, length(least) - 1), alg)
        end
    end
end

@testsetup module CopyThresholdCases
using InnerBLAS, Test
const IB = InnerBLAS
export check_a_copy
# The checks of `gemm!` with `op(A)` transposed for the algorithm `plain` of
# element type `T` with a threshold `a_copy` around which the shapes lie:
# the bits of `plain`, of the reference kernel on the blocks of `kc` steps
# and, with `explicit`, of both drivers of the algorithm alone; the query,
# the least workspace, the route with a shorter workspace, views and
# allocation. With `default_tiles` the shapes also reach the blocks of
# steps and the limit of the copy, and `op(B)` takes every flag. `tools`
# holds `test_randn`, `nan_filled` and `blocked_reference` of the test
# utilities and `measured_bytes` and `written_bytes` of the block rules.
# The arguments are not specialized, so that an item compiles the kernels
# and not one copy of the checks per type.
function check_a_copy(rng, @nospecialize(T), @nospecialize(plain), default_tiles::Bool,
                      explicit::Bool, tools)
    (; test_randn, nan_filled, blocked_reference, measured_bytes, written_bytes) = tools
    R = real(T)
    V = 64 ÷ sizeof(R)
    r = V + 4
    alg = IB.with_fields(plain; a_copy=IB.PackThreshold(r, r + 1, 3, 0))
    kc = plain.packed.kc
    limit = IB.GEMM_COPY_A_BYTES ÷ sizeof(T)
    # A dimension of any integer type gives a size or an ArgumentError,
    # also one that reaches the rows of the threshold of no product.
    for held in (alg, plain), pos in 1:3, h in (big(2)^200, Int128(2)^100, typemax(UInt64))
        size = try
            IB.gemm_workspace_size(T, ntuple(i -> i == pos ? h : 2r, 3)..., held)
        catch e
            e
        end
        @test size isa Union{Int,ArgumentError}
        # Rows or steps beyond the limit of the copy take no copy.
        pos == 2 || @test IB.copy_a_bytes(held, T, ntuple(i -> i == pos ? h : 2r, 3)...) == 0
    end
    shapes = vec([(m, n, k) for m in (V - 1, r - 1, r, r + 1), n in (r, r + 1, r + 2),
                  k in (2, 3, 4)])
    default_tiles &&
        append!(shapes, [(r, r + 1, k) for k in (kc - 1, kc, kc + 1, 2kc + 3)],
                [(64, 70, limit ÷ 64), (64, 70, limit ÷ 64 + 1), (2r, 140, 9), (r, 4r + 4, 9)])
    # The flags of `op(B)` that do not copy run with the default tiles.
    for (m, n, k) in shapes, ta in ('T', 'C'), tb in ('N', 'T', 'C')
        ((T <: Real && tb == 'C') || (!default_tiles && tb != 'N')) && continue
        A = test_randn(rng, T, k, m)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        α, β = T(0.7), isodd(k) ? zero(T) : T(-0.3)
        C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        bytes = IB.gemm_workspace_size(T, m, n, k, alg)
        base = IB.gemm_workspace_size(T, m, n, k, plain)
        least = IB.gemm_minimum_workspace(T, m, n, k, alg)
        @test least == IB.gemm_minimum_workspace(T, m, n, k, plain) <= base
        fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
        lay = IB.layout(A, B, C0)
        wide = n >= 128 && n >= 4m
        reaches = m >= r && n >= r + 1 && k >= 3
        fits = m * k * sizeof(T) <= IB.GEMM_COPY_A_BYTES
        shape = m >= V && (wide || reaches) && fits && !IB.packs(plain.a_columns, m, n, k)
        # The query covers the copy, whatever the flags; the least
        # workspace does not change.
        @test IB.copy_a_bytes(alg, T, m, n, k) == (shape ? m * k * sizeof(T) + 63 : 0)
        @test bytes == max(base, IB.copy_a_bytes(alg, T, m, n, k))
        @test bytes <= IB.gemm_workspace_size(T, alg)
        ws = fill(0xa5, bytes)
        copied = IB.copies_a(alg, lay, fa, fb, A, m, n, k, ws)
        @test copied == (shape && tb == 'N')
        @test IB.copies_a(plain, lay, fa, fb, A, m, n, k, ws) ==
              (copied && wide)
        call = (ws, a) -> IB.gemm!(ta, tb, α, A, B, β, copy(C0), ws, a)
        got = call(ws, alg)
        copied && @test written_bytes(call, bytes, alg) > 0
        @test isequal(got, call(fill(0x5a, base), plain))
        @test isequal(got, IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg))
        # With `explicit`, the drivers of the algorithm alone; an unpacked
        # algorithm runs one block of all the steps.
        explicit && k <= kc &&
            @test isequal(got, IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg.unpacked))
        explicit &&
            @test isequal(got, call(zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg.packed)),
                                    alg.packed))
        @test isequal(got, blocked_reference(ta, tb, α, A, B, β, copy(C0), kc))
        # A workspace below the copy keeps the route of the algorithm
        # without the threshold, down to the least workspace.
        if copied
            short = fill(0xa5, IB.copy_a_bytes(alg, T, m, n, k) - 1)
            @test !IB.copies_a(alg, lay, fa, fb, A, m, n, k, short)
            length(short) >= least && @test isequal(got, call(short, alg))
        end
        @test isequal(got, call(fill(0xa5, least), alg))
        least > 0 && @test_throws ArgumentError call(zeros(UInt8, least - 1), alg)
    end

    # Views with unit-stride columns copy; an `A` with a row step takes
    # the route without the copy. The elements around the output stay.
    m, n, k = r + 2, r + 5, 7
    bytes = IB.gemm_workspace_size(T, m, n, k, alg)
    inside = view(test_randn(rng, T, k + 3, m + 2), 2:(k + 1), 2:(m + 1))
    stepped = view(test_randn(rng, T, 2k, m), 1:2:(2k), :)
    B = test_randn(rng, T, k, n)
    for (A, copies) in ((inside, true), (stepped, false)), ta in ('T', 'C')
        O = test_randn(rng, T, m + 2, n + 3)
        C = view(O, 2:(m + 1), 3:(n + 2))
        @test IB.copies_a(alg, IB.layout(A, B, C), IB.op_flag(ta, T), IB.NoTrans(), A, m, n,
                          k, zeros(UInt8, bytes)) == copies
        expected = IB.gemm!(ta, 'N', T(0.7), A, B, T(0.5), copy(C), plain)
        kept = copy(O)
        IB.gemm!(ta, 'N', T(0.7), A, B, T(0.5), C, fill(0xa5, bytes), alg)
        kept[2:(m + 1), 3:(n + 2)] .= expected
        @test isequal(O, kept)
    end

    # No allocation with a workspace that holds the copy.
    A, C = test_randn(rng, T, k, m), test_randn(rng, T, m, n)
    ws = zeros(UInt8, bytes)
    @test IB.copies_a(alg, IB.layout(A, B, C), IB.Trans(), IB.NoTrans(), A, m, n, k, ws)
    @test measured_bytes(IB.gemm!, 'T', 'N', T(0.7), A, B, T(0.5), C, ws, alg) == 0
    @test measured_bytes(IB.gemm!, 'C', 'N', T(0.7), A, B, T(0.5), C, ws, alg) == 0
    return nothing
end
end

@testitem "gemm!: BySize copies a transposed A from the threshold a_copy" tags = [
    :products, :allocation,
] setup = [TestUtils, BlockRuleCases, CopyThresholdCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2514)
    never = IB.PackThreshold(typemax(Int), 0, 0, 0)
    @test IB.GEMM_NO_COPY === never

    # The positional forms and the keyword form without the keyword hold a
    # threshold that no product reaches; the keyword sets it, and the copies
    # with other fields keep it.
    U, P = IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(24, 9, 20)
    z = IB.PackThreshold(0, 0, 0, 0)
    s = IB.TrsmThreshold(z)
    forms = (IB.BySize(U, P, z, z, z), IB.BySize(U, P, z, z, z, s, s),
             IB.BySize(U, P, z, z, z, s, s, z, z), IB.BySize(U, P, z, z, z, s, s, z, z, z),
             IB.BySize(U, P, z, z, z, s, s, z, z, z, IB.GEMM_NO_STRIDES),
             IB.BySize(U, P; a_columns=z, a_rows=z, both=z))
    @test all(alg -> alg.a_copy === never, forms)
    @test !IB.packs(never, typemax(Int) - 1, typemax(Int), typemax(Int))
    full = forms[5]
    fields = ntuple(i -> getfield(full, i), 11)
    t = IB.PackThreshold(9, 10, 3, 0)
    c = IB.BySize(U, P; a_columns=z, a_rows=z, both=z, trsm=s, trsm_transposed=s, a_copy=t)
    @test c.a_copy === t && typeof(c) === typeof(full)
    @test IB.BySize(fields...; a_copy=t) === typeof(full)(fields...; a_copy=t) === c
    @test_throws TypeError IB.BySize(fields...; a_copy=3)
    @test Core.eval(@__MODULE__, Meta.parse(repr(c))) === c
    @test !occursin("a_copy", repr(full))
    @test occursin("a_copy = InnerBLAS.PackThreshold(9, 10, 3, 0)",
                   sprint(show, MIME"text/plain"(), c))
    @test IB.with_fields(c) === c && IB.with_fields(c; a_copy=never) === full
    @test IB.with_trsm(c, (IB.TrsmThreshold(t), s)).a_copy === t
    @test IB.with_drivers(c, IB.Unpacked{4,1,3,1}(), IB.Packed{4,1,3,1}(8, 9, 6)).a_copy === t
    both_fields = IB.with_fields(c; triangle_orders=3:9)
    @test (both_fields.a_copy, both_fields.triangle_orders) === (t, 3:9)
    @test Core.eval(@__MODULE__, Meta.parse(repr(both_fields))) === both_fields
    # No algorithm of the package holds such a threshold.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test IB.default_gemm(T).a_copy === never
        trsm = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test trsm.left.a_copy === never && trsm.right.a_copy === never
        for file in (:avx2, :avx512, :neon), p in (IB.gemm_profile(T, file),)
            @test p.bysize.a_copy === never
            @test p.trsm.left.a_copy === never && p.trsm.right.a_copy === never
        end
    end

    # A product with op(A) transposed and a stored B that reaches the
    # threshold copies op(A) into a workspace that holds it, as the wide
    # products do: the bits are those of the algorithm without the
    # threshold and of the reference kernel on the blocks of kc steps, and
    # for one real and one complex type of both drivers alone. The rule
    # reads no tile; the default tiles have their drivers in the package
    # image.
    tools = (; test_randn, nan_filled, blocked_reference, measured_bytes, written_bytes)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        check_a_copy(rng, T, IB.default_gemm(T), true, T in (Float64, ComplexF32), tools)
    end

    # Fast with a profile whose `BySize` holds the threshold: with a
    # workspace the call copies, and without one it does from the work at
    # which Fast takes the workspace of the task, which the query sizes;
    # below that work a call without a workspace has no copy. The bits are
    # those of the profile without the threshold.
    for T in (Float64, ComplexF32)
        base = IB.gemm_profile(T, :default)
        bysize = IB.with_fields(base.bysize; a_copy=IB.PackThreshold(20, 20, 20, 0))
        p = IB.GemmProfile(:measured, base.unpacked, base.packed, bysize, base.trsm)
        fast, plain = IB.Fast(p), IB.Fast(base)
        # Below the rows of `a_columns` of both types and not wide, so that
        # only the threshold selects the copy.
        for (m, n, k) in ((20, 22, 26), (23, 120, 100))
            A, B = test_randn(rng, T, k, m), test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, m, n)
            bytes = IB.gemm_workspace_size(T, m, n, k, fast)
            @test IB.copy_a_bytes(bysize, T, m, n, k) == m * k * sizeof(T) + 63
            @test bytes == IB.gemm_workspace_size(T, m, n, k, bysize) >=
                  m * k * sizeof(T) + 63
            for ta in ('T', 'C')
                call = (ws, a) -> IB.gemm!(ta, 'N', T(0.7), A, B, T(0.5), copy(C0), ws, a)
                got = call(zeros(UInt8, bytes), fast)
                @test written_bytes(call, bytes, fast) > 0
                @test isequal(got, call(zeros(UInt8, bytes), plain))
                @test isequal(got, IB.gemm!(ta, 'N', T(0.7), A, B, T(0.5), copy(C0), plain))
                @test isequal(got, IB.gemm!(ta, 'N', T(0.7), A, B, T(0.5), copy(C0), fast))
            end
            C = copy(C0)
            ws = zeros(UInt8, bytes)
            @test measured_bytes(IB.gemm!, 'T', 'N', T(0.7), A, B, T(0.5), C, ws, fast) == 0
            @test measured_bytes(IB.gemm!, 'T', 'N', T(0.7), A, B, T(0.5), C, fast) == 0
            # The workspace of the task holds the copy after a call without
            # a workspace from the work of `TASK_WORKSPACE_WORK`.
            task = IB.task_workspace(0)
            fill!(task, 0xa5)
            IB.gemm!('T', 'N', T(0.7), A, B, T(0.5), C, fast)
            borrows = m * n * k >= IB.TASK_WORKSPACE_WORK
            @test any(!=(0xa5), task) == borrows
            borrows && @test length(task) >= bytes
        end
    end
end

@testitem "gemm!: a copied transposed A stays live while the driver reads B" tags = [:products] begin
    const IB = InnerBLAS
    # The driver takes the address of B after the copy of op(A) and before
    # reading the first tile. The probe holds only a weak reference to ws.
    struct CollectingMatrix <: AbstractMatrix{Float64}
        data::Matrix{Float64}
        owner::WeakRef
        checked::Base.RefValue{Bool}
    end
    Base.size(B::CollectingMatrix) = size(B.data)
    Base.strides(B::CollectingMatrix) = strides(B.data)
    Base.getindex(B::CollectingMatrix, i::Int, j::Int) = B.data[i, j]
    IB.layout(::CollectingMatrix) = IB.UnitStride()
    function IB.first_address(B::CollectingMatrix)
        GC.gc()
        B.owner.value === nothing && error("the copy of op(A) lost its workspace")
        B.checked[] = true
        return pointer(B.data)
    end

    function copied_product(A, B, C, alg, checked)
        m, n, k = size(C, 1), size(C, 2), size(A, 1)
        ws = zeros(UInt8, IB.gemm_workspace_size(Float64, m, n, k, alg))
        probe = CollectingMatrix(B, WeakRef(ws), checked)
        return IB.gemm!('T', 'N', 1.0, A, probe, 0.0, C, ws, alg)
    end
    m, n, k = 20, 22, 26
    alg = IB.with_fields(IB.default_gemm(Float64); a_copy=IB.PackThreshold(m, n, k, 0))
    @test IB.copy_a_bytes(alg, Float64, m, n, k) == m * k * sizeof(Float64) + 63
    A = [Float64(i + 2j) for i in 1:k, j in 1:m]
    B = [Float64(i - j) for i in 1:k, j in 1:n]
    checked = Ref(false)
    expected = IB.gemm!('T', 'N', 1.0, A, B, 0.0, zeros(m, n), IB.Reference())
    @test copied_product(A, B, fill(NaN, m, n), alg, checked) == expected
    @test checked[]
end

@testitem "gemm!: BySize copies a transposed A from the threshold a_copy, :avx512 tiles" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, BlockRuleCases, CopyThresholdCases] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2517)
    tools = (; test_randn, nan_filled, blocked_reference, measured_bytes, written_bytes)
    # The tiles of `:avx512` for one real and one complex type, with a
    # stored `B` and shapes around the threshold.
    for T in (Float64, ComplexF32)
        check_a_copy(rng, T, IB.gemm_profile(T, :avx512).bysize, false, true, tools)
    end
end

@testitem "gemm3!: the threshold a_copy of BySize enters the workspace that the call requires" tags = [
    :products,
] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2516)
    # `gemm3!` sizes its products by `gemm_workspace_size` with their
    # dimensions and requires the bytes of its own query. With a threshold
    # that every product reaches, the query grows by the copy, a workspace
    # of the query gives the bits of the algorithm without the threshold,
    # and a workspace of the query of that algorithm is rejected.
    for T in (Float64, ComplexF32)
        plain = IB.default_gemm(T)
        alg = IB.with_fields(plain; a_copy=IB.PackThreshold(0, 0, 0, 0))
        m, p, q, n = 24, 20, 22, 26
        V, A, U = test_randn(rng, T, p, m), test_randn(rng, T, p, q), test_randn(rng, T, q, n)
        C0 = test_randn(rng, T, m, n)
        tv = T <: Complex ? 'C' : 'T'
        for order in ('L', 'R')
            bytes = IB.gemm3_workspace_size(T, order, m, p, q, n, alg)
            base = IB.gemm3_workspace_size(T, order, m, p, q, n, plain)
            @test bytes > base
            call = (ws, a) -> IB.gemm3!(order, tv, 'N', T(0.7), V, A, U, T(0.5), copy(C0), ws, a)
            @test isequal(call(zeros(UInt8, bytes), alg), call(zeros(UInt8, base), plain))
            @test_throws ArgumentError call(zeros(UInt8, base), alg)
            @test_throws ArgumentError call(zeros(UInt8, bytes - 1), alg)
        end
    end
end

@testitem "gemm!: BySize chooses the packed driver by shape" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    rng = StableRNG(131)
    const IB = InnerBLAS
    alg = IB.BySize(IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(192, 256, 2048),
                    IB.PackThreshold(64, 16, 16, 64^3), IB.PackThreshold(16, 4, 8, 0),
                    IB.PackThreshold(32, 8, 2, 0))
    N, T, C = IB.NoTrans(), IB.Trans(), IB.ConjTrans()
    # The work test compares exact products: the decision of
    # k >= cld(cld(work, rows), cols) on random and edge values, with work
    # and dimensions near typemax(Int).
    division(t, r, c, k) = r >= t.rows && c >= t.cols && k >= t.k &&
                           (t.work == 0 || (r > 0 && c > 0 && k >= cld(cld(t.work, r), c)))
    edges = (0, 1, 2, 3, 63, 64, 65, typemax(Int) ÷ 2, typemax(Int) - 1, typemax(Int))
    for _ in 1:20_000
        t = IB.PackThreshold(rand(rng, 0:8), rand(rng, 0:8), rand(rng, 0:8),
                             rand(rng, (rand(rng, edges), rand(rng, 0:10^7))))
        r, c, k = (rand(rng, (rand(rng, edges), rand(rng, 0:300))) for _ in 1:3)
        @test IB.packs(t, r, c, k) == division(t, r, c, k)
    end
    t0 = IB.PackThreshold(0, 0, 0, typemax(Int))
    @test IB.packs(t0, typemax(Int), 1, 1) && !IB.packs(t0, typemax(Int) ÷ 2, 1, 1)
    @test IB.packs(t0, typemax(Int) ÷ 2, 2, 2) && !IB.packs(t0, 3, 5, 7)
    # Other integer types, beyond Int, take the divisions.
    for d in (Int128(2)^100, big(2)^200, typemax(UInt64)),
        t in (t0, IB.PackThreshold(1, 1, 1, 64^3))

        @test IB.packs(t, d, 1, 1) == division(t, d, 1, 1)
        @test IB.packs(t, 1, 1, d) == division(t, 1, 1, d)
        @test IB.packs(t, 2, d, 3) == division(t, 2, d, 3)
    end
    # A by columns: m rows, n columns, and enough work.
    @test IB.packs(alg, N, N, 64, 64, 64) && IB.packs(alg, N, T, 512, 16, 512)
    @test !IB.packs(alg, N, N, 63, 512, 512) && !IB.packs(alg, N, C, 512, 15, 512)
    @test !IB.packs(alg, N, N, 512, 512, 15)
    @test !IB.packs(alg, N, N, 64, 16, 64) && IB.packs(alg, N, N, 64, 16, 256)
    # A by rows, with op(B) = B: its own threshold.
    @test IB.packs(alg, T, N, 16, 4, 8) && IB.packs(alg, C, N, 16, 4, 8)
    @test !IB.packs(alg, T, N, 15, 512, 512) && !IB.packs(alg, T, N, 512, 3, 512)
    @test !IB.packs(alg, T, N, 512, 512, 7)
    # Both transposed: the rows are those of transpose(C), n.
    @test IB.packs(alg, T, T, 8, 32, 2) && IB.packs(alg, C, C, 8, 32, 2)
    @test !IB.packs(alg, T, C, 32, 8, 512) && !IB.packs(alg, C, T, 7, 512, 512)
    @test !IB.packs(alg, T, T, 512, 512, 1)
    # The defaults: the thresholds of the type in GEMM_THRESHOLDS, the same for
    # every register file without measured thresholds.
    for T in (Float64, Float32, ComplexF64, ComplexF32)
        d = IB.default_algorithm(IB.gemm!, zeros(T, 1, 1), zeros(T, 1, 1), zeros(T, 1, 1))
        g = IB.type_entry(IB.GEMM_THRESHOLDS.default, T)
        @test (d.a_columns, d.a_rows, d.both, d.rank_k, d.rank_k_transposed,
               d.rank_k_small, d.strides) == values(g)
        # The default is a constant built at load time, equal to a new build.
        @test d === IB.default_gemm(T) === IB.build_default_gemm(T)
        @test IB.GEMM_THRESHOLDS.avx2 === IB.GEMM_THRESHOLDS.default
        @test keys(IB.GEMM_THRESHOLDS) ⊇ keys(IB.GEMM_TILES)
    end
    # The M1 profile avoids packing these small row products, but retains it
    # for large products where packing pays beyond the threshold search range.
    neon64 = IB.gemm_profile(Float64, :neon).bysize
    neon32 = IB.gemm_profile(Float32, :neon).bysize
    neonc32 = IB.gemm_profile(ComplexF32, :neon).bysize
    @test !IB.packs(neon64, IB.Trans(), IB.NoTrans(), 12, 8, 96)
    @test !IB.packs(neon32, IB.Trans(), IB.NoTrans(), 6, 12, 24)
    @test IB.packs(neonc32, IB.NoTrans(), IB.NoTrans(), 1024, 1024, 1024)
    @test !IB.rank_k_packs(neon32, IB.Trans(), 63, 4096)
    @test !IB.rank_k_packs(neon32, IB.Trans(), 64, 215)
    @test IB.rank_k_packs(neon32, IB.Trans(), 64, 216)
    @test IB.rank_k_packs(neon32, IB.Trans(), 96, 96)
    @test IB.syrk_workspace_size(Float32, 63, 4096, neon32) == 0
    A = randn(rng, Float32, 96, 96)
    initial = fill(Float32(NaN), 96, 96)
    expected = IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), IB.Reference())
    workspace = zeros(UInt8, IB.syrk_workspace_size(Float32, 96, 96, neon32))
    @test !isempty(workspace)
    @test bits_equal(IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), workspace, neon32), expected)
    @test bits_equal(IB.syrk!('U', 'T', 1f0, A, 0f0, copy(initial), neon32), expected)
    @test IB.rank_k_packs(neon32, IB.NoTrans(), 1024, 1024)
    @test IB.rank_k_packs(neonc32, IB.NoTrans(), 1024, 1024)
    # The workspace covers the products that pack with some pair of flags.
    @test IB.gemm_workspace_size(Float64, 16, 512, 512, alg) ==
          IB.gemm_workspace_size(Float64, 16, 512, 512, alg.packed)
    @test IB.gemm_workspace_size(Float64, 15, 7, 512, alg) == 0
    # Fast with the default profile takes the size of the packed default;
    # unprofiled Fast on x86-64 covers its wide tile too (`PLAIN_WIDE_TILE`).
    dflt = IB.Fast(IB.gemm_profile(Float64, :default))
    @test IB.gemm_workspace_size(Float64, 100, 100, 100, dflt) ==
          IB.gemm_workspace_size(Float64, 100, 100, 100,
                                 IB.default_algorithm(IB.gemm!, zeros(1, 1), zeros(1, 1),
                                                      zeros(1, 1)).packed)
    @test IB.gemm_workspace_size(Float64, 100, 100, 100, IB.Fast()) >=
          IB.gemm_workspace_size(Float64, 100, 100, 100, dflt)
    @test (IB.gemm_workspace_size(Float64, 100, 100, 100, IB.Fast()) ==
           IB.gemm_workspace_size(Float64, 100, 100, 100, dflt)) == (Sys.ARCH !== :x86_64)
    @test IB.gemm_workspace_size(BigFloat, 100, 100, 100) == 0
    # A short workspace raises an error for a product that packs, before
    # anything is written; no workspace runs the unpacked driver.
    A, B, C0 = test_randn(rng, Float64, 80, 70), test_randn(rng, Float64, 70, 90),
                test_randn(rng, Float64, 80, 90)
    bytes = IB.gemm_workspace_size(Float64, 80, 90, 70, dflt)
    @test 0 < bytes <= IB.gemm_workspace_size(Float64, 80, 90, 70, IB.Fast())
    for alg in (IB.Fast(), dflt)
        Cw = copy(C0)
        @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, A, B, 0.5, Cw,
                                            zeros(UInt8, bytes - 1), alg)
        @test Cw == C0
    end
    @test bits_equal(IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0), IB.Fast()),
                     IB.gemm!('N', 'N', 1.0, A, B, 0.5, copy(C0), zeros(UInt8, bytes),
                              IB.Fast()))
end

@testitem "gemm!: BySize parameters, depth and allocation" tags = [:products, :allocation] setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(16, 10, 12)
    for t in ((-1, 0, 0, 0), (0, -1, 0, 0), (0, 0, -1, 0), (0, 0, 0, -1),
              (typemax(UInt), 0, 0, 0))
        @test_throws ArgumentError IB.PackThreshold(t...)
    end
    one = IB.PackThreshold(1, 1, 1, 1)
    @test_throws ArgumentError IB.dot(zeros(3), zeros(3), IB.BySize(U, P, one, one, one))
    alg = IB.BySize(U, P, one, one, one)
    for (m, n, k) in ((3, 2, 0), (3, 2, 5), (3, 2, 25))
        @test IB.rounding_depth(IB.gemm!, alg, ComplexF64, m, n, k) ==
              IB.rounding_depth(IB.gemm!, P, ComplexF64, m, n, k)
        @test IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, m, n, k) ==
              IB.underflow_weight(IB.gemm!, P, Float64, -0.5, m, n, k)
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, Ws = Matrix{T}, Vector{UInt8}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(IB.gemm!, T, Transpose{T,M}, M, T, M, Ws))
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), M, M, real(T), Ms, Ws))
    end
end

@testitem "gemm!: BySize packs blocks of a parent by their strides with the same bits" tags = [:products, :allocation] setup = [
    TestUtils] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(20261108)
    @test_throws ArgumentError IB.StrideThreshold(0, IB.PackThreshold(0, 0, 0, 0))
    never = IB.GEMM_NO_STRIDES.nn
    @test never.unaligned == never.aliased == IB.PackThreshold(typemax(Int), 0, 0, 0)
    @test IB.StrideThreshold(1, never.aliased).unaligned == never.unaligned
    # Every stride threshold of the tables needs 16 rows and columns: outputs
    # of a few rows or columns run slower packed.
    for file in keys(IB.GEMM_THRESHOLDS), T in (Float32, Float64, ComplexF32, ComplexF64),
        s in IB.gemm_thresholds(T, file).strides, p in (s.aliased, s.unaligned)

        @test p === never.aliased || (p.rows >= 16 && p.cols >= 16)
    end
    U, P = IB.Unpacked{8,1,6,1}(), IB.Packed{8,1,6,1}(192, 256, 2048)
    t = IB.PackThreshold(0, 0, 0, typemax(Int))
    @test IB.BySize(U, P, t, t, t).strides === IB.GEMM_NO_STRIDES
    @test IB.BySize(U, P; a_columns=t, a_rows=t, both=t).strides === IB.GEMM_NO_STRIDES
    stride_alg = IB.BySize(U, P; a_columns=t, a_rows=t, both=t,
                           strides=IB.GEMM_THRESHOLDS.default.Float64.strides)
    @test stride_alg.strides === IB.GEMM_THRESHOLDS.default.Float64.strides
    # The parent of `rows` rows, its blocks of rows and columns, and the flags
    # of the threshold that each pair of flags takes.
    block(P, rows, cols, offset) = view(P, 1:rows, (offset + 1):(offset + cols))
    flags(T) = T <: Complex ? (('N', 'N'), ('N', 'T'), ('N', 'C'), ('T', 'N'), ('T', 'T'),
                               ('C', 'C')) : (('N', 'N'), ('N', 'T'), ('T', 'N'), ('T', 'T'))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        d = IB.default_algorithm(IB.gemm!, T)
        @test d.strides === IB.gemm_thresholds(T, :default).strides
        @test IB.gemm_profile(T, :default).bysize.strides === d.strides
        @test IB.gemm_profile(T, :avx512).bysize.strides === IB.GEMM_NO_STRIDES
        W = 64 ÷ sizeof(R)
        shapes = ((0, 5, 4), (5, 0, 4), (5, 4, 0), (1, 1, 1), (W - 1, 7, 5),
                  (3W + 1, 19, 13), (48, 48, 48), (64, 64, 64), (24, 64, 96), (64, 24, 300))
        reached = 0
        for (m, n, k) in shapes, (ta, tb) in flags(T)
            ra, ca = ta == 'N' ? (m, k) : (k, m)
            rb, cb = tb == 'N' ? (k, n) : (n, k)
            rows = max(ra, rb, m, 1)
            # Dense, odd, 4 KiB and 32 KiB between columns.
            for ld in unique((rows, rows + 1, max(rows, 4096 ÷ sizeof(T)),
                              max(rows, 32768 ÷ sizeof(T))))
                ld * sizeof(T) * (ca + cb) > 2^24 && continue
                PA = test_randn(rng, T, ld, ca + cb)
                A, B = block(PA, ra, ca, 0), block(PA, rb, cb, ca)
                α, β = ((R(0.7), zero(R)), (T(0.3), R(0.5)))[rand(rng, 1:2)]
                PC = iszero(β) ? nan_filled(T, ld, max(n, 1)) : test_randn(rng, T, ld, max(n, 1))
                Cof(Q) = block(Q, m, n, 0)
                fa, fb = IB.op_flag(ta, T), IB.op_flag(tb, T)
                lay = IB.layout(A, B, Cof(PC))
                big = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, d.packed))
                reaches = IB.reaches_strides(d.strides, lay, fa, fb, A, B, m, n, k)
                reached += reaches && !IB.packs(d, fa, fb, m, n, k)
                # The workspace of the packed blocks is needed; the condition
                # holds for the dense, aligned columns of no shape.
                @test IB.packs_aliased(d, big, lay, fa, fb, A, B, m, n, k) == reaches
                IB.packs(d, fa, fb, m, n, k) ||
                    IB.gemm_minimum_workspace(T, m, n, k, d.packed) == 0 ||
                    @test !IB.packs_aliased(d, UInt8[], lay, fa, fb, A, B, m, n, k)
                expected = blocked_reference(ta, tb, α, A, B, β, collect(Cof(PC)), d.packed.kc)
                # The workspace of the query, which does not see the strides.
                query = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, d))
                for ws in (nothing, query, big)
                    Q = copy(PC)
                    if ws === nothing
                        IB.gemm!(ta, tb, α, A, B, β, Cof(Q))
                    else
                        IB.gemm!(ta, tb, α, A, B, β, Cof(Q), ws, d)
                    end
                    @test bits_equal(collect(Cof(Q)), expected)
                    # Rows of the parent outside C keep their values.
                    @test bits_equal(Q[(m + 1):end, :], PC[(m + 1):end, :])
                end
                k <= d.packed.kc && @test bits_equal(expected,
                                                     IB.gemm!(ta, tb, α, A, B, β,
                                                              collect(Cof(PC)),
                                                              IB.Reference()))
            end
        end
        # Some blocks pack by their strides alone.
        @test reached > 0
        # Real columns 32 KiB apart, but not dense columns of 512 bytes.
        if T <: Real
            for (ld, expected) in ((64, false), (32768 ÷ sizeof(T), true))
                PA = zeros(T, ld, 128)
                A, B = block(PA, 64, 64, 0), block(PA, 64, 64, 64)
                @test IB.reaches_strides(d.strides, IB.layout(A, B), IB.NoTrans(), IB.Trans(),
                                         A, B, 64, 64, 64) == expected
            end
        end
        M = typeof(view(zeros(T, 4, 4), 1:2, 1:2))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Vector{UInt8}))
    end
end
