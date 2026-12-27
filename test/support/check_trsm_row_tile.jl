# The row form of a left solve with the tile that a `BySize` states
# (`trsm_row_tile`) for one element type: the bits of the reference through
# the kernel entry with the tile of each architecture branch and through
# the public entry with `Fast()`, for every flag, on the remainders of the
# rows and columns of the tile and around the chunks of the buffers; the
# comparison with BLAS; views; the scalars 1 and 0; and allocation. With
# `entries`, also the public entry with the algorithms of the `:avx512`
# profile, whose drivers are not in the package image and compile for
# minutes. With `edges`, also a `BySize` with the second tile of `:avx512`.
using LinearAlgebra, StableRNGs
const IB = InnerBLAS

row_tile_rows(::IB.RegisterTile{W,R}) where {W,R} = R * W
# Whether a left solve of m × n elements of `T` with the flag `trans` of
# `op(A)` takes the row form with the tile of the profile on x86-64, the
# least count of right-hand sides of the form, and an order of the form
# for the checks of views.
function row_form_shape(::Type{Float32}, trans::Char, m, n)
    rows = IB.TRSM_LEFT_ROWS
    return rows.least <= m <= rows.most && n >= rows.columns
end
row_form_columns(::Type{Float32}) = IB.TRSM_LEFT_ROWS.columns
row_form_order(::Type{Float32}) = 20
function row_form_shape(::Type{Float64}, trans::Char, m, n)
    rows = IB.TRSM_PROFILE_ROWS
    return n >= rows.columns && (trans == 'N' ? m in rows.plain && n <= m : m in rows.transposed)
end
row_form_columns(::Type{Float64}) = IB.TRSM_PROFILE_ROWS.columns
row_form_order(::Type{Float64}) = 100
# The chunk of right-hand sides of the row form with `tile` at order `m`.
function row_form_chunk(::Type{T}, tile, m) where {T}
    lanes = 64 ÷ sizeof(T)
    step = IB.row_chunk_step(tile, T)
    _, middle, large = IB.TRSM_LEFT_ROW_BYTES .÷ sizeof(T)
    chunk = (middle ÷ m) ÷ step * step
    return chunk >= max(2lanes, row_tile_rows(tile)) ? chunk : (large ÷ m) ÷ step * step
end
@noinline solve_allocated(uplo, trans, diag, α, A, B, ws, alg) =
    @allocated IB.trsm!('L', uplo, trans, diag, α, A, B, ws, alg)
@noinline function rows_allocated(tile, fa, α::T, A::Matrix{T}, B::Matrix{T}) where {T}
    flags = IB.TrsmFlags(Val(true), IB.op_lower(true, fa), false)
    return @allocated IB.trsm_rows!(tile, flags, fa, α, A, B, size(B)...)
end

function check_trsm_row_tile(::Type{T}, orders; entries::Bool=false,
                             edges::Bool=false) where {T}
    rng = StableRNG(13)
    p = IB.gemm_profile(T, :avx512)
    left = IB.trsm_side_algorithm(p.trsm, Val(true))
    wide = IB.trsm_row_tile(left.packed, T, Val(:x86_64))
    narrow = IB.trsm_row_tile(left.packed, T, Val(:aarch64))
    @test wide === IB.register_tile(p.packed)
    @test narrow === IB.default_row_tile(T)
    least = row_form_columns(T)
    full = row_tile_rows(wide)
    @test IB.row_chunk_step(wide, T) == full
    @test IB.row_chunk_step(narrow, T) == 64 ÷ sizeof(T)
    lanes = 64 ÷ sizeof(T)
    small = IB.TRSM_LEFT_ROW_BYTES[1] ÷ sizeof(T)
    algs = entries ? (p.trsm, left, IB.Fast(p), IB.Fast()) : (IB.Fast(),)
    # The kernel entry with a tile.
    function rows!(tile, uplo, trans, diag, α, A, B)
        fa = IB.op_flag(trans, T)
        flags = IB.TrsmFlags(Val(true), IB.op_lower(uplo == 'U', fa), diag == 'U')
        IB.trsm_rows!(tile, flags, fa, IB.convert_scalar(:trsm!, :α, T, α), A, B, size(B)...)
        return B
    end
    for m in orders
        # The counts around the chunks of both tiles: the chunk of the tile
        # of the profile holds whole tiles, that of the default tile whole
        # vectors.
        chunk, other = row_form_chunk(T, wide, m), row_form_chunk(T, narrow, m)
        @test chunk % full == 0 && chunk >= full
        counts = [least, least + 1, full - 1, full, full + 1, full + lanes + 3, small ÷ m,
                  small ÷ m + 1, chunk - 1, chunk, chunk + 1, 2chunk + 5, other + 1]
        for n in unique(filter(>=(least), counts))
            A = randn(rng, T, m, m) ./ T(2m) + I
            B = randn(rng, T, m, n)
            for (i, (uplo, trans, diag)) in
                enumerate(Iterators.product(('L', 'U'), ('N', 'T', 'C'), ('N', 'U')))

                α = isodd(i) ? T(0.5) : one(T)
                T === Float32 &&
                    @test IB.left_row_form(IB.TrsmFlags(Val(true), true, false), T, B, m, n) ==
                          row_form_shape(T, trans, m, n)
                T === Float64 &&
                    @test IB.profile_row_form(left.packed, Val(:x86_64),
                                              IB.TrsmFlags(Val(true), true, false),
                                              IB.op_flag(trans, T), T, B, m, n) ==
                          row_form_shape(T, trans, m, n)
                ref = IB.trsm!('L', uplo, trans, diag, α, A, copy(B), IB.Reference())
                # The kernel entry with each tile, also outside the shapes
                # of the rules.
                @test bits_equal(rows!(wide, uplo, trans, diag, α, A, copy(B)), ref)
                @test bits_equal(rows!(narrow, uplo, trans, diag, α, A, copy(B)), ref)
                for alg in algs
                    # Next to the orders of the row form `Fast` can take its
                    # blocks, which change the bits (`TRSM_FAST_SINGLE`).
                    alg isa IB.Fast && IB.trsm_blocks(T, true, m, n, Sys.ARCH) && continue
                    ws = fill(0xff, IB.trsm_workspace_size(T, 'L', m, n, alg))
                    @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), ws, alg),
                                     ref)
                    alg isa IB.Fast ||
                        @test bits_equal(IB.trsm!('L', uplo, trans, diag, α, A, copy(B), alg),
                                         ref)
                end
                if i == 1 + n % 12
                    L = BLAS.trsm!('L', uplo, trans, diag, α, A, copy(B))
                    @test norm(ref - L) <= 8 * (m + 2) * eps(real(T)) * norm(L)
                end
            end
        end
    end
    # A view of `B` with a larger leading dimension and an offset takes the
    # form in place and leaves the rest of its parent; with `entries`, a `B`
    # with a row step leaves the form. `α = 0` writes zeros over a `B` of NaN.
    m, n = row_form_order(T), max(full, least) + 6
    @test row_form_shape(T, 'T', m, n)
    Ap = randn(rng, T, m + 3, m) ./ T(2m)
    A = view(Ap, 2:(m + 1), :)
    A .+= I(m)
    for alg in algs
        ws = fill(0xff, IB.trsm_workspace_size(T, 'L', m, n, alg))
        Bp = randn(rng, T, m + 5, n + 2)
        expected = copy(Bp)
        IB.trsm!('L', 'U', 'T', 'N', 2, Matrix(A), view(expected, 3:(m + 2), 2:(n + 1)),
                 IB.Reference())
        IB.trsm!('L', 'U', 'T', 'N', 2, A, view(Bp, 3:(m + 2), 2:(n + 1)), ws, alg)
        @test bits_equal(Bp, expected)
        if entries
            # The strided drivers are not in the package image for these arrays.
            Bs = randn(rng, T, 2m, n)
            expected = copy(Bs)
            IB.trsm!('L', 'L', 'N', 'U', 2, Matrix(A), view(expected, 1:2:(2m), :),
                     IB.Reference())
            IB.trsm!('L', 'L', 'N', 'U', 2, A, view(Bs, 1:2:(2m), :), ws, alg)
            @test bits_equal(Bs, expected)
        end
        Z = fill(T(NaN), m, n)
        IB.trsm!('L', 'L', 'N', 'N', 0, Matrix(A), Z, ws, alg)
        @test all(iszero, Z)
    end
    # No allocation by the kernel entry with either tile, nor by the
    # public entry.
    m = n = 128
    @test row_form_shape(T, 'N', m, n) && row_form_shape(T, 'T', m, n)
    A = randn(rng, T, m, m) ./ T(2m) + I
    B = randn(rng, T, m, n)
    for tile in (wide, narrow), fa in (IB.NoTrans(), IB.op_flag('C', T))
        rows_allocated(tile, fa, T(0.5), A, copy(B))
        @test rows_allocated(tile, fa, T(0.5), A, copy(B)) == 0
    end
    for alg in algs
        ws = fill(0xff, IB.trsm_workspace_size(T, 'L', m, n, alg))
        solve_allocated('L', 'N', 'N', T(0.5), A, copy(B), ws, alg)
        @test solve_allocated('L', 'N', 'N', T(0.5), A, copy(B), ws, alg) == 0
        @test solve_allocated('U', 'T', 'U', T(0.5), A, copy(B), ws, alg) == 0
    end
    edges || return nothing
    # A `BySize` with the second tile of `:avx512` keeps the default right
    # tile and gives the bits of the reference.
    (bytes, r, nr, ku) = IB.GEMM_TILES.avx512.real[2]
    w = bytes ÷ sizeof(T)
    second = IB.with_fields(left; packed=IB.Packed{w,r,nr,ku}(2 * w * r, 256, 2 * nr))
    @test IB.trsm_row_tile(second.packed, T, Val(:x86_64)) === IB.default_row_tile(T)
    for (uplo, trans, diag) in (('L', 'N', 'N'), ('U', 'T', 'U'))
        ref = IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), IB.Reference())
        ws = fill(0xff, IB.trsm_workspace_size(T, 'L', m, n, second))
        @test bits_equal(IB.trsm!('L', uplo, trans, diag, T(0.5), A, copy(B), ws, second), ref)
    end
    return nothing
end
