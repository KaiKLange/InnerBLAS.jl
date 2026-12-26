# Tests of the block rules of `BySize` (`PackedBlocks`): the constructor and
# the fields, the rule as a function of the dimensions, the bits of the
# products that take a rule against the same algorithm without it and against
# the reference kernel, the workspace queries, which a rule leaves unchanged
# except that of a left `trmm!`, allocation, the table of the register files
# and the keywords of the profiles.

@testsetup module BlockRuleCases
using InnerBLAS
const IB = InnerBLAS
export RULE_TILE, RULE_PACKED, block_rules, ruled_bysize, measured_bytes, written_bytes
# A tile of 8 rows by 5 columns with blocks of 9 steps, 24 rows and 20
# columns, so that small products take several blocks of each dimension.
const RULE_TILE = IB.Unpacked{4,2,5,2}()
const RULE_PACKED = IB.Packed{4,2,5,2}(24, 9, 20)
# Rules that apply at every order with the least block of rows and two or
# more blocks of columns, with a block of rows of two micro-panels of Float64
# alone, and in a range of orders with a cap of the columns.
block_rules() = (IB.PackedBlocks(1, 5, 2, 1:typemax(Int)),
                 IB.PackedBlocks(2 * 8 * 9 * 8, 0, 1, 1:typemax(Int)),
                 IB.PackedBlocks(0, 10, 1, 4:30))
# The algorithm that packs every product with a workspace, with the rule `r`
# for every family.
function ruled_bysize(r::IB.PackedBlocks)
    z = IB.PackThreshold(0, 0, 0, 0)
    return IB.BySize(RULE_TILE, RULE_PACKED; a_columns=z, a_rows=z, both=z,
                     triangle_blocks=r, symmetric_blocks=r, left_blocks=r)
end
# The bytes that a warmed call allocates, behind a function barrier.
@noinline function measured_bytes(f::F, args::Vararg{Any,N}) where {F,N}
    f(args...)
    return @allocated f(args...)
end
# The bytes of a workspace of `bytes` bytes that `call(ws, alg)` writes. A
# packed driver writes the blocks that it packs, so a rule that makes the
# blocks smaller shows in this count, while the output does not change.
function written_bytes(call, bytes, alg)
    ws = fill(0xa5, bytes)
    call(ws, alg)
    return count(!=(0xa5), ws)
end
end

@testitem "packed blocks: constructor, fields of BySize and the rule by order" tags = [:products] setup = [
    BlockRuleCases,
] begin
    const IB = InnerBLAS
    none = IB.PackedBlocks()
    @test isbitstype(IB.PackedBlocks)
    @test none === IB.PackedBlocks(0, 0, 1, 1:0)
    r = IB.PackedBlocks(Int32(4096), 0x30, big(2), Int8(3):Int8(9))
    @test (r.a_bytes, r.columns, r.least, r.orders) === (4096, 48, 2, 3:9)
    @test IB.PackedBlocks(0, 7, 1, Base.OneTo(5)).orders === 1:5
    @test Core.eval(@__MODULE__, Meta.parse(repr(r))) === r
    huge = big(2)^70
    for bad in ((-1, 0, 1, 1:0), (0, -1, 1, 1:0), (0, 4, 0, 1:0), (0, 0, 2, 1:9),
                (0, 0, 1, 0:5), (huge, 0, 1, 1:2), (0, huge, 1, 1:2), (0, 4, huge, 1:2),
                (0, 0, 1, big(1):huge), (0, 0, 1, -huge:big(1)))
        @test_throws ArgumentError IB.PackedBlocks(bad...)
    end

    # The positional forms hold no rule; the keywords set the rules.
    U, P = RULE_TILE, RULE_PACKED
    z = IB.PackThreshold(0, 0, 0, 0)
    s = IB.TrsmThreshold(z)
    forms = (IB.BySize(U, P, z, z, z), IB.BySize(U, P, z, z, z, s, s),
             IB.BySize(U, P, z, z, z, s, s, z, z), IB.BySize(U, P, z, z, z, s, s, z, z, z),
             IB.BySize(U, P, z, z, z, s, s, z, z, z, IB.GEMM_NO_STRIDES),
             IB.BySize(U, P; a_columns=z, a_rows=z, both=z))
    for alg in forms, name in fieldnames(IB.BySize)
        fieldtype(IB.BySize, name) === IB.PackedBlocks && @test getfield(alg, name) === none
    end
    # The form with the type parameters written out is the positional form
    # with every threshold, and takes the rules as keywords.
    full = forms[5]
    fields = ntuple(i -> getfield(full, i), 11)
    seven = IB.PackedBlocks(0, 7, 1, 1:9)
    @test typeof(full)(fields...) === full
    @test typeof(full)(fields...; triangle_blocks=seven) ===
          IB.with_fields(full; triangle_blocks=seven)
    @test_throws MethodError typeof(full)(fields[1:10]...)
    @test_throws MethodError IB.BySize{IB.Unpacked{4,1,3,1},typeof(P)}(fields...)
    # No positional form holds a rule, and the type has its two parameters.
    @test all(n -> isempty(methods(IB.BySize, Tuple{Vararg{Any,n}})), 12:15)
    @test length(Base.unwrap_unionall(IB.BySize).parameters) == 2
    a, b = IB.PackedBlocks(2000, 10, 2, 1:40), IB.PackedBlocks(1000, 0, 1, 8:64)
    l = IB.PackedBlocks(0, 384, 1, 1:4096)
    k = IB.BySize(U, P; a_columns=z, a_rows=z, both=z, trsm=s, trsm_transposed=s,
                  triangle_blocks=a, symmetric_blocks=b, left_blocks=l)
    @test (k.triangle_blocks, k.symmetric_blocks, k.left_blocks) === (a, b, l)
    @test typeof(k) === typeof(forms[1])
    @test IB.BySize(U, P, z, z, z, s, s, z, z, z, IB.GEMM_NO_STRIDES; triangle_blocks=a,
                    symmetric_blocks=b, left_blocks=l) === k
    @test Core.eval(@__MODULE__, Meta.parse(repr(k))) === k
    text = sprint(show, MIME"text/plain"(), k)
    @test occursin("triangle_blocks = InnerBLAS.PackedBlocks(2000, 10, 2, 1:40)", text)
    @test occursin("symmetric_blocks = InnerBLAS.PackedBlocks(1000, 0, 1, 8:64)", text)
    @test occursin("left_blocks = InnerBLAS.PackedBlocks(0, 384, 1, 1:4096)", text)

    # The copies with other fields keep the rules.
    @test IB.with_fields(k) === k
    t = IB.TrsmThreshold(IB.PackThreshold(1, 2, 3, 4))
    w = IB.with_trsm(k, (t, s))
    @test (w.trsm, w.trsm_transposed, w.triangle_blocks, w.symmetric_blocks) === (t, s, a, b)
    @test w.left_blocks === l
    U2, P2 = IB.Unpacked{4,1,3,1}(), IB.Packed{4,1,3,1}(8, 9, 6)
    d = IB.with_drivers(k, U2, P2)
    @test (d.unpacked, d.packed, d.triangle_blocks, d.symmetric_blocks) === (U2, P2, a, b)
    @test d.left_blocks === l
    @test (d.a_columns, d.trsm, d.rank_k_small, d.strides) ===
          (k.a_columns, k.trsm, k.rank_k_small, k.strides)
    c = IB.with_fields(k; symmetric_blocks=none, rank_k=IB.PackThreshold(1, 2, 3, 4))
    @test (c.triangle_blocks, c.symmetric_blocks, c.left_blocks, c.rank_k) ===
          (a, none, l, IB.PackThreshold(1, 2, 3, 4))
    @test_throws MethodError IB.with_fields(k; blocks=a)

    # The rule as a function: the tile has 8 rows and 5 columns, and a
    # micro-panel of 9 steps of Float64 holds 576 bytes.
    p = IB.Packed{4,2,5,2}(40, 9, 60)
    @test IB.reblocked(p, 8, 7, 5) === IB.Packed{4,2,5,2}(8, 7, 5)
    @test IB.block_packed(p, none, Float64, 30, 30, 30) === p
    rows(bytes, T) = IB.block_packed(p, IB.PackedBlocks(bytes, 0, 1, 1:99), T, 30, 30, 30)
    @test rows(1300, Float64) === IB.Packed{4,2,5,2}(16, 9, 60)
    @test rows(1151, Float64) === rows(1, Float64) === IB.Packed{4,2,5,2}(8, 9, 60)
    @test rows(1300, Float32) === IB.Packed{4,2,5,2}(32, 9, 60)
    @test rows(1300, ComplexF64) === IB.Packed{4,2,5,2}(8, 9, 60)
    @test rows(10^9, Float64) === p
    cols(r, n, lo=n, hi=n) = IB.block_packed(p, r, Float64, n, lo, hi).nc
    two = IB.PackedBlocks(0, 12, 2, 6:50)
    @test cols(two, 30) == 10          # three blocks of ten columns
    @test cols(two, 12) == 10          # two blocks of six, in whole tiles
    @test cols(two, 7) == 5
    @test cols(two, 50) == 10
    @test cols(two, 30, 5, 30) == cols(two, 51, 51, 51) == cols(two, 30, 6, 51) == 60
    @test cols(two, 30, 6, 50) == 10
    cap = IB.PackedBlocks(0, 12, 1, 1:10^6)
    @test cols(cap, 12) == 15          # one block
    @test cols(cap, 13) == 10          # two blocks of seven, in whole tiles
    @test cols(IB.PackedBlocks(0, 1000, 1, 1:10^6), 500) == 60
    # A block is a whole number of tiles of 5 columns: an equal share of 7
    # columns takes 10, more than `columns`, and 20 columns then take two
    # blocks where the rule states three.
    odd = IB.PackedBlocks(0, 7, 1, 1:10^6)
    @test cols(odd, 7) == cols(odd, 20) == cols(odd, 21) == 10
    @test cols(IB.PackedBlocks(0, 7, 3, 1:10^6), 8) == 5
    # Values near `typemax(Int)` do not overflow.
    top = typemax(Int)
    for r in (IB.PackedBlocks(0, top, 1, 1:top), IB.PackedBlocks(top, top - 1, 1, 1:top))
        @test IB.block_packed(p, r, Float64, top, 1, top) === p
    end
    @test IB.block_packed(p, IB.PackedBlocks(0, 7, 1, 1:top), Float64, top, 1, top).nc == 10
    wide = IB.Packed{4,2,5,2}(40, 9, top)
    @test IB.block_packed(wide, IB.PackedBlocks(0, top - 1, 1, 1:top), Float64, top - 1, 1,
                          top) === wide
    @test IB.block_packed(wide, IB.PackedBlocks(0, top - 9, 1, 1:top), Float64, top - 9, 1,
                          top).nc == top - 7
    for r in (two, cap, block_rules()...), n in 1:130, T in (Float32, ComplexF64)
        q = IB.block_packed(p, r, T, n, n, n)
        @test typeof(q) === typeof(p) && q.kc == p.kc
        @test 1 <= q.mc <= p.mc && 1 <= q.nc <= p.nc
        @test q.mc % 8 == 0 && q.nc % 5 == 0
        n in r.orders || @test q === p
        if n in r.orders && r.columns > 0
            blocks = max(r.least, cld(n, r.columns))
            @test q.nc == min(p.nc, 5 * cld(cld(n, blocks), 5))
            @test cld(n, q.nc) <= blocks
        end
    end
    # An explicit packed algorithm has no rule, and the selection of a
    # `BySize` applies the rule of the family to its dimensions.
    alg = ruled_bysize(two)
    @test IB.rank_k_packed(alg, Float64, 30, 30) === IB.Packed{4,2,5,2}(24, 9, 10)
    @test IB.rank_k_packed(alg, Float64, 30, 5) === RULE_PACKED    # few steps
    @test IB.rank_k_packed(alg, Float64, 30, 400) === IB.Packed{4,2,5,2}(24, 9, 10)
    @test IB.rank_k_packed(alg, Float64, 51, 51) === RULE_PACKED
    A = zeros(2, 2)
    @test IB.symm_blocks(alg, A, A, A, Float64, 30, 40) === IB.Packed{4,2,5,2}(24, 9, 10)
    @test IB.symm_blocks(alg, A, A, A, Float64, 5, 40) === RULE_PACKED
    @test IB.symm_blocks(alg, A, A, A, Float64, 30, 51) === RULE_PACKED
    @test IB.symm_blocks(RULE_PACKED, A, A, A, Float64, 30, 40) === RULE_PACKED
end

@testitem "packed blocks: syrk!, herk!, gemmt!, syr2k! and her2k! keep the bits and the workspace" tags = [
    :products, :allocation,
] setup = [TestUtils, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2412)
    plain = ruled_bysize(IB.PackedBlocks())
    kc = RULE_PACKED.kc
    shapes = unique(vcat([(n, 5) for n in 0:25], [(n, 19) for n in (7, 8, 11, 24, 25)],
                         [(37, 9), (37, 10), (70, 28), (9, 0)]))
    for T in (Float32, Float64, ComplexF32, ComplexF64), r in block_rules()
        alg = ruled_bysize(r)
        R = real(T)
        for (n, k) in shapes, uplo in ('U', 'L')
            bytes = IB.syrk_workspace_size(T, n, k, alg)
            @test bytes == IB.syrk_workspace_size(T, n, k, plain) ==
                  IB.gemmt_workspace_size(T, n, k, alg)
            ws = fill(0xa5, bytes)
            # The rank-k products: every flag, real scalars and a NaN output.
            for herm in (T <: Real ? (false,) : (false, true)),
                trans in (T <: Real ? ('N', 'T', 'C') : herm ? ('N', 'C') : ('N', 'T'))

                f = herm ? IB.herk! : IB.syrk!
                A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                α, β = R(0.7), isodd(n) ? zero(R) : R(-0.3)
                C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
                C = f(uplo, trans, α, A, β, copy(C0), ws, alg)
                @test isequal(C, f(uplo, trans, α, A, β, copy(C0), fill(0x5a, bytes), plain))
                @test isequal(C, f(uplo, trans, α, A, β, copy(C0), alg))
                k <= kc && @test isequal(C, f(uplo, trans, α, A, β, copy(C0), IB.Reference()))
                bytes > 0 && @test_throws ArgumentError f(uplo, trans, α, A, β, copy(C0),
                                                         zeros(UInt8, bytes - 1), alg)
            end
            # The products of two matrices on the triangle.
            for ta in (T <: Real ? ('N', 'T') : ('N', 'T', 'C')),
                tb in (T <: Real ? ('N', 'T') : ('N', 'T', 'C'))

                A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
                α, β = T(0.7), isodd(n) ? zero(T) : T(-0.3)
                C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
                C = IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), ws, alg)
                @test isequal(C, IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0),
                                           fill(0x5a, bytes), plain))
                k <= kc && @test isequal(C, IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0),
                                                      IB.Reference()))
            end
            # The rank-2k products.
            for herm in (T <: Real ? (false,) : (false, true)),
                trans in (T <: Real ? ('N', 'T') : herm ? ('N', 'C') : ('N', 'T'))

                f = herm ? IB.her2k! : IB.syr2k!
                dims = trans == 'N' ? (n, k) : (k, n)
                A, B = test_randn(rng, T, dims...), test_randn(rng, T, dims...)
                α, β = T(0.7), isodd(n) ? zero(R) : R(-0.3)
                C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
                C = f(uplo, trans, α, A, B, β, copy(C0), ws, alg)
                @test isequal(C, f(uplo, trans, α, A, B, β, copy(C0), fill(0x5a, bytes), plain))
                k <= kc && @test isequal(C, f(uplo, trans, α, A, B, β, copy(C0), IB.Reference()))
            end
        end
        # Strided operands and an output inside a larger matrix.
        n, k = 23, 19
        S = test_randn(rng, T, 2n, 2k)
        A = view(S, 1:2:2n, 1:2:2k)
        O = test_randn(rng, T, n + 2, n + 3)
        C = view(O, 2:(n + 1), 3:(n + 2))
        expected = IB.syrk!('L', 'N', R(0.7), A, R(0.5), copy(C),
                            zeros(UInt8, IB.syrk_workspace_size(T, n, k, plain)), plain)
        kept = copy(O)
        IB.syrk!('L', 'N', R(0.7), A, R(0.5), C,
                 fill(0xa5, IB.syrk_workspace_size(T, n, k, alg)), alg)
        @test isequal(C, expected)
        kept[2:(n + 1), 3:(n + 2)] .= expected
        @test isequal(O, kept)
    end
    # The rule reaches the packed driver of every product: a call with the
    # blocks of a rule writes fewer bytes of the workspace, and a call
    # outside the orders of the rule writes the same bytes.
    for T in (Float64, ComplexF32)
        n, k = 29, 17
        R = real(T)
        A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
        bytes = IB.syrk_workspace_size(T, n, k, plain)
        calls = ((ws, alg) -> IB.syrk!('L', 'N', R(1), A, R(0), zeros(T, n, n), ws, alg),
                 (ws, alg) -> IB.syr2k!('U', 'N', T(1), A, B, R(0), zeros(T, n, n), ws, alg),
                 (ws, alg) -> IB.gemmt!('L', 'N', 'T', T(1), A, B, T(0), zeros(T, n, n), ws,
                                        alg))
        outside = ruled_bysize(IB.PackedBlocks(1, 5, 2, 30:40))
        for call in calls
            whole = written_bytes(call, bytes, plain)
            @test 0 < whole == written_bytes(call, bytes, outside)
            for r in block_rules()
                @test written_bytes(call, bytes, ruled_bysize(r)) < whole
            end
        end
    end
    # The default tiles with rules, through a profile and through Fast with
    # the profile: the bits of the profile without rules, and no allocation.
    rules = (triangle_blocks=IB.PackedBlocks(32 * 1024, 48, 2, 1:4096),)
    for T in (Float32, ComplexF64)
        base, p = IB.gemm_profile(T, :default), IB.gemm_profile(T, :default; rules...)
        @test p.bysize.triangle_blocks === rules.triangle_blocks
        n, k = 150, 300
        @test IB.rank_k_packed(p.bysize, T, n, k) !== p.packed
        A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, n, n)
        R = real(T)
        for (alg, plain_alg) in ((p.bysize, base.bysize), (IB.Fast(p), IB.Fast(base)))
            bytes = IB.syrk_workspace_size(T, n, k, alg)
            @test bytes == IB.syrk_workspace_size(T, n, k, plain_alg) > 0
            ws = zeros(UInt8, bytes)
            f = T <: Complex ? IB.herk! : IB.syrk!
            call = (ws, a) -> f('L', 'N', R(0.7), A, R(0.5), copy(C0), ws, a)
            @test written_bytes(call, bytes, alg) < written_bytes(call, bytes, plain_alg)
            for uplo in ('U', 'L')
                C = f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), ws, alg)
                @test isequal(C, f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), ws, plain_alg))
                C = IB.syr2k!(uplo, 'N', R(0.7), A, B, R(0.5), copy(C0), ws, alg)
                @test isequal(C, IB.syr2k!(uplo, 'N', R(0.7), A, B, R(0.5), copy(C0), ws,
                                           plain_alg))
                C = IB.gemmt!(uplo, 'N', 'T', R(0.7), A, B, R(0.5), copy(C0), ws, alg)
                @test isequal(C, IB.gemmt!(uplo, 'N', 'T', R(0.7), A, B, R(0.5), copy(C0), ws,
                                           plain_alg))
            end
            C = copy(C0)
            @test measured_bytes(f, 'L', 'N', R(0.7), A, R(0.5), C, ws, alg) == 0
            @test measured_bytes(IB.syr2k!, 'L', 'N', R(0.7), A, B, R(0.5), C, ws, alg) == 0
            @test measured_bytes(IB.gemmt!, 'L', 'N', 'T', R(0.7), A, B, R(0.5), C, ws, alg) == 0
        end
    end
end

@testitem "packed blocks: symm! and hemm! keep the bits and the workspace" tags = [
    :structured, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2413)
    plain = ruled_bysize(IB.PackedBlocks())
    kc = RULE_PACKED.kc
    shapes = unique(vcat([(k, 7) for k in 0:25], [(7, k) for k in 0:25],
                         [(37, 41), (41, 37), (70, 9), (9, 70)]))
    for T in (Float32, Float64, ComplexF32, ComplexF64), r in block_rules()
        alg = ruled_bysize(r)
        for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'),
            f in (T <: Real ? (IB.symm!,) : (IB.symm!, IB.hemm!))

            k = side == 'L' ? m : n
            A = symmetric_matrix(rng, T, uplo, k)
            B = test_randn(rng, T, m, n)
            α, β = T(0.7), isodd(m + n) ? zero(T) : T(-0.3)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            bytes = IB.symm_workspace_size(T, side, m, n, alg)
            @test bytes == IB.symm_workspace_size(T, side, m, n, plain)
            # The least workspace, which takes the packed driver at every
            # order, and that of the query.
            least = IB.symm_minimum_workspace(:symm!, T, side, m, n, alg)
            @test least == IB.symm_minimum_workspace(:symm!, T, side, m, n, plain) <= bytes
            expected = f(side, uplo, α, A, B, β, copy(C0), fill(0x5a, bytes), plain)
            for size in unique((least, bytes))
                @test isequal(f(side, uplo, α, A, B, β, copy(C0), fill(0xa5, size), alg),
                              expected)
            end
            @test isequal(f(side, uplo, α, A, B, β, copy(C0), alg), expected)
            k <= kc && @test isequal(f(side, uplo, α, A, B, β, copy(C0), IB.Reference()),
                                     expected)
            least > 0 && @test_throws ArgumentError f(side, uplo, α, A, B, β, copy(C0),
                                                     zeros(UInt8, least - 1), alg)
        end
    end
    # The rule reaches the packed driver on both sides: a call with the
    # blocks of a rule writes fewer bytes of the workspace, and a call
    # outside the orders of the rule writes the same bytes.
    for T in (Float64, ComplexF32), side in ('L', 'R')
        m = n = 29
        A = symmetric_matrix(rng, T, 'U', n)
        B = test_randn(rng, T, m, n)
        bytes = IB.symm_minimum_workspace(:symm!, T, side, m, n, plain)
        call = (ws, alg) -> IB.symm!(side, 'U', T(1), A, B, T(0), zeros(T, m, n), ws, alg)
        whole = written_bytes(call, bytes, plain)
        outside = ruled_bysize(IB.PackedBlocks(1, 5, 2, 30:40))
        @test 0 < whole == written_bytes(call, bytes, outside)
        for r in block_rules()
            @test written_bytes(call, bytes, ruled_bysize(r)) < whole
        end
    end
    # The default tiles with a rule, through a profile and through Fast with
    # the profile: the bits of the profile without rules, and no allocation.
    rules = (symmetric_blocks=IB.PackedBlocks(32 * 1024, 48, 2, 1:4096),)
    for T in (Float32, ComplexF64)
        base, p = IB.gemm_profile(T, :default), IB.gemm_profile(T, :default; rules...)
        @test p.bysize.symmetric_blocks === rules.symmetric_blocks
        m, n = 300, 150
        f = T <: Complex ? IB.hemm! : IB.symm!
        for side in ('L', 'R'), (alg, plain_alg) in ((p.bysize, base.bysize),
                                                     (IB.Fast(p), IB.Fast(base)))
            k = side == 'L' ? m : n
            A = symmetric_matrix(rng, T, 'L', k)
            B, C0 = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            @test IB.symm_blocks(p.bysize, A, B, C0, T, m, n) !== p.packed
            bytes = IB.symm_workspace_size(T, side, m, n, alg)
            @test bytes == IB.symm_workspace_size(T, side, m, n, plain_alg) > 0
            ws = zeros(UInt8, bytes)
            α, β = real(T)(0.7), real(T)(0.5)
            call = (ws, a) -> f(side, 'L', α, A, B, β, copy(C0), ws, a)
            @test written_bytes(call, bytes, alg) < written_bytes(call, bytes, plain_alg)
            C = f(side, 'L', α, A, B, β, copy(C0), ws, alg)
            @test isequal(C, f(side, 'L', α, A, B, β, copy(C0), ws, plain_alg))
            @test measured_bytes(f, side, 'L', α, A, B, β, copy(C0), ws, alg) == 0
        end
    end
end

@testitem "packed blocks: table, accessor and the keywords of the profiles" tags = [:products] begin
    const IB = InnerBLAS
    none = IB.PackedBlocks()
    types = (Float32, Float64, ComplexF32, ComplexF64)
    families = Tuple(name for name in fieldnames(IB.BySize)
                     if fieldtype(IB.BySize, name) === IB.PackedBlocks)
    names = Tuple(Symbol(replace(string(f), "_blocks" => "")) for f in families)
    @test names == (:triangle, :symmetric, :left)
    @test keys(IB.PACKED_BLOCKS) == (:default, keys(IB.GEMM_TILES)...)
    for file in keys(IB.PACKED_BLOCKS), T in types
        entry = IB.packed_blocks(T, file)
        @test entry === getfield(IB.PACKED_BLOCKS[file], Symbol(T))
        @test keys(entry) == names
        # The one measured rule is that of `trmm!` on the left for Float64
        # with `:avx512`: a cap of the column block at the orders of the
        # measurement.
        @test entry.triangle === entry.symmetric === none
        @test entry.left === (file === :avx512 && T === Float64 ?
                              IB.PackedBlocks(0, 512, 1, 768:1000) : none)
        p = IB.gemm_profile(T, file)
        NR = typeof(p.packed).parameters[3]
        r = entry.left
        @test r === none || (r.a_bytes == 0 && r.least == 1 &&
                             NR < r.columns < p.packed.nc && 64 < first(r.orders) < last(r.orders))
        @test (p.bysize.triangle_blocks, p.bysize.symmetric_blocks, p.bysize.left_blocks) ===
              (none, none, r)
        for alg in (p.trsm.left, p.trsm.right), f in families
            @test getfield(alg, f) === none
        end
    end
    @test_throws ArgumentError IB.packed_blocks(Float64, :sse)
    @test_throws ArgumentError IB.packed_blocks(Float16, :default)
    @test IB.default_gemm(Float64) === IB.gemm_profile(Float64, :default).bysize

    a, b = IB.PackedBlocks(2000, 10, 2, 1:40), IB.PackedBlocks(1000, 0, 1, 8:64)
    for T in types, file in (:default, :avx512)
        base = IB.gemm_profile(T, file)
        p = IB.gemm_profile(T, file; triangle_blocks=a, symmetric_blocks=b)
        @test p.bysize === IB.with_fields(base.bysize; triangle_blocks=a, symmetric_blocks=b)
        @test (p.unpacked, p.packed, p.trsm) === (base.unpacked, base.packed, base.trsm)
        @test typeof(p) === typeof(base)
        # With block sizes as well.
        q = IB.gemm_profile(T, file; a_block_bytes=64 * 1024, symmetric_blocks=b)
        small = IB.gemm_profile(T, file; a_block_bytes=64 * 1024)
        @test q.bysize === IB.with_fields(small.bysize; symmetric_blocks=b)
        @test q.bysize.packed.mc < base.packed.mc
    end
    @test_throws ArgumentError IB.gemm_profile(Float64, :avx512; triangle_blocks=3)
    @test_throws ArgumentError IB.gemm_profile(Float64, :default; symmetric_blocks=nothing)
    @test_throws ArgumentError IB.gemm_profile(Float64, :avx512; blocks=a)
    @test_throws ArgumentError IB.measure_gemm_profile(Float64; triangle_blocks=1:2)
    r = IB.gemm_profile(BigFloat, :avx2; triangle_blocks=a)
    @test r.bysize === IB.Reference()

    # The constructor of a profile sets the rules of `bysize` alone.
    base = IB.gemm_profile(Float64, :neon)
    g, t = IB.gemm_thresholds(Float64, :neon), IB.trsm_thresholds(Float64, :neon)
    left = base.trsm.left.unpacked
    @test IB.GemmProfile(:neon, base.unpacked, base.packed, left, g, t) === base
    p = IB.GemmProfile(:neon, base.unpacked, base.packed, left, g, t; triangle_blocks=a,
                       symmetric_blocks=b, left_blocks=a)
    @test p.bysize === IB.with_fields(base.bysize; triangle_blocks=a, symmetric_blocks=b,
                                      left_blocks=a)
    @test p.trsm === base.trsm

    # A measured profile takes the keywords; without them the entry of its
    # threshold file.
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   triangle_blocks=a, left_blocks=b)
    @test (m.bysize.triangle_blocks, m.bysize.left_blocks) === (a, b)
    @test m.bysize.symmetric_blocks === IB.packed_blocks(Float64, :neon).symmetric
end

@testitem "packed blocks: the left rules of the :avx512 profiles" tags = [
    :structured, :allocation,
] setup = [TestUtils, TrmmCases, BlockRuleCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2416)
    none = IB.PackedBlocks()
    # The entry of the table, so that the cases below run a rule.
    @test IB.packed_blocks(Float64, :avx512).left === IB.PackedBlocks(0, 512, 1, 768:1000)
    ruled = 0
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        r = IB.packed_blocks(T, :avx512).left
        p = IB.gemm_profile(T, :avx512)
        plain = IB.with_fields(p.bysize; left_blocks=none)
        @test IB.gemm_profile(T, :avx512; left_blocks=none).bysize === plain
        r === none && continue
        ruled += 1
        NR = typeof(p.packed).parameters[3]
        lo, hi = first(r.orders), last(r.orders)
        # The rule applies while both dimensions lie in its orders, and the
        # query follows it.
        for (m, n) in ((lo, lo), (lo, hi), (hi, lo), (hi, hi), (lo - 1, lo), (lo, lo - 1),
                       (hi + 1, hi), (hi, hi + 1), (lo, r.columns), (lo, r.columns + 1))
            q = IB.trmm_packed_algorithm(p.bysize, T, true, m, n)
            inside = lo <= min(m, n) && max(m, n) <= hi
            @test q === (inside ? IB.block_packed(p.packed, r, T, n, min(m, n), max(m, n)) :
                         p.packed)
            @test (q.mc, q.kc) == (p.packed.mc, p.packed.kc)
            # The columns of one block: whole tiles, so a block can hold
            # up to NR - 1 columns more than the equal share.
            @test min(q.nc, n) == (inside ? min(n, NR * cld(cld(n, cld(n, r.columns)), NR)) :
                                   min(n, p.packed.nc))
            inside && n <= r.columns && @test q.nc >= n
            @test IB.trmm_packed_algorithm(p.bysize, T, false, m, n) === p.packed
            for alg in (p.bysize, IB.Fast(p))
                bytes = IB.trmm_workspace_size(T, 'L', m, n, alg)
                whole = IB.trmm_workspace_size(T, 'L', m, n,
                                               alg isa IB.Fast ? IB.Fast(IB.GemmProfile(
                                                   :avx512, p.unpacked, p.packed, plain,
                                                   p.trsm)) : plain)
                @test bytes <= whole
                @test (bytes < whole) == (whole > 0 && q.nc < min(n, p.packed.nc))
                @test IB.trmm_workspace_size(T, 'R', n, m, alg) ==
                      IB.trmm_workspace_size(T, 'R', n, m, plain)
            end
        end
        # The products of the least order of the rule with one column more
        # than a block: the bits of the blocks of the packed algorithm, in
        # the queried bytes, and an error with one byte less.
        m, n = lo, max(lo, r.columns + 1)
        q = IB.trmm_packed_algorithm(p.bysize, T, true, m, n)
        @test q.nc < n
        flags = T <: Real ? (('U', 'N', 'N'), ('L', 'N', 'U'), ('L', 'T', 'N')) :
                (('U', 'N', 'N'), ('L', 'C', 'U'), ('U', 'T', 'N'))
        for (uplo, trans, diag) in flags
            α = rand(rng, trmm_scalars(T))
            A, B = trmm_operands(rng, T, 'L', uplo, diag, m, n)
            for (alg, base) in ((p.bysize, plain), (q, p.packed))
                bytes = IB.trmm_workspace_size(T, 'L', m, n, alg)
                whole = IB.trmm_workspace_size(T, 'L', m, n, base)
                expected = IB.trmm!('L', uplo, trans, diag, α, A, copy(B), zeros(UInt8, whole),
                                    base)
                ws = fill(0xa5, bytes + 64)
                @test isequal(IB.trmm!('L', uplo, trans, diag, α, A, copy(B),
                                       view(ws, 1:bytes), alg), expected)
                @test all(==(0xa5), view(ws, (bytes + 1):(bytes + 64)))
                bytes > 0 && @test_throws ArgumentError IB.trmm!(
                    'L', uplo, trans, diag, α, A, copy(B), zeros(UInt8, bytes - 1), alg)
                bytes > 0 && @test measured_bytes(IB.trmm!, 'L', uplo, trans, diag, α, A,
                                                  copy(B), ws, alg) == 0
            end
        end
    end
    @test ruled >= 1
end

@testitem "packed blocks: left trmm! keeps the bits, and its query sizes the blocks of the rule" tags = [
    :structured, :allocation,
] setup = [TestUtils, TrmmCases, BlockRuleCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2414)
    none = IB.PackedBlocks()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_gemm(T)
        W, R, NR = typeof(d.packed).parameters[1:3]
        MR = W * R
        # The tiles of the default with small blocks, so that a product of a
        # few columns takes several blocks of each dimension.
        base = IB.with_fields(d; packed=typeof(d.packed)(2MR, 24, 8NR))
        @test base.left_blocks === none
        rules = (IB.PackedBlocks(1, NR, 2, 1:typemax(Int)),
                 IB.PackedBlocks(0, 3NR, 1, 1:typemax(Int)), IB.PackedBlocks(0, NR, 1, 80:90))
        # A real left product packs above order 64 and a complex one from
        # `TRMM_LEFT_PACK_ORDER`, with `op(A) = A`.
        shapes = T <: Real ? [(65, 1), (65, 7), (70, 4NR + 1), (85, 85), (97, 70), (130, 40)] :
                 [(IB.TRMM_LEFT_PACK_ORDER, 2NR + 1)]
        T <: Real || append!(shapes, [(65, 7), (85, 85)])
        bound = IB.trmm_left_bound(T, base)
        for r in rules
            alg = IB.with_fields(base; left_blocks=r)
            @test IB.trmm_left_bound(T, alg) == bound
            @test IB.trmm_packed_algorithm(alg, T, false, 85, 85) === base.packed
            for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'),
                trans in (m > 1000 ? ('N',) : ('N', 'T', 'C')),
                diag in (m > 1000 ? ('N',) : ('U', 'N'))

                α = rand(rng, trmm_scalars(T))
                A, B = trmm_operands(rng, T, side, uplo, diag, m, n)
                plain = IB.trmm_workspace_size(T, side, m, n, base)
                bytes = IB.trmm_workspace_size(T, side, m, n, alg)
                expected = IB.trmm!(side, uplo, trans, diag, α, A, copy(B),
                                    fill(0x5a, plain), base)
                @test isequal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B),
                                       fill(0xa5, bytes), alg), expected)
                @test isequal(IB.trmm!(side, uplo, trans, diag, α, A, copy(B), alg), expected)
                packs = side == 'L' && m > (T <: Real ? 64 : IB.TRMM_LEFT_PACK_ORDER - 1)
                @test (bytes > 0) == (plain > 0)
                if side == 'R' || !packs
                    @test bytes == plain
                    continue
                end
                # The reference order of every sum.
                trans == 'N' && @test isequal(expected, IB.trmm!(side, uplo, trans, diag, α, A,
                                                                 copy(B), IB.Reference()))
                # The query sizes the blocks of the rule, the least that the
                # call accepts; an explicit packed algorithm keeps its blocks.
                p = IB.trmm_packed_algorithm(alg, T, true, m, n)
                @test p === IB.block_packed(base.packed, r, T, n, min(m, n), max(m, n))
                @test bytes == IB.trmm_packed_bytes(T, p, true, m, n) <= plain <= bound
                @test (bytes < plain) == (min(p.mc, m) < min(base.packed.mc, m) ||
                                          min(p.nc, n) < min(base.packed.nc, n))
                @test IB.trmm_workspace_size(T, side, m, n, base.packed) == plain
                @test_throws ArgumentError IB.trmm!(side, uplo, trans, diag, α, A, copy(B),
                                                    zeros(UInt8, bytes - 1), alg)
            end
        end
        # The rule reaches the packed driver: the call writes fewer bytes.
        if T <: Real
            m, n = 70, 4NR + 1
            A, B = trmm_operands(rng, T, 'L', 'U', 'N', m, n)
            call = (ws, alg) -> IB.trmm!('L', 'U', 'N', 'N', one(T), A, copy(B), ws, alg)
            bytes = IB.trmm_workspace_size(T, 'L', m, n, base)
            whole = written_bytes(call, bytes, base)
            outside = IB.with_fields(base; left_blocks=rules[3])
            @test 0 < whole == written_bytes(call, bytes, outside)
            @test written_bytes(call, bytes, IB.with_fields(base; left_blocks=rules[1])) < whole
        end
        # Through a profile and Fast with the profile: Fast also packs real
        # transposed left products, with the blocks of the rule.
        rule = IB.PackedBlocks(0, NR, 2, 1:typemax(Int))
        base_profile = IB.gemm_profile(T, :default)
        profile = IB.gemm_profile(T, :default; left_blocks=rule)
        @test profile.bysize === IB.with_fields(base_profile.bysize; left_blocks=rule)
        m, n = 70, 4NR + 1
        for uplo in ('U', 'L'), trans in ('N', 'T'), diag in ('U', 'N')
            A, B = trmm_operands(rng, T, 'L', uplo, diag, m, n)
            for (alg, plain_alg) in ((profile.bysize, base_profile.bysize),
                                     (IB.Fast(profile), IB.Fast(base_profile)))
                plain = IB.trmm_workspace_size(T, 'L', m, n, plain_alg)
                bytes = IB.trmm_workspace_size(T, 'L', m, n, alg)
                @test bytes <= plain
                T <: Real && @test 0 < bytes < plain
                expected = IB.trmm!('L', uplo, trans, diag, one(T), A, copy(B),
                                    zeros(UInt8, plain), plain_alg)
                ws = fill(0xa5, bytes)
                @test isequal(IB.trmm!('L', uplo, trans, diag, one(T), A, copy(B), ws, alg),
                              expected)
                @test measured_bytes(IB.trmm!, 'L', uplo, trans, diag, one(T), A, copy(B), ws,
                                     alg) == 0
            end
        end
    end
    # With a rule the query is not monotone in the columns: one column more
    # than the cap takes two blocks of half the columns, and the workspace of
    # that query does not serve the product of fewer columns.
    # `trmm_shapes_bound` sizes the blocks of the packed algorithm, which
    # bound the query at every smaller size. A rule near `typemax(Int)`
    # leaves the query as it is.
    for T in (Float32, Float64)
        d = IB.default_gemm(T)
        NR = typeof(d.packed).parameters[3]
        cap, m = 8NR, 100
        alg = IB.with_fields(d; left_blocks=IB.PackedBlocks(0, cap, 1, 1:4096))
        q(n, a) = IB.trmm_workspace_size(T, 'L', m, n, a)
        @test q(cap + 1, alg) < q(cap, alg) == q(cap, d) < q(cap + 1, d)
        A, B = trmm_operands(rng, T, 'L', 'U', 'N', m, cap)
        @test_throws ArgumentError IB.trmm!('L', 'U', 'N', 'N', one(T), A, copy(B),
                                            zeros(UInt8, q(cap + 1, alg)), alg)
        bound = IB.trmm_shapes_bound(T, 'L', m, cap + 1, alg)
        @test bound == q(cap + 1, d)
        @test all(n -> q(n, alg) <= bound, 0:(cap + 1))
        @test all(r -> IB.trmm_workspace_size(T, 'L', r, cap + 1, alg) <= bound, 0:m)
        @test isequal(IB.trmm!('L', 'U', 'N', 'N', one(T), A, copy(B), zeros(UInt8, bound), alg),
                      IB.trmm!('L', 'U', 'N', 'N', one(T), A, copy(B), d))
        for side in ('L', 'R'), (r, c) in ((0, 0), (64, 7), (65, 7), (300, 300)),
            a in (alg, d, IB.default_triangular(T), d.packed, IB.Reference())

            @test IB.trmm_shapes_bound(T, side, r, c, a) ==
                  IB.trmm_workspace_size(T, side, r, c, a === alg ? d : a)
        end
        top = typemax(Int)
        huge = IB.with_fields(d; left_blocks=IB.PackedBlocks(0, top, 1, 1:top))
        @test IB.trmm_workspace_size(T, 'L', 100, top, huge) ==
              IB.trmm_workspace_size(T, 'L', 100, top, d) > 0
    end
end
