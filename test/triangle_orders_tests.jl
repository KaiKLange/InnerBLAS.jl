# Tests of the field `triangle_orders` of `BySize`: the constructor and the
# copies, the predicates of the route, the bits of the products on a
# triangle with a range of orders against the same algorithm without one and
# against the reference kernel on the blocks of `kc` steps, the workspace
# queries, which the range leaves unchanged, and allocation.

@testsetup module TriangleOrderCases
using InnerBLAS, Test
const IB = InnerBLAS
export family_tile, narrow_tile, driver_tiles, ordered_bysize, by_blocks, check_triangle_orders
# The first tile of `:avx512` for type T, 4 vectors by 6 columns for a real
# type and 2 by 6 for a complex one. The package image holds no driver of
# these tiles, so a test item compiles them.
family_tile(::Type{T}) where {T} = IB.gemm_profile(T, :avx512).unpacked
# The tile of the route of `triangle_orders` for the first tile of `:avx512`:
# 3 vectors by 8 columns with 1 step for a real type and 1 vector by 8
# columns for a complex one, with the vectors and the row block of that tile.
function narrow_tile(::Type{T}) where {T}
    W, _, _, _, KB = typeof(family_tile(T)).parameters
    return T <: Complex ? IB.Unpacked{W,1,8,1,KB}() : IB.Unpacked{W,3,8,1,KB}()
end
# The tiles for which the unpacked driver of the products on a triangle has
# compiled code in this process.
function driver_tiles()
    tiles = Set{Any}()
    for m in methods(IB.rank_k_blocks!), s in Base.specializations(m)
        (isdefined(s, :cache) && s.cache.invoke != C_NULL) || continue
        push!(tiles, s.specTypes.parameters[2])
    end
    return tiles
end
# The algorithm of `unpacked` and of a packed algorithm of its tile with
# blocks of 9 steps, which packs every product with a workspace, with the
# orders `orders` for the products on a triangle with a stored `A`.
function ordered_bysize(unpacked::IB.Unpacked{W,R,NR,KU}, orders) where {W,R,NR,KU}
    z = IB.PackThreshold(0, 0, 0, 0)
    return IB.BySize(unpacked, IB.Packed{W,R,NR,KU}(2 * W * R, 9, 2 * NR); a_columns=z,
                     a_rows=z, both=z, triangle_orders=orders)
end
# `C` after `call(steps, β, C)` on each block of `kc` of the `k` steps, the
# first with `β` and the later ones with 1: the evaluation of the tiled
# algorithms, with the reference kernel as `call`.
function by_blocks(call, k::Int, kc::Int, β, C)
    k == 0 && return call(1:0, β, C)
    for lo in 1:kc:k
        call(lo:min(lo + kc - 1, k), lo == 1 ? β : one(β), C)
    end
    return C
end
# The checks of the products on a triangle of element type `T` with the
# tile `unpacked` and blocks of 9 steps: a range of orders against the same
# algorithm without one and against the reference kernel. `tools` holds
# `test_randn` and `nan_filled` of the test utilities and `measured_bytes`
# and `written_bytes` of the block rules. The arguments are not specialized,
# so that an item compiles the kernels and not one copy of the checks per
# type.
function check_triangle_orders(rng, @nospecialize(T), @nospecialize(unpacked), tools)
    (; test_randn, nan_filled, measured_bytes, written_bytes) = tools
    ref = IB.Reference()
    R = real(T)
    W, VR, NR = typeof(unpacked).parameters[1:3]
    plain = ordered_bysize(unpacked, 1:0)
    kc = plain.packed.kc
    @test kc == 9
    # Every order from 0 to more than three tiles of the tile and three
    # groups of 8 columns, in one block of steps and in two.
    every = ordered_bysize(unpacked, 1:typemax(Int))
    for n in 0:(3 * max(W * VR, 8) + 2), (uplo, k) in (('U', 5), ('L', 5), ('L', 14))
        n > 40 && k > 5 && n % 7 != 0 && continue
        herm = T <: Complex && isodd(n)
        f = herm ? IB.herk! : IB.syrk!
        A = test_randn(rng, T, n, k)
        α, β = R(0.7), n % 3 == 0 ? zero(R) : R(-0.3)
        C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
        bytes = IB.syrk_workspace_size(T, n, k, every)
        @test bytes == IB.syrk_workspace_size(T, n, k, plain)
        C = f(uplo, 'N', α, A, β, copy(C0), fill(0xa5, bytes), every)
        @test isequal(C, f(uplo, 'N', α, A, β, copy(C0), every))
        @test isequal(C, f(uplo, 'N', α, A, β, copy(C0), fill(0x5a, bytes), plain))
        @test isequal(C, by_blocks((s, b, X) -> f(uplo, 'N', α, A[:, s], b, X, ref), k, kc,
                                   β, copy(C0)))
    end

    # Every product on a triangle, inside and outside a range of orders.
    alg = ordered_bysize(unpacked, 3:40)
    shapes = unique(vcat([(n, 5) for n in (0, 1, 2, 3, 7, 8, 9, 23, 24, 25, 40, 41)],
                         [(26, 9), (26, 10), (37, 19), (70, 28), (9, 0)]))
    for (n, k) in shapes, uplo in ('U', 'L')
        bytes = IB.syrk_workspace_size(T, n, k, alg)
        @test bytes == IB.syrk_workspace_size(T, n, k, plain) ==
              IB.gemmt_workspace_size(T, n, k, alg)
        ws = fill(0xa5, bytes)
        routed = n in 3:40
        # The rank-k products: every flag, real scalars and a NaN output.
        # A stored `A` of an order in the range writes nothing to the
        # workspace, and every other product packs into it.
        for herm in (T <: Real ? (false,) : (false, true)),
            trans in (T <: Real ? ('N', 'T', 'C') : herm ? ('N', 'C') : ('N', 'T'))

            f = herm ? IB.herk! : IB.syrk!
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            α, β = R(0.7), isodd(n) ? zero(R) : R(-0.3)
            C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
            call = (ws, a) -> f(uplo, trans, α, A, β, copy(C0), ws, a)
            C = call(ws, alg)
            if n > 0 && k > 0
                @test (written_bytes(call, bytes, alg) == 0) == (routed && trans == 'N')
                @test written_bytes(call, bytes, plain) > 0
            end
            @test isequal(C, call(fill(0x5a, bytes), plain))
            @test isequal(C, f(uplo, trans, α, A, β, copy(C0), alg))
            @test isequal(C, f(uplo, trans, α, A, β, copy(C0), plain))
            steps(s) = trans == 'N' ? A[:, s] : A[s, :]
            @test isequal(C, by_blocks((s, b, X) -> f(uplo, trans, α, steps(s), b, X, ref),
                                       k, kc, β, copy(C0)))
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
            call = (ws, a) -> IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), ws, a)
            C = call(ws, alg)
            n > 0 && k > 0 &&
                @test (written_bytes(call, bytes, alg) == 0) == (routed && ta == 'N')
            @test isequal(C, call(fill(0x5a, bytes), plain))
            @test isequal(C, IB.gemmt!(uplo, ta, tb, α, A, B, β, copy(C0), alg))
            sa(s) = ta == 'N' ? A[:, s] : A[s, :]
            sb(s) = tb == 'N' ? B[s, :] : B[:, s]
            @test isequal(C, by_blocks((s, b, X) -> IB.gemmt!(uplo, ta, tb, α, sa(s), sb(s),
                                                              b, X, ref), k, kc, β,
                                       copy(C0)))
        end
        # The rank-2k products: two products on the triangle.
        for herm in (T <: Real ? (false,) : (false, true)),
            trans in (T <: Real ? ('N', 'T') : herm ? ('N', 'C') : ('N', 'T'))

            f = herm ? IB.her2k! : IB.syr2k!
            dims = trans == 'N' ? (n, k) : (k, n)
            A, B = test_randn(rng, T, dims...), test_randn(rng, T, dims...)
            α, β = T(0.7), isodd(n) ? zero(R) : R(-0.3)
            C0 = iszero(β) ? nan_filled(T, n, n) : test_randn(rng, T, n, n)
            call = (ws, a) -> f(uplo, trans, α, A, B, β, copy(C0), ws, a)
            C = call(ws, alg)
            n > 0 && k > 0 &&
                @test (written_bytes(call, bytes, alg) == 0) == (routed && trans == 'N')
            @test isequal(C, call(fill(0x5a, bytes), plain))
            @test isequal(C, f(uplo, trans, α, A, B, β, copy(C0), alg))
            k <= kc && @test isequal(C, f(uplo, trans, α, A, B, β, copy(C0), ref))
            if !herm && trans == 'N'
                first = by_blocks((s, b, X) -> IB.gemmt!(uplo, 'N', 'T', α, A[:, s],
                                                         B[:, s], b, X, ref), k, kc, T(β),
                                  copy(C0))
                @test isequal(C, by_blocks((s, b, X) -> IB.gemmt!(uplo, 'N', 'T', α,
                                                                  B[:, s], A[:, s], b, X,
                                                                  ref), k, kc, one(T),
                                           first))
            end
        end
    end

    # Strided operands, views and an output inside a larger matrix: the
    # tiles on unit-stride columns, element by element for an output
    # with a row step, and the packed driver or the loops of the
    # reference kernel for an `A` with a row step.
    n, k = 23, 19
    f = T <: Complex ? IB.herk! : IB.syrk!
    bytes = IB.syrk_workspace_size(T, n, k, alg)
    dense = test_randn(rng, T, n, k)
    inside = view(test_randn(rng, T, n + 5, k + 2), 3:(n + 2), 2:(k + 1))
    stepped = view(test_randn(rng, T, 2n, 2k), 1:2:(2n), 1:2:(2k))
    for (A, packs) in ((dense, false), (inside, false), (stepped, true)), uplo in ('U', 'L'),
        rows in (2:(n + 1), 2:2:(2n))

        O = test_randn(rng, T, 2n + 2, n + 3)
        C = view(O, rows, 3:(n + 2))
        C0 = copy(C)
        expected = f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), zeros(UInt8, bytes), plain)
        @test isequal(expected, by_blocks((s, b, X) -> f(uplo, 'N', R(0.7), A[:, s], b, X,
                                                         ref), k, kc, R(0.5), copy(C0)))
        call = (ws, a) -> f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), ws, a)
        @test (written_bytes(call, bytes, alg) > 0) == packs
        kept = copy(O)
        f(uplo, 'N', R(0.7), A, R(0.5), C, fill(0xa5, bytes), alg)
        @test isequal(C, expected)
        kept[rows, 3:(n + 2)] .= expected
        @test isequal(O, kept)
        # Without a workspace, on the strided output itself.
        C .= C0
        f(uplo, 'N', R(0.7), A, R(0.5), C, alg)
        @test isequal(O, kept)
        # A NaN output with β = 0.
        Z = view(nan_filled(T, 2n + 2, n + 3), rows, 3:(n + 2))
        @test isequal(f(uplo, 'N', R(0.7), A, zero(R), copy(Z), fill(0xa5, bytes), alg),
                      by_blocks((s, b, X) -> f(uplo, 'N', R(0.7), A[:, s], b, X, ref), k,
                                kc, zero(R), copy(Z)))
    end
    # Columns a multiple of 1024 bytes apart pack in the range, from 32
    # steps and the rows of the rule, with a workspace of the packed
    # blocks, with the same bits.
    lda = IB.RANK_K_TRIANGLE_CONFLICT_BYTES ÷ sizeof(T)
    rows = IB.rank_k_conflict_rows(T)
    wide = ordered_bysize(unpacked, 1:lda)
    for (n, k) in ((rows - 1, 40), (rows, 31), (rows, 32), (rows + 9, 45))
        A = view(test_randn(rng, T, lda, k), 2:(n + 1), :)
        C0 = test_randn(rng, T, n, n)
        bytes = IB.gemm_workspace_size(T, n, n, k, wide.packed)
        call = (ws, a) -> f('L', 'N', R(0.7), A, R(0.5), copy(C0), ws, a)
        @test (written_bytes(call, bytes, wide) > 0) == (n >= rows && k >= 32)
        @test written_bytes(call, bytes, IB.with_fields(wide; triangle_orders=1:0)) > 0
        @test written_bytes((ws, a) -> f('L', 'N', R(0.7), copy(A), R(0.5), copy(C0), ws, a),
                            bytes, wide) == 0
        @test isequal(call(zeros(UInt8, bytes), wide), f('L', 'N', R(0.7), A, R(0.5),
                                                          copy(C0), wide))
        @test isequal(call(zeros(UInt8, bytes), wide),
                      by_blocks((s, b, X) -> f('L', 'N', R(0.7), A[:, s], b, X, ref), k,
                                kc, R(0.5), copy(C0)))
    end

    # No allocation on the route, with and without a workspace.
    n, k = 26, 19
    A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
    C = test_randn(rng, T, n, n)
    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
    @test IB.runs_triangle(alg, IB.NoTrans(), n)
    tb = T <: Complex ? 'C' : 'T'
    @test measured_bytes(f, 'L', 'N', R(0.7), A, R(0.5), C, ws, alg) == 0
    @test measured_bytes(f, 'U', 'N', R(0.7), A, R(0.5), C, alg) == 0
    @test measured_bytes(IB.syr2k!, 'L', 'N', R(0.7), A, B, R(0.5), C, ws, alg) == 0
    @test measured_bytes(IB.syr2k!, 'L', 'N', R(0.7), A, B, R(0.5), C, alg) == 0
    @test measured_bytes(IB.gemmt!, 'L', 'N', tb, R(0.7), A, B, R(0.5), C, ws, alg) == 0
    @test measured_bytes(IB.gemmt!, 'U', 'N', tb, R(0.7), A, B, R(0.5), C, alg) == 0
    return nothing
end
end

@testitem "triangle orders: constructor, fields of BySize and the route" tags = [:products] setup = [
    TriangleOrderCases,
] begin
    const IB = InnerBLAS
    U, P = IB.Unpacked{4,2,5,2}(), IB.Packed{4,2,5,2}(24, 9, 20)
    z = IB.PackThreshold(0, 0, 0, 0)
    s = IB.TrsmThreshold(z)
    # The positional forms and the keyword form without the keyword hold no
    # order.
    forms = (IB.BySize(U, P, z, z, z), IB.BySize(U, P, z, z, z, s, s),
             IB.BySize(U, P, z, z, z, s, s, z, z), IB.BySize(U, P, z, z, z, s, s, z, z, z),
             IB.BySize(U, P, z, z, z, s, s, z, z, z, IB.GEMM_NO_STRIDES),
             IB.BySize(U, P; a_columns=z, a_rows=z, both=z))
    @test all(alg -> alg.triangle_orders === (1:0), forms)
    @test fieldtype(IB.BySize, :triangle_orders) === UnitRange{Int}
    @test length(Base.unwrap_unionall(IB.BySize).parameters) == 2
    full = forms[5]
    fields = ntuple(i -> getfield(full, i), 11)
    k = IB.BySize(U, P; a_columns=z, a_rows=z, both=z, trsm=s, trsm_transposed=s,
                  triangle_orders=Int8(3):Int8(26))
    @test k.triangle_orders === (3:26)
    @test typeof(k) === typeof(full)
    @test IB.BySize(fields...; triangle_orders=3:26) === k
    @test typeof(full)(fields...; triangle_orders=3:26) === k
    @test IB.BySize(fields...; triangle_orders=Base.OneTo(9)).triangle_orders === (1:9)
    @test IB.BySize(fields...; triangle_orders=5:2).triangle_orders === (5:4)
    @test ordered_bysize(U, 4:typemax(Int)).triangle_orders === (4:typemax(Int))
    huge = big(2)^70
    for bad in (0:5, -3:-1, big(1):huge, -huge:big(1), 0:-1)
        @test_throws ArgumentError IB.BySize(fields...; triangle_orders=bad)
        @test_throws ArgumentError IB.with_fields(full; triangle_orders=bad)
    end
    @test_throws TypeError IB.BySize(fields...; triangle_orders=5)
    @test_throws TypeError IB.BySize(fields...; triangle_orders=1:2:9)
    @test Core.eval(@__MODULE__, Meta.parse(repr(k))) === k
    @test Core.eval(@__MODULE__, Meta.parse(repr(full))) === full
    @test !occursin("triangle_orders", repr(full))
    @test occursin("triangle_orders = 3:26", sprint(show, MIME"text/plain"(), k))

    # The copies with other fields keep the orders.
    @test IB.with_fields(k) === k
    @test IB.with_fields(k; triangle_orders=1:0) === IB.with_fields(full; trsm=s) === full
    t = IB.TrsmThreshold(IB.PackThreshold(1, 2, 3, 4))
    @test IB.with_trsm(k, (t, s)).triangle_orders === (3:26)
    U2, P2 = IB.Unpacked{4,1,3,1}(), IB.Packed{4,1,3,1}(8, 9, 6)
    d = IB.with_drivers(k, U2, P2)
    @test (d.unpacked, d.packed, d.triangle_orders) === (U2, P2, 3:26)

    # No algorithm of the package holds an order.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test isempty(IB.default_gemm(T).triangle_orders)
        trsm = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test isempty(trsm.left.triangle_orders) && isempty(trsm.right.triangle_orders)
        for file in (:avx2, :avx512, :neon), p in (IB.gemm_profile(T, file),)
            @test isempty(p.bysize.triangle_orders)
            @test isempty(p.trsm.left.triangle_orders) && isempty(p.trsm.right.triangle_orders)
        end
    end

    # The tile of the route: the first tile of `:avx512` of the element type
    # takes the narrow tile with its vectors and its row block, whatever its
    # spans, and every other tile is its own: the other candidates of the
    # register files, the default tile, the narrow tile, and the first tile
    # of another element type.
    types = (Float32, Float64, ComplexF32, ComplexF64)
    for T in types
        first_tile = family_tile(T)
        W, VR, NR, KU, KB = typeof(first_tile).parameters
        @test IB.triangle_tile(first_tile, T) === narrow_tile(T)
        @test IB.triangle_tile(IB.Unpacked{W,VR,NR,KU,KB}(; row_span=77, column_span=5), T) ===
              narrow_tile(T)
        @test IB.triangle_tile(IB.Unpacked{W,VR,NR,KU,1}(), T) ===
              typeof(narrow_tile(T)).name.wrapper{W,T <: Complex ? 1 : 3,8,1,1}()
        @test only(Base.return_types(IB.triangle_tile, (typeof(first_tile), Type{T}))) ===
              typeof(narrow_tile(T))
        own = Any[narrow_tile(T), IB.default_gemm(T).unpacked]
        for file in keys(IB.GEMM_TILES), tile in IB.gemm_tiles(T, file)
            alg = first(IB.profile_algorithms(T, tile, IB.gemm_row_block_bytes(T, file)))
            alg === first_tile || push!(own, alg)
        end
        for alg in own
            @test IB.triangle_tile(alg, T) === alg
            @test only(Base.return_types(IB.triangle_tile, (typeof(alg), Type{T}))) === typeof(alg)
        end
        for S in types
            S === T || @test IB.triangle_tile(first_tile, S) === first_tile
        end
        @test IB.triangle_tile(first_tile, BigFloat) === first_tile
    end

    # The route: op(A) = A and an order of the range.
    alg = ordered_bysize(U, 3:26)
    for n in (0, 1, 2, 3, 4, 26, 27, 1000)
        @test IB.runs_triangle(alg, IB.NoTrans(), n) == (3 <= n <= 26)
        @test !IB.runs_triangle(alg, IB.Trans(), n)
        @test !IB.runs_triangle(alg, IB.ConjTrans(), n)
        @test !IB.runs_triangle(ordered_bysize(U, 1:0), IB.NoTrans(), n)
    end
    # In the range a call packs for operands without unit-stride columns and
    # for columns a multiple of `RANK_K_TRIANGLE_CONFLICT_BYTES` apart, when
    # the workspace holds the packed blocks; the stride of the rule is that
    # of the products outside the range.
    @test IB.RANK_K_TRIANGLE_CONFLICT_BYTES == IB.RANK_K_CONFLICT_BYTES == 1024
    n, kk = 24, 40
    C = zeros(n, n)
    big_ws = zeros(UInt8, 1 << 20)
    dense = zeros(n, kk)
    apart = view(zeros(128, kk), 1:n, :)
    near = view(zeros(129, kk), 1:n, :)
    stepped = view(zeros(2n, kk), 1:2:(2n), :)
    packs(A, ws) = IB.triangle_packs(alg, ws, IB.NoTrans(), A, A, C, n, kk)
    @test !packs(dense, big_ws) && !packs(near, big_ws)
    @test packs(apart, big_ws) && packs(stepped, big_ws)
    @test !packs(apart, zeros(UInt8, 8)) && !packs(stepped, zeros(UInt8, 8))
    @test !IB.triangle_packs(alg, big_ws, IB.NoTrans(), view(zeros(128, 31), 1:n, :),
                             view(zeros(128, 31), 1:n, :), C, n, 31)
    # The stride of the conflict rule is an argument.
    A2 = view(zeros(256, kk), 1:n, :)
    A4 = view(zeros(512, kk), 1:n, :)
    conflicts(A, bytes...) = IB.packs_conflicting(alg, big_ws, IB.NoTrans(), A, n, kk, bytes...)
    @test conflicts(apart) && conflicts(A2) && conflicts(A4) && !conflicts(near)
    @test conflicts(apart, 1024) && !conflicts(apart, 2048) && !conflicts(apart, 4096)
    @test conflicts(A2, 2048) && !conflicts(A2, 4096) && conflicts(A4, 4096)
end

@testitem "triangle orders: syrk!, herk!, gemmt!, syr2k! and her2k! keep the bits and the workspace" tags = [
    :products, :allocation,
] setup = [TestUtils, BlockRuleCases, TriangleOrderCases] begin
    using StableRNGs
    assert_fp_environment()
    rng = StableRNG(2512)
    tools = (; test_randn, nan_filled, measured_bytes, written_bytes)
    # The default tile of each type, whose drivers are in the package image,
    # and the first tile of `:avx512` for one real and one complex type.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        check_triangle_orders(rng, T, InnerBLAS.default_gemm(T).unpacked, tools)
        T in (Float64, ComplexF32) || continue
        check_triangle_orders(rng, T, family_tile(T), tools)
        # The routed calls ran the narrow tile, and the calls outside the
        # range the tile of the algorithm.
        @test typeof(narrow_tile(T)) in driver_tiles()
        @test typeof(family_tile(T)) in driver_tiles()
    end
end

@testitem "triangle orders: the products keep the bits with the :avx512 tiles of Float32 and ComplexF64" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, BlockRuleCases, TriangleOrderCases] begin
    using StableRNGs
    assert_fp_environment()
    rng = StableRNG(2515)
    tools = (; test_randn, nan_filled, measured_bytes, written_bytes)
    for T in (Float32, ComplexF64)
        check_triangle_orders(rng, T, family_tile(T), tools)
        @test typeof(narrow_tile(T)) in driver_tiles()
        @test typeof(family_tile(T)) in driver_tiles()
    end
end

@testitem "triangle orders: profiles with Fast, potrf! and the weighted products keep the bits" tags = [
    :products, :allocation,
] setup = [TestUtils, BlockRuleCases, TriangleOrderCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2513)
    # A profile of the tiles of `:avx512` whose `BySize` holds orders, used
    # directly and through Fast, with and without a workspace: the bits of
    # the profile without orders, which packs the product, in two blocks of
    # `kc` steps, and no allocation.
    for T in (Float64, ComplexF32)
        R = real(T)
        base = IB.gemm_profile(T, :avx512)
        bysize = IB.with_fields(base.bysize; triangle_orders=64:300)
        p = IB.GemmProfile(:measured, base.unpacked, base.packed, bysize, base.trsm)
        @test typeof(p) === typeof(base)
        n, k = 260, base.packed.kc + 45
        A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, n, n)
        f = T <: Complex ? IB.herk! : IB.syrk!
        tb = T <: Complex ? 'C' : 'T'
        for (alg, plain_alg) in ((p.bysize, base.bysize), (IB.Fast(p), IB.Fast(base)))
            bytes = IB.syrk_workspace_size(T, n, k, alg)
            @test bytes == IB.syrk_workspace_size(T, n, k, plain_alg) > 0
            ws = zeros(UInt8, bytes)
            call = (ws, a) -> f('L', 'N', R(0.7), A, R(0.5), copy(C0), ws, a)
            @test written_bytes(call, bytes, alg) == 0 < written_bytes(call, bytes, plain_alg)
            for uplo in ('U', 'L')
                C = f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), ws, alg)
                @test isequal(C, f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), ws, plain_alg))
                @test isequal(C, f(uplo, 'N', R(0.7), A, R(0.5), copy(C0), alg))
                @test isequal(C, by_blocks((s, b, X) -> f(uplo, 'N', R(0.7), A[:, s], b, X,
                                                          IB.Reference()), k, base.packed.kc,
                                           R(0.5), copy(C0)))
                C = IB.syr2k!(uplo, 'N', R(0.7), A, B, R(0.5), copy(C0), ws, alg)
                @test isequal(C, IB.syr2k!(uplo, 'N', R(0.7), A, B, R(0.5), copy(C0), ws,
                                           plain_alg))
                C = IB.gemmt!(uplo, 'N', tb, R(0.7), A, B, R(0.5), copy(C0), ws, alg)
                @test isequal(C, IB.gemmt!(uplo, 'N', tb, R(0.7), A, B, R(0.5), copy(C0), ws,
                                           plain_alg))
            end
            C = copy(C0)
            @test measured_bytes(f, 'L', 'N', R(0.7), A, R(0.5), C, ws, alg) == 0
            @test measured_bytes(IB.syr2k!, 'L', 'N', R(0.7), A, B, R(0.5), C, ws, alg) == 0
            @test measured_bytes(IB.gemmt!, 'L', 'N', tb, R(0.7), A, B, R(0.5), C, ws, alg) == 0
        end
    end
    # The trailing updates of a blocked `potrf!` and the weighted products
    # that run `gemmt!` on a weighted copy take the route of their `BySize`.
    for T in (Float64, ComplexF64)
        R = real(T)
        d = IB.default_gemm(T)
        ordered = IB.with_fields(d; triangle_orders=1:typemax(Int))
        default = IB.default_algorithm(IB.potrf!, zeros(T, 0, 0))
        n = 90
        G = test_randn(rng, T, n, n)
        S = G * G' + n * one(G)
        for uplo in ('L', 'U')
            plain_alg = IB.Blocked(16, d, default.solve)
            alg = IB.Blocked(16, ordered, default.solve)
            bytes = IB.potrf_workspace_size(T, n, alg)
            @test bytes == IB.potrf_workspace_size(T, n, plain_alg)
            r, info = IB.potrf!(uplo, copy(S), zeros(UInt8, bytes), alg)
            e, einfo = IB.potrf!(uplo, copy(S), zeros(UInt8, bytes), plain_alg)
            @test info == einfo == 0 && isequal(r, e)
        end
        k = 40
        A, w = test_randn(rng, T, n, k), R.(test_randn(rng, Float64, k))
        C0 = test_randn(rng, T, n, n)
        bytes = IB.syrkw_workspace_size(T, n, k, ordered)
        @test bytes == IB.syrkw_workspace_size(T, n, k, d)
        @test isequal(IB.syrkw!('L', 'N', R(0.7), A, w, R(0.5), copy(C0), zeros(UInt8, bytes),
                                ordered),
                      IB.syrkw!('L', 'N', R(0.7), A, w, R(0.5), copy(C0), zeros(UInt8, bytes), d))
    end
end
