# Tests of the field `triangle_orders` of `BySize`: the constructor and the
# copies, the predicates of the route, the bits of the products on a
# triangle with a range of orders against the same algorithm without one and
# against the reference kernel on the blocks of `kc` steps, the workspace
# queries, which the range leaves unchanged, and allocation.

@testsetup module TriangleOrderCases
using InnerBLAS, Test
const IB = InnerBLAS
export family_tile, narrow_tile, driver_tiles, ordered_bysize, by_blocks, check_triangle_orders,
       check_profile_orders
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
    # Columns 3072 bytes apart pack in the range, from 32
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
# A copy of the profile `p` whose `bysize` holds no order.
without_orders(p::IB.GemmProfile, file::Symbol=p.register_file) =
    IB.GemmProfile(file, p.unpacked, p.packed, IB.with_fields(p.bysize; triangle_orders=1:0),
                   p.trsm)
# Whether `syrk!` or `herk!` with a dense `A` of `n` rows and `k` columns and
# a workspace of `bytes` bytes packs under the algorithm `alg`: outside the
# orders of the algorithm by the threshold or for columns a multiple of 1024
# bytes apart, in them for such columns at least 3072 bytes apart.
function dense_packs(alg::IB.BySize, ::Type{T}, n::Int, k::Int, bytes::Int) where {T}
    conflict = k >= 32 && n >= IB.rank_k_conflict_rows(T) && (n * sizeof(T)) % 1024 == 0 &&
               bytes >= IB.gemm_workspace_size(T, n, n, k, alg.packed)
    n in alg.triangle_orders && return conflict && n * sizeof(T) >= 3072
    return IB.rank_k_driver_packs(alg, T, IB.NoTrans(), IB.NoTrans(), n, k) || conflict
end
# The checks of the `:avx512` profile of element type `T`, whose `BySize`
# holds the orders of `TRIANGLE_ORDERS`: at the ends of the range, at an
# order inside and at the orders next to it, with fewer steps than `kc` and
# with more, every product on a triangle against the profile without
# orders and, for the `BySize`, against the reference kernel on the blocks
# of `kc` steps; the profile under Fast, with the register file of the
# table and as a measured profile; views, strides and a NaN output; the
# workspace queries; allocation.
function check_profile_orders(rng, @nospecialize(T), tools)
    (; test_randn, nan_filled, measured_bytes, written_bytes) = tools
    ref = IB.Reference()
    R = real(T)
    p = IB.gemm_profile(T, :avx512)
    orders = p.bysize.triangle_orders
    @test orders === IB.triangle_orders(T, :avx512) && length(orders) > 2
    lo, hi = first(orders), last(orders)
    measured = IB.GemmProfile(:measured, p.unpacked, p.packed, p.bysize, p.trsm)
    pairs = ((p.bysize, without_orders(p).bysize), (IB.Fast(p), IB.Fast(without_orders(p))),
             (IB.Fast(measured), IB.Fast(without_orders(measured))))
    kc = p.packed.kc
    herm = T <: Complex
    f, f2 = herm ? (IB.herk!, IB.her2k!) : (IB.syrk!, IB.syr2k!)
    tb = herm ? 'C' : 'T'
    α, β = R(0.7), R(0.5)
    shapes = ((lo, 37), (hi, 37), ((lo + hi) ÷ 2 + 1, kc + 3), (hi + 1, 37), (hi + 1, kc + 3),
              (lo - 1, 37))
    for (n, k) in shapes, uplo in ('L', 'U')
        n > 0 || continue
        (uplo == 'U' && k > kc && n > hi) && continue
        A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
        C0 = test_randn(rng, T, n, n)
        for (i, (alg, plain)) in enumerate(pairs)
            bytes = IB.syrk_workspace_size(T, n, k, alg)
            @test bytes == IB.syrk_workspace_size(T, n, k, plain)
            @test IB.syr2k_workspace_size(T, n, k, alg) ==
                  IB.syr2k_workspace_size(T, n, k, plain) <= bytes
            @test IB.gemmt_workspace_size(T, n, k, alg) ==
                  IB.gemmt_workspace_size(T, n, k, plain) <= bytes
            ws = fill(0xa5, bytes)
            C = f(uplo, 'N', α, A, β, copy(C0), ws, alg)
            @test isequal(C, f(uplo, 'N', α, A, β, copy(C0), ws, plain))
            @test isequal(C, f(uplo, 'N', α, A, β, copy(C0), alg))
            if i == 1
                call = (ws, a) -> f(uplo, 'N', α, A, β, copy(C0), ws, a)
                packs, plain_packs = dense_packs(alg, T, n, k, bytes), dense_packs(plain, T, n, k, bytes)
                @test (written_bytes(call, bytes, alg) > 0) == packs
                @test (written_bytes(call, bytes, plain) > 0) == plain_packs
                @test packs == (!(n in orders) && plain_packs)
                @test isequal(C, by_blocks((s, b, X) -> f(uplo, 'N', α, A[:, s], b, X, ref),
                                           k, kc, β, copy(C0)))
            end
            C = f2(uplo, 'N', herm ? T(α, 1) : α, A, B, β, copy(C0), ws, alg)
            @test isequal(C, f2(uplo, 'N', herm ? T(α, 1) : α, A, B, β, copy(C0), ws, plain))
            @test isequal(C, f2(uplo, 'N', herm ? T(α, 1) : α, A, B, β, copy(C0), alg))
            for flag in (tb, 'N')
                X = flag == 'N' ? test_randn(rng, T, k, n) : B
                C = IB.gemmt!(uplo, 'N', flag, α, A, X, β, copy(C0), ws, alg)
                @test isequal(C, IB.gemmt!(uplo, 'N', flag, α, A, X, β, copy(C0), ws, plain))
                @test isequal(C, IB.gemmt!(uplo, 'N', flag, α, A, X, β, copy(C0), alg))
                i == 1 && k <= kc &&
                    @test isequal(C, IB.gemmt!(uplo, 'N', flag, α, A, X, β, copy(C0), ref))
            end
        end
    end

    # Operands in larger matrices at an order of the range. With a workspace
    # of the packed blocks, columns of `A` 3072 and 4096 bytes apart, also in
    # reversed order, and
    # rows with a step pack; columns 1024 and 2048 bytes apart and a larger
    # leading dimension run the unpacked driver, and the profile without
    # orders packs at every multiple of 1024 bytes. The output lies in a
    # NaN-filled matrix with β = 0.
    alg, plain = pairs[1]
    k = 40
    near = 1024 ÷ sizeof(T)
    n = min(hi, near)
    @test n in orders && n >= IB.rank_k_conflict_rows(T)
    bytes = max(IB.syrk_workspace_size(T, n, k, alg), IB.gemm_workspace_size(T, n, n, k, p.packed))
    fast_bytes = max(bytes, IB.syrk_workspace_size(T, n, k, pairs[2][1]))
    by_threshold = IB.rank_k_driver_packs(plain, T, IB.NoTrans(), IB.NoTrans(), n, k)
    views = ((view(test_randn(rng, T, near, k), 1:n, :), false, true),
             (view(test_randn(rng, T, 2 * near, k), 1:n, :), false, true),
             (view(test_randn(rng, T, 3 * near, k), 1:n, :), true, true),
             (view(test_randn(rng, T, 4 * near, k), 1:n, :), true, true),
             (view(test_randn(rng, T, 2 * near, k), 1:n, k:-1:1), false, true),
             (view(test_randn(rng, T, 4 * near, k), 1:n, k:-1:1), true, true),
             (view(test_randn(rng, T, n + 5, k + 2), 3:(n + 2), 2:(k + 1)), false, by_threshold),
             (view(test_randn(rng, T, 2n, k), 1:2:(2n), :), true, true))
    for (A, packs, plain_packs) in views, uplo in ('L', 'U')
        O = nan_filled(T, n + 3, n + 2)
        Z = view(O, 2:(n + 1), 2:(n + 1))
        expected = by_blocks((s, b, X) -> f(uplo, 'N', α, A[:, s], b, X, ref), k, kc, zero(R),
                             nan_filled(T, n, n))
        call = (ws, a) -> f(uplo, 'N', α, A, zero(R), copy(Z), ws, a)
        @test (written_bytes(call, bytes, alg) > 0) == packs
        @test (written_bytes(call, bytes, plain) > 0) == plain_packs
        @test isequal(call(fill(0x5a, bytes), alg), expected)
        @test isequal(call(fill(0x5a, bytes), plain), expected)
        f(uplo, 'N', α, A, zero(R), Z, alg)
        @test isequal(Z, expected)
        Z .= T(NaN)
        @test all(isnan, O)
        @test isequal(f(uplo, 'N', α, A, zero(R), copy(Z), fill(0x5a, fast_bytes), pairs[2][1]),
                      f(uplo, 'N', α, A, zero(R), copy(Z), fill(0x5a, fast_bytes), pairs[2][2]))
    end

    # No allocation at an order of the range.
    n, k = hi, 37
    A, B = test_randn(rng, T, n, k), test_randn(rng, T, n, k)
    C = test_randn(rng, T, n, n)
    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, alg))
    @test measured_bytes(f, 'L', 'N', α, A, β, C, ws, alg) == 0
    @test measured_bytes(f, 'U', 'N', α, A, β, C, alg) == 0
    @test measured_bytes(f2, 'L', 'N', α, A, B, β, C, ws, alg) == 0
    @test measured_bytes(f2, 'U', 'N', α, A, B, β, C, alg) == 0
    @test measured_bytes(IB.gemmt!, 'L', 'N', tb, α, A, B, β, C, ws, alg) == 0
    @test measured_bytes(IB.gemmt!, 'U', 'N', tb, α, A, B, β, C, alg) == 0
    fast = pairs[2][1]
    ws = zeros(UInt8, IB.syrk_workspace_size(T, n, k, fast))
    @test measured_bytes(f, 'L', 'N', α, A, β, C, ws, fast) == 0
    @test measured_bytes(IB.gemmt!, 'L', 'N', tb, α, A, B, β, C, ws, fast) == 0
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
    for bad in (0:5, -3:-1, big(1):huge, -huge:big(1), 0:-1, true:true, false:true,
                5, 1:2:9, nothing)
        @test_throws ArgumentError IB.BySize(fields...; triangle_orders=bad)
        @test_throws ArgumentError typeof(full)(fields...; triangle_orders=bad)
        @test_throws ArgumentError IB.BySize(U, P; a_columns=z, a_rows=z, both=z,
                                              triangle_orders=bad)
        @test_throws ArgumentError IB.with_fields(full; triangle_orders=bad)
    end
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

    # The default algorithms and the algorithms of `trsm!` hold no order, and
    # the `BySize` of a profile holds the orders of the table.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test isempty(IB.default_gemm(T).triangle_orders)
        trsm = IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0))
        @test isempty(trsm.left.triangle_orders) && isempty(trsm.right.triangle_orders)
        for file in (:avx2, :avx512, :neon), p in (IB.gemm_profile(T, file),)
            @test p.bysize.triangle_orders === IB.triangle_orders(T, file)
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
    # the workspace holds the packed blocks; the least stride of the rule is
    # three times the stride of the rule outside the range.
    @test IB.RANK_K_TRIANGLE_CONFLICT_BYTES == 3 * IB.RANK_K_CONFLICT_BYTES == 3072
    n, kk = 24, 40
    C = zeros(n, n)
    big_ws = zeros(UInt8, 1 << 20)
    dense = zeros(n, kk)
    apart = view(zeros(512, kk), 1:n, :)
    near = view(zeros(513, kk), 1:n, :)
    stepped = view(zeros(2n, kk), 1:2:(2n), :)
    A1 = view(zeros(128, kk), 1:n, :)
    A2 = view(zeros(256, kk), 1:n, :)
    A3 = view(zeros(384, kk), 1:n, :)
    A8 = view(zeros(1024, kk), 1:n, :)
    packs(A, ws) = IB.triangle_packs(alg, ws, IB.NoTrans(), A, A, C, n, kk)
    @test !packs(dense, big_ws) && !packs(near, big_ws)
    @test !packs(A1, big_ws) && !packs(A2, big_ws) && packs(A3, big_ws)
    @test packs(apart, big_ws) && packs(A8, big_ws) && packs(stepped, big_ws)
    # Columns in reversed order count by the distance of their addresses.
    reversed(rows) = view(zeros(rows, kk), 1:n, kk:-1:1)
    @test stride(reversed(512), 2) == -512
    @test !packs(reversed(128), big_ws) && !packs(reversed(256), big_ws)
    @test packs(reversed(384), big_ws) && packs(reversed(512), big_ws)
    @test packs(reversed(1024), big_ws) && !packs(reversed(513), big_ws)
    @test !packs(apart, zeros(UInt8, 8)) && !packs(stepped, zeros(UInt8, 8))
    @test !IB.triangle_packs(alg, big_ws, IB.NoTrans(), view(zeros(512, 31), 1:n, :),
                             view(zeros(512, 31), 1:n, :), C, n, 31)
    # Outside the range the rule packs every multiple of 1024 bytes.
    conflicts(A) = IB.packs_conflicting(alg, big_ws, IB.NoTrans(), A, n, kk)
    @test conflicts(A1) && conflicts(A2) && conflicts(A3) && conflicts(apart) && !conflicts(near)
    @test conflicts(reversed(128)) && conflicts(reversed(512)) && !conflicts(reversed(513))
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

@testitem "triangle orders: the :avx512 profiles of Float64 and ComplexF32, potrf! and the weighted products keep the bits" tags = [
    :products, :allocation,
] setup = [TestUtils, BlockRuleCases, TriangleOrderCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2513)
    tools = (; test_randn, nan_filled, measured_bytes, written_bytes)
    # The profiles of the table with their orders, directly and through
    # Fast. The routed calls run the narrow tile.
    for T in (Float64, ComplexF32)
        check_profile_orders(rng, T, tools)
        @test typeof(narrow_tile(T)) in driver_tiles()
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

@testitem "triangle orders: the :avx512 profiles of Float32 and ComplexF64 keep the bits" tags = [
    :sweep, :products, :allocation,
] setup = [TestUtils, BlockRuleCases, TriangleOrderCases] begin
    using Random, StableRNGs
    assert_fp_environment()
    rng = StableRNG(2516)
    tools = (; test_randn, nan_filled, measured_bytes, written_bytes)
    for T in (Float32, ComplexF64)
        check_profile_orders(rng, T, tools)
        @test typeof(narrow_tile(T)) in driver_tiles()
    end
end

@testitem "triangle orders: the table, the accessor and the keyword of the profiles" tags = [:products] begin
    const IB = InnerBLAS
    types = (Float32, Float64, ComplexF32, ComplexF64)
    @test keys(IB.TRIANGLE_ORDERS) == (:default, keys(IB.GEMM_TILES)...)
    fitted = (Float32=128:240, Float64=120:264, ComplexF32=24:48, ComplexF64=24:64)
    for file in keys(IB.TRIANGLE_ORDERS), T in types
        orders = IB.triangle_orders(T, file)
        @test orders === getfield(IB.TRIANGLE_ORDERS[file], Symbol(T))
        # The measured orders are those of the first tile of `:avx512`.
        @test orders === (file === :avx512 ? getfield(fitted, Symbol(T)) : (1:0))
        p = IB.gemm_profile(T, file)
        @test p.bysize.triangle_orders === orders
        @test isempty(orders) || IB.first_avx512_tile(p.unpacked, T)
        @test isempty(p.trsm.left.triangle_orders) && isempty(p.trsm.right.triangle_orders)
        # The orders change no workspace query.
        plain = IB.with_fields(p.bysize; triangle_orders=1:0)
        for n in (1, 24, 64, 128, 240, 264, 265, 600), k in (1, 37, 300)
            @test IB.syrk_workspace_size(T, n, k, p.bysize) ==
                  IB.syrk_workspace_size(T, n, k, plain)
            @test IB.gemmt_workspace_size(T, n, k, p.bysize) ==
                  IB.gemmt_workspace_size(T, n, k, plain)
        end
    end
    @test_throws ArgumentError IB.triangle_orders(Float64, :sse)
    @test_throws ArgumentError IB.triangle_orders(Float16, :default)
    @test isempty(IB.default_gemm(Float64).triangle_orders)

    # The keyword of the profiles replaces the entry and changes nothing else.
    for T in types, file in (:default, :avx512)
        base = IB.gemm_profile(T, file)
        p = IB.gemm_profile(T, file; triangle_orders=Int8(5):Int8(9))
        @test p.bysize === IB.with_fields(base.bysize; triangle_orders=5:9)
        @test (p.unpacked, p.packed, p.trsm) === (base.unpacked, base.packed, base.trsm)
        @test typeof(p) === typeof(base)
        q = IB.gemm_profile(T, file; a_block_bytes=64 * 1024, triangle_orders=1:0)
        small = IB.gemm_profile(T, file; a_block_bytes=64 * 1024)
        @test q.bysize === IB.with_fields(small.bysize; triangle_orders=1:0)
        @test small.bysize.triangle_orders === base.bysize.triangle_orders
    end
    for bad in (0:5, 5, 1:2:9, nothing, big(1):big(2)^70, true:true, false:true)
        @test_throws ArgumentError IB.gemm_profile(Float64, :avx512; triangle_orders=bad)
        @test_throws ArgumentError IB.measure_gemm_profile(Float64; triangle_orders=bad)
    end
    @test IB.gemm_profile(BigFloat, :avx512; triangle_orders=5:9).bysize === IB.Reference()

    # The constructor of a profile sets the orders of `bysize` alone.
    base = IB.gemm_profile(Float64, :neon)
    g, t = IB.gemm_thresholds(Float64, :neon), IB.trsm_thresholds(Float64, :neon)
    left = base.trsm.left.unpacked
    p = IB.GemmProfile(:neon, base.unpacked, base.packed, left, g, t; triangle_orders=3:40)
    @test p.bysize === IB.with_fields(base.bysize; triangle_orders=3:40)
    @test p.trsm === base.trsm
    for bad in (0:3, true:true, 5, 1:2:9, nothing)
        @test_throws ArgumentError IB.GemmProfile(:neon, base.unpacked, base.packed, left,
                                                  g, t; triangle_orders=bad)
    end
    @test_throws ArgumentError IB.with_fields(base.bysize; triangle_orders=true:true)
    # The message names the function that took the range.
    for (call, name) in ((() -> IB.gemm_profile(Float64, :avx512; triangle_orders=0:5),
                          "gemm_profile"),
                         (() -> IB.measure_gemm_profile(Float64; triangle_orders=0:5),
                          "measure_gemm_profile"),
                         (() -> IB.GemmProfile(:neon, base.unpacked, base.packed, left, g, t;
                                               triangle_orders=0:3), "GemmProfile"),
                         (() -> IB.with_fields(base.bysize; triangle_orders=0:3), "BySize"))
        message = try
            call()
            ""
        catch err
            err isa ArgumentError ? err.msg : rethrow()
        end
        @test startswith(message, name * " needs a unit range of Int triangle_orders")
    end

    # A measured profile takes the keyword with every tile. Without it, it
    # holds the entry of its threshold file with the first tile of `:avx512`,
    # the tile of the fit, and no order with every other tile.
    for T in types, file in keys(IB.GEMM_TILES), tile in IB.gemm_tiles(T, file)
        unpacked = first(IB.profile_algorithms(T, tile, IB.row_block_bytes(T, file)))
        fitted_tile = tile == first(IB.gemm_tiles(T, :avx512))
        @test IB.first_avx512_tile(unpacked, T) == fitted_tile
        for thresholds in keys(IB.TRIANGLE_ORDERS)
            orders = IB.measured_triangle_orders(T, thresholds, unpacked)
            @test orders === (fitted_tile ? IB.triangle_orders(T, thresholds) : (1:0))
            @test IB.block_rules(T, thresholds, (;), orders).triangle_orders === orders
            @test IB.block_rules(T, thresholds, (; triangle_orders=3:5), orders).triangle_orders ===
                  (3:5)
        end
    end
    @test IB.measured_triangle_orders(Float64, :avx512, IB.gemm_profile(Float64, :avx512).unpacked) ===
          (120:264)
    @test IB.measured_triangle_orders(ComplexF64, :avx512,
                                      IB.gemm_profile(Float64, :avx512).unpacked) === (1:0)
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1)
    @test m.bysize.triangle_orders === IB.triangle_orders(Float64, :neon) === (1:0)
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   threshold_file=:avx512)
    @test !IB.first_avx512_tile(m.unpacked, Float64)
    @test m.bysize.triangle_orders === (1:0)
    @test m.bysize.rank_k === IB.gemm_profile(Float64, :avx512).bysize.rank_k
    @test IB.triangle_tile(m.unpacked, Float64) === m.unpacked
    m, _ = IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                   threshold_file=:avx512, triangle_orders=7:11)
    @test m.bysize.triangle_orders === (7:11)
    # `tuned_profile` and `Tuned()` store the profile of the measurement and
    # its `BySize` in a slot of the process. A slot of the test holds what
    # the measurement returns, here for a tile that is not the first one; the
    # item "Tuned: the profile is measured once per process" checks the
    # orders of the profile that the host measures, in a process of its own,
    # because a stored profile cannot be replaced.
    slot = IB.ProfileSlot()
    stored = IB.cached_profile!(slot) do
        return first(IB.measure_gemm_profile(Float64; register_files=(:neon,), rounds=1,
                                             threshold_file=:avx512))
    end
    @test stored.bysize.triangle_orders === (1:0) === slot.bysize.triangle_orders
end
