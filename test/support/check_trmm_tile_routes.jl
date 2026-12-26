# The routes of the complex left products that pack by the tile of the
# `:avx512` profile of `T` (`TRMM_LEFT_TILE_PACK`), for the test items of
# `trmm!`: each shape `(m, n, flags)` with both triangles and the flags of
# op(A) of `flags`, on both architectures by argument and by the public calls
# of the host, with the bits of the reference order, the workspace of the
# query, one byte less and none. The item that includes this file has the
# names of `TestUtils` and `TrmmCases`.
using InnerBLAS
const IB = InnerBLAS

function check_trmm_tile_routes(rng, ::Type{T}, shapes) where {T}
    p = IB.gemm_profile(T, :avx512)
    q = p.packed
    th = IB.type_entry(IB.TRMM_LEFT_TILE_PACK, T)
    tt, tn, ts = th.transposed, th.thin, th.stored
    packs_stored(m, n) = m >= ts && 4n >= m
    packs_transposed(m, n) = m >= tt && (m >= tn ? 4n >= m : n >= m)
    packs_flag(fa, m, n) = fa isa IB.NoTrans ? packs_stored(m, n) : packs_transposed(m, n)
    for (m, n, flags) in shapes, uplo in ('U', 'L'), trans in flags
        diag = rand(rng, ('U', 'N'))
        α = rand(rng, trmm_scalars(T))
        A, B = trmm_operands(rng, T, 'L', uplo, diag, m, n)
        fa = IB.op_flag(trans, T)
        reference = trmm_reference('L', uplo, trans, diag, α, A, B)
        for arch in (:x86_64, :aarch64), alg in (p.bysize, IB.Fast(p))
            run(Bc, w) = IB.trmm_checked!(true, uplo == 'U', fa, diag == 'U', α, A, Bc, w,
                                          alg, Val(arch))
            packs = IB.trmm_packs_some(q, T, true, m, n, arch)
            @test packs == (arch === :x86_64 &&
                            (packs_stored(m, n) || packs_transposed(m, n)))
            bytes = IB.trmm_workspace_bytes(T, 'L', m, n, alg, arch)
            @test bytes == (packs ? IB.trmm_workspace_size(
                T, 'L', m, n, IB.trmm_packed_algorithm(p.bysize, T, true, m, n)) : 0)
            @test bits_equal(run(copy(B), nothing), reference)
            buffer = fill(0xa5, bytes + 2)
            ws = view(buffer, 2:(bytes + 1))
            @test bits_equal(run(copy(B), ws), reference)
            @test buffer[1] == buffer[end] == 0xa5
            # The packed driver writes the workspace; the unpacked
            # routes leave it.
            @test any(!=(0xa5), ws) == (packs && packs_flag(fa, m, n))
            packs || continue
            # The workspace is required at these sizes for every flag,
            # since the query has none.
            Bc = copy(B)
            @test_throws ArgumentError run(Bc, zeros(UInt8, bytes - 1))
            @test bits_equal(Bc, B)
        end
        # The public calls on the host, with a workspace and with that
        # of the task, which `Fast` takes at these sizes.
        for alg in (p.bysize, IB.Fast(p))
            ws = zeros(UInt8, IB.trmm_workspace_size(T, 'L', m, n, alg))
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, α, A, copy(B), ws, alg),
                             reference)
            @test bits_equal(IB.trmm!('L', uplo, trans, diag, α, A, copy(B), alg), reference)
        end
        @test IB.takes_task_workspace(IB.trmm!, IB.Fast(p), ('L', m, n), A, B)
        m == tt + 1 || continue
        # Strided operands and views take the unpacked routes.
        bytes = IB.trmm_workspace_bytes(T, 'L', m, n, p.bysize, :x86_64)
        ws = zeros(UInt8, bytes)
        for (_, Av) in matrix_variants(A)
            @test bits_equal(IB.trmm_checked!(true, uplo == 'U', fa, diag == 'U', α, Av,
                                              copy(B), ws, p.bysize, Val(:x86_64)),
                             reference)
        end
        for (_, Bv) in matrix_variants(B)
            @test bits_equal(collect(IB.trmm_checked!(true, uplo == 'U', fa, diag == 'U', α,
                                                      A, Bv, ws, p.bysize, Val(:x86_64))),
                             reference)
        end
    end
    return nothing
end
