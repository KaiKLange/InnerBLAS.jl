# Tests of the block rules of `BySize` (`PackedBlocks`): the constructor and
# the fields, the rule as a function of the dimensions, the bits of the
# products that take a rule against the same algorithm without it and against
# the reference kernel, the workspace queries, which a rule leaves unchanged
# except that of a left `trmm!`, allocation, the table of the register files
# and the keywords of the profiles.

@testsetup module BlockRuleCases
using InnerBLAS, Test
const IB = InnerBLAS
export RULE_TILE, RULE_PACKED, block_rules, ruled_bysize, measured_bytes, written_bytes
export FITTED_BLOCKS, without_family_rules, check_family_rules, check_profile_rules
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
# The entries of the table `PACKED_BLOCKS` for `:avx512`: the rules of the
# products on a triangle and of the symmetric products, by type.
const FITTED_BLOCKS = let none = IB.PackedBlocks(), a = 128 * 1024
    (Float32=(triangle=IB.PackedBlocks(a, 0, 1, 256:768),
              symmetric=IB.PackedBlocks(a, 0, 1, 384:512)),
     Float64=(triangle=IB.PackedBlocks(a, 258, 2, 288:480),
              symmetric=IB.PackedBlocks(a, 0, 1, 192:320)),
     ComplexF32=(triangle=IB.PackedBlocks(a, 0, 1, 192:512), symmetric=none),
     ComplexF64=(triangle=IB.PackedBlocks(a, 258, 2, 192:288), symmetric=none))
end
# The profile `p` without the rules of the products on a triangle and of the
# symmetric products.
function without_family_rules(p::IB.GemmProfile)
    none = IB.PackedBlocks()
    bysize = IB.with_fields(p.bysize; triangle_blocks=none, symmetric_blocks=none)
    return IB.GemmProfile(p.register_file, p.unpacked, p.packed, bysize, p.trsm)
end
# The blocks that the rule `r` gives the packed algorithm `p` for an output
# of `n` columns, from the fields of the rule.
function ruled_blocks(p::IB.Packed{W,R,NR}, r::IB.PackedBlocks, ::Type{T},
                      n::Int) where {W,R,NR,T}
    MR = W * R
    mc = r.a_bytes > 0 ? min(p.mc, MR * max(1, r.a_bytes ÷ sizeof(T) ÷ MR ÷ p.kc)) : p.mc
    nc = r.columns > 0 ?
         min(p.nc, NR * cld(cld(n, max(r.least, cld(n, r.columns))), NR)) : p.nc
    return typeof(p)(mc, p.kc, nc)
end
# `f(args...)` by a dynamic call, which the compiler does not infer where
# the caller is compiled: `check_family_rules` holds many calls of kernels,
# and with them inferred its compilation took 105 s per element type.
dyn(f, args...) = Base.invokelatest(f, args...)
# `g(args..., ws, alg)`, or `g(args..., alg)` without a workspace.
with_workspace(g, args, ws, alg) =
    ws === nothing ? dyn(g, args..., alg) : dyn(g, args..., ws, alg)
# The products of the profile `p` whose `BySize` holds rules for the products
# on a triangle and for the symmetric products, with that `BySize` and with
# `Fast` of the profile: at both ends of the orders of each rule, at an order
# inside with fewer and with more steps than the order, at the first order
# outside on each side and with one step fewer than the first order. Each
# product has the bits of the profile without the two rules, with the
# workspace of its query, which the rules leave unchanged, and without one.
# Where a rule applies the packed driver writes fewer bytes of the
# workspace, and elsewhere the same bytes. Above order 600 two forms of each
# product run in place of all. Returns the numbers of the products on a
# triangle and of the symmetric products that ran the blocks of a rule.
function check_family_rules(rng, @nospecialize(T), @nospecialize(p::IB.GemmProfile), tools)
    (; test_randn, nan_filled, symmetric_matrix) = tools
    none = IB.PackedBlocks()
    base = without_family_rules(p)
    pairs = ((p.bysize, base.bysize), (IB.Fast(p), IB.Fast(base)))
    packed = p.packed
    R = real(T)
    herm = T <: Complex
    f, f2 = herm ? (IB.herk!, IB.her2k!) : (IB.syrk!, IB.syr2k!)
    tc = herm ? 'C' : 'T'
    α = R(0.7)
    ruled = [0, 0]
    r = p.bysize.triangle_blocks
    if r !== none
        lo, hi = first(r.orders), last(r.orders)
        mid = (lo + hi) ÷ 2 + 1
        shapes = ((lo, lo), (hi, hi), (mid, lo), (mid, mid + 37), (hi + 1, hi + 1),
                  (lo - 1, lo - 1), (mid, lo - 1))
        for (n, k) in shapes
            inside = lo <= min(n, k) && n <= hi
            q = dyn(IB.rank_k_packed, p.bysize, T, n, k)
            @test q === (inside ? ruled_blocks(packed, r, T, n) : packed)
            @test (q.mc < packed.mc || min(q.nc, n) < min(packed.nc, n)) == inside
            @test dyn(IB.rank_k_packed, base.bysize, T, n, k) === packed
            for uplo in ('L', 'U'), trans in ('N', tc)
                n > 600 && (uplo == 'L') != (trans == 'N') && continue
                β = uplo == 'L' ? R(0.5) : zero(R)
                dims = trans == 'N' ? (n, k) : (k, n)
                A, B = test_randn(rng, T, dims...), test_randn(rng, T, dims...)
                X = test_randn(rng, T, reverse(dims)...)
                C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
                a2 = herm ? T(0.7, 0.2) : α
                other = trans == 'N' ? tc : 'N'
                kernel(g, args...) =
                    (ws, a) -> with_workspace(g, (args..., copy(C0)), ws, a)
                calls = (kernel(f, uplo, trans, α, A, β),
                         kernel(f2, uplo, trans, a2, A, B, β),
                         kernel(IB.gemmt!, uplo, trans, other, α, A, B, β),
                         kernel(IB.gemmt!, uplo, trans, trans, α, A, X, β))
                for (i, (alg, plain)) in enumerate(pairs)
                    bytes = dyn(IB.syrk_workspace_size, T, n, k, alg)
                    @test bytes == dyn(IB.syrk_workspace_size, T, n, k, plain) > 0
                    @test dyn(IB.gemmt_workspace_size, T, n, k, alg) ==
                          dyn(IB.gemmt_workspace_size, T, n, k, plain) <= bytes
                    for (j, call) in enumerate(calls)
                        n > 600 && j > (uplo == 'L' ? 3 : 1) && continue
                        expected = call(fill(0x5a, bytes), plain)
                        @test isequal(call(fill(0xa5, bytes), alg), expected)
                        i == 1 || continue
                        j == 1 && @test isequal(call(nothing, alg), expected)
                        whole = written_bytes(call, bytes, plain)
                        some = written_bytes(call, bytes, alg)
                        @test inside ? 0 < some < whole : some == whole
                        ruled[1] += some < whole
                    end
                end
            end
        end
        # Operands in larger matrices at an order inside: rows of `A` with a
        # step and an output inside a matrix, which pack with a workspace.
        n = k = mid
        A = view(test_randn(rng, T, 2n, k), 1:2:2n, :)
        O = test_randn(rng, T, n + 2, n + 3)
        D = test_randn(rng, T, n, k)
        for (alg, plain) in pairs
            bytes = dyn(IB.syrk_workspace_size, T, n, k, alg)
            C, E = copy(O), copy(O)
            dyn(f, 'L', 'N', α, A, R(0.5), view(C, 2:(n + 1), 3:(n + 2)), fill(0xa5, bytes),
                alg)
            dyn(f, 'L', 'N', α, A, R(0.5), view(E, 2:(n + 1), 3:(n + 2)), fill(0x5a, bytes),
                plain)
            @test isequal(C, E)
            ws = zeros(UInt8, bytes)
            G, h = zeros(T, n, n), R(0.5)
            @test dyn(measured_bytes, f, 'L', 'N', α, D, h, G, ws, alg) == 0
            @test dyn(measured_bytes, f, 'U', tc, α, D, h, G, ws, alg) == 0
            @test dyn(measured_bytes, IB.gemmt!, 'L', 'N', tc, α, D, D, h, G, ws, alg) == 0
        end
    end
    r = p.bysize.symmetric_blocks
    if r !== none
        lo, hi = first(r.orders), last(r.orders)
        mid = (lo + hi) ÷ 2 + 1
        shapes = ((lo, lo), (hi, hi), (lo, hi), (hi, lo), (mid, mid), (hi + 1, hi),
                  (hi, hi + 1), (lo - 1, lo), (lo, lo - 1))
        kernels = herm ? (IB.hemm!, IB.symm!) : (IB.symm!,)
        Z = zeros(T, 1, 1)
        for (m, n) in shapes
            inside = lo <= min(m, n) && max(m, n) <= hi
            q = dyn(IB.symm_blocks, p.bysize, Z, Z, Z, T, m, n)
            @test q === (inside ? ruled_blocks(packed, r, T, n) : packed)
            @test (q.mc < packed.mc || min(q.nc, n) < min(packed.nc, n)) == inside
            for side in ('L', 'R'), uplo in ('U', 'L'), g in kernels
                few = (side == 'L') != (uplo == 'U') || g !== first(kernels)
                max(m, n) > 600 && few && continue
                A = symmetric_matrix(rng, T, uplo, side == 'L' ? m : n)
                B = test_randn(rng, T, m, n)
                β = side == 'L' ? T(0.5) : zero(T)
                C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
                call = (ws, a) ->
                    with_workspace(g, (side, uplo, T(α), A, B, β, copy(C0)), ws, a)
                for (i, (alg, plain)) in enumerate(pairs)
                    bytes = dyn(IB.symm_workspace_size, T, side, m, n, alg)
                    @test bytes == dyn(IB.symm_workspace_size, T, side, m, n, plain) > 0
                    expected = call(fill(0x5a, bytes), plain)
                    @test isequal(call(fill(0xa5, bytes), alg), expected)
                    i == 1 || continue
                    @test isequal(call(nothing, alg), expected)
                    # The least workspace takes the packed driver at every
                    # order.
                    minimum = IB.symm_minimum_workspace
                    least = dyn(minimum, :symm!, T, side, m, n, alg)
                    @test least == dyn(minimum, :symm!, T, side, m, n, plain)
                    @test isequal(call(fill(0xa5, least), alg), expected)
                    whole = written_bytes(call, least, plain)
                    some = written_bytes(call, least, alg)
                    @test inside ? 0 < some < whole : some == whole
                    ruled[2] += some < whole
                end
            end
        end
        m = n = mid
        A, B = symmetric_matrix(rng, T, 'U', n), test_randn(rng, T, m, n)
        for (alg, _) in pairs, side in ('L', 'R')
            ws = zeros(UInt8, dyn(IB.symm_workspace_size, T, side, m, n, alg))
            @test dyn(measured_bytes, first(kernels), side, 'U', T(α), A, B, T(0.5),
                      zeros(T, m, n), ws, alg) == 0
        end
    end
    return (ruled[1], ruled[2])
end
# The same checks with the profile `:avx512` of type T as the table gives
# it, whose tiles a test item compiles: the rules of the table reach the
# products of each family that has one.
function check_profile_rules(rng, @nospecialize(T), tools)
    none = IB.PackedBlocks()
    p = IB.gemm_profile(T, :avx512)
    entry = getfield(FITTED_BLOCKS, Symbol(T))
    @test (p.bysize.triangle_blocks, p.bysize.symmetric_blocks) ===
          (entry.triangle, entry.symmetric)
    triangle, symmetric = check_family_rules(rng, T, p, tools)
    @test (triangle > 0) == (entry.triangle !== none)
    @test (symmetric > 0) == (entry.symmetric !== none)
    return nothing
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

@testitem "packed blocks: table, accessor and the keywords of the profiles" tags = [:products] setup = [
    BlockRuleCases,
] begin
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
        # The measured rules are those of `:avx512`: the entries of the
        # products on a triangle and of the symmetric products, and that of
        # `trmm!` on the left for Float64, a cap of the column block at the
        # orders of the measurement.
        fitted = file === :avx512 ? getfield(FITTED_BLOCKS, Symbol(T)) :
                 (triangle=none, symmetric=none)
        @test entry.triangle === fitted.triangle
        @test entry.symmetric === fitted.symmetric
        @test entry.left === (file === :avx512 && T === Float64 ?
                              IB.PackedBlocks(0, 512, 1, 768:1000) : none)
        p = IB.gemm_profile(T, file)
        W, R, NR = typeof(p.packed).parameters[1:3]
        r = entry.left
        @test r === none || (r.a_bytes == 0 && r.least == 1 &&
                             NR < r.columns < p.packed.nc && 64 < first(r.orders) < last(r.orders))
        @test (p.bysize.triangle_blocks, p.bysize.symmetric_blocks, p.bysize.left_blocks) ===
              (entry.triangle, entry.symmetric, r)
        # A fitted rule of the two families makes the block of `op(A)`
        # smaller, by whole micro-panels, at three orders or more. The
        # orders of a rule of the products on a triangle lie above the
        # triangle orders of the type.
        for (name, rule) in ((:triangle, entry.triangle), (:symmetric, entry.symmetric))
            rule === none && continue
            @test IB.first_avx512_tile(p.packed, T)
            lo, hi = first(rule.orders), last(rule.orders)
            @test 128 < lo < hi - 1
            name === :triangle && @test last(IB.triangle_orders(T, file)) < lo
            q = IB.block_packed(p.packed, rule, T, lo, lo, lo)
            @test W * R <= q.mc < p.packed.mc && q.mc % (W * R) == 0
            @test 0 < rule.a_bytes < IB.PACKED_A_BYTES
            @test rule.columns == 0 ? rule.least == 1 :
                  (rule.least == 2 && NR <= q.nc < lo && q.nc % NR == 0)
            @test IB.block_packed(p.packed, rule, T, hi + 1, hi + 1, hi + 1) === p.packed
            @test IB.block_packed(p.packed, rule, T, lo, lo - 1, lo) === p.packed
        end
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

    # A measured profile takes the keywords with every tile. Without them it
    # holds the entries `triangle` and `symmetric` of its threshold file
    # with the first tile of `:avx512`, the tile of the fit, and no rule for
    # them with every other tile; the entry `left` holds with every tile.
    for T in types, file in keys(IB.GEMM_TILES), tile in IB.gemm_tiles(T, file)
        packed = last(IB.profile_algorithms(T, tile, IB.row_block_bytes(T, file)))
        fitted_tile = tile == first(IB.gemm_tiles(T, :avx512))
        @test IB.first_avx512_tile(packed, T) == fitted_tile
        for thresholds in keys(IB.PACKED_BLOCKS)
            entry = IB.packed_blocks(T, thresholds)
            rules = IB.block_rules(T, thresholds, IB.measured_blocks(T, packed, (;)))
            @test rules.triangle_blocks === (fitted_tile ? entry.triangle : none)
            @test rules.symmetric_blocks === (fitted_tile ? entry.symmetric : none)
            @test rules.left_blocks === entry.left
            kept = IB.block_rules(T, thresholds,
                                  IB.measured_blocks(T, packed, (; symmetric_blocks=a,
                                                                 left_blocks=b)))
            @test kept.triangle_blocks === rules.triangle_blocks
            @test (kept.symmetric_blocks, kept.left_blocks) === (a, b)
        end
    end
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   triangle_blocks=a, left_blocks=b)
    @test (m.bysize.triangle_blocks, m.bysize.left_blocks) === (a, b)
    @test m.bysize.symmetric_blocks === IB.packed_blocks(Float64, :neon).symmetric === none
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   threshold_file=:avx512)
    @test !IB.first_avx512_tile(m.packed, Float64)
    @test m.bysize.triangle_blocks === m.bysize.symmetric_blocks === none
    @test m.bysize.left_blocks === IB.packed_blocks(Float64, :avx512).left
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   threshold_file=:avx512, symmetric_blocks=a)
    @test (m.bysize.triangle_blocks, m.bysize.symmetric_blocks) === (none, a)
    # `tuned_profile` and `Tuned()` store the profile of the measurement; a
    # slot of the test holds what the measurement returns for a tile that is
    # not the first one. The item "Tuned: the profile is measured once per
    # process" checks the profile that the host measures.
    slot = IB.ProfileSlot()
    stored = IB.cached_profile!(slot) do
        return first(IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                             threshold_file=:avx512))
    end
    @test stored.bysize.triangle_blocks === slot.bysize.triangle_blocks === none
    @test stored.bysize.symmetric_blocks === slot.bysize.symmetric_blocks === none
end

@testitem "packed blocks: the triangle rules of the :avx512 table keep the bits and the workspace" tags = [
    :products, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2417)
    tools = (; test_randn, nan_filled, symmetric_matrix)
    none = IB.PackedBlocks()
    entries = 0
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        rule = IB.packed_blocks(T, :avx512).triangle
        @test rule === getfield(FITTED_BLOCKS, Symbol(T)).triangle
        rule === none && continue
        entries += 1
        # The default tiles, whose drivers are in the package image, with
        # the rule of the table.
        p = IB.gemm_profile(T, :default; triangle_blocks=rule)
        @test p.bysize.triangle_blocks === rule && p.bysize.symmetric_blocks === none
        triangle, symmetric = check_family_rules(rng, T, p, tools)
        @test triangle > 0 && symmetric == 0
    end
    @test entries == count(e -> e.triangle !== none, values(FITTED_BLOCKS))
end

@testitem "packed blocks: the symmetric rules of the :avx512 table keep the bits and the workspace" tags = [
    :structured, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2418)
    tools = (; test_randn, nan_filled, symmetric_matrix)
    none = IB.PackedBlocks()
    entries = 0
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        rule = IB.packed_blocks(T, :avx512).symmetric
        @test rule === getfield(FITTED_BLOCKS, Symbol(T)).symmetric
        rule === none && continue
        entries += 1
        p = IB.gemm_profile(T, :default; symmetric_blocks=rule)
        @test p.bysize.symmetric_blocks === rule && p.bysize.triangle_blocks === none
        triangle, symmetric = check_family_rules(rng, T, p, tools)
        @test triangle == 0 && symmetric > 0
    end
    @test entries == count(e -> e.symmetric !== none, values(FITTED_BLOCKS))
end

@testitem "packed blocks: the :avx512 profile of Float32 keeps the bits with its triangle and symmetric rules" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    tools = (; test_randn, nan_filled, symmetric_matrix)
    check_profile_rules(StableRNG(2419), Float32, tools)
end

@testitem "packed blocks: the :avx512 profile of Float64 keeps the bits with its triangle and symmetric rules" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    tools = (; test_randn, nan_filled, symmetric_matrix)
    check_profile_rules(StableRNG(2420), Float64, tools)
end

@testitem "packed blocks: the :avx512 profile of ComplexF32 keeps the bits with its triangle and symmetric rules" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    tools = (; test_randn, nan_filled, symmetric_matrix)
    check_profile_rules(StableRNG(2421), ComplexF32, tools)
end

@testitem "packed blocks: the :avx512 profile of ComplexF64 keeps the bits with its triangle and symmetric rules" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, SymmCases, BlockRuleCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    tools = (; test_randn, nan_filled, symmetric_matrix)
    check_profile_rules(StableRNG(2422), ComplexF64, tools)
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
