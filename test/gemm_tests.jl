# Tests of `gemm!` with Reference and the default BySize algorithm, whose
# unpacked driver runs on blocks of 256 steps without a workspace:
# accuracy in higher precision for every pair of transpose flags, comparison
# with LinearAlgebra.BLAS, the bits of the reference kernel for every
# algorithm, β == 0 with a NaN-filled output, edge tiles of every size, other
# tiles, the store of transpose(C) into the rows of C, blocks of steps from
# the rows of A, layouts and the wrapper form, quick paths and errors, mixed
# element types, allocation, concurrent calls and the depth functions.

@testsetup module GemmCases
using InnerBLAS, LinearAlgebra
export gemm_scalars, gemm_algorithms, tile_rows, tile_columns
# Pairs (α, β) with β in {0, 1, other}, and complex scalars for complex T.
function gemm_scalars(::Type{T}) where {T}
    R = real(T)
    pairs = Any[(R(0.7), zero(R)), (R(-1.3), one(R)), (R(0.4), R(-2.1))]
    T <: Complex && push!(pairs, (T(0.3 - 1.1im), zero(T)), (R(0.8), T(-0.5 + 0.9im)))
    return pairs
end
gemm_algorithms(::Type{T}) where {T} =
    (InnerBLAS.Reference(), InnerBLAS.default_algorithm(InnerBLAS.gemm!, zeros(T, 0, 0),
                                                        zeros(T, 0, 0), zeros(T, 0, 0)))
# The rows and columns of the tile of an Unpacked algorithm, or of the
# unpacked algorithm of a BySize, and 1 for others.
tile_rows(::InnerBLAS.Unpacked{W,R}) where {W,R} = R * W
tile_rows(alg::InnerBLAS.BySize) = tile_rows(alg.unpacked)
tile_rows(::InnerBLAS.Algorithm) = 1
tile_columns(::InnerBLAS.Unpacked{W,R,NR}) where {W,R,NR} = NR
tile_columns(alg::InnerBLAS.BySize) = tile_columns(alg.unpacked)
tile_columns(::InnerBLAS.Algorithm) = 1
end

@testitem "gemm!: accuracy" tags = [:products] setup = [TestUtils, GemmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(100)
    worst = WorstRatios()
    # Every number of rows up to three times the tile's and every number of
    # columns up to three times the tile's, with the other dimensions fixed,
    # every inner dimension up to 12, and random sizes.
    function shapes(alg)
        MR, NR = max(tile_rows(alg), 3), max(tile_columns(alg), 3)
        return [[(m, 7, 5) for m in 0:(3MR + 1)]; [(9, n, 5) for n in 0:(3NR + 1)];
                [(9, 7, k) for k in 0:12];
                collect(zip(random_sizes(rng, 2, 4, 40), random_sizes(rng, 2, 4, 40),
                            random_sizes(rng, 2, 4, 40)))]
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in gemm_algorithms(T)
        for (m, n, k) in shapes(alg), ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            α, β = rand(rng, gemm_scalars(T))
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg)
            # Every algorithm gives the bits of the reference kernel.
            alg isa IB.Reference ||
                @test bits_equal(C, IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference()))
            Cref = iszero(β) ? zeros(reference_type(T), m, n) : to_reference(C0)
            exact = IB.gemm!(ta, tb, to_reference(α), to_reference(A), to_reference(B),
                             to_reference(β), Cref)
            opA, opB = op_matrix(ta, A), op_matrix(tb, B)
            S = abs(to_reference(α)) .* (abs.(to_reference(collect(opA))) *
                                         abs.(to_reference(collect(opB))))
            iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
            D = IB.rounding_depth(IB.gemm!, alg, T, m, n, k)
            μ = IB.underflow_weight(IB.gemm!, alg, T, α, m, n, k)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, ta, tb, alg), error_ratio(C, exact, bound)) <= 1
            if m > 0 && n > 0 && k > 0
                library = BLAS.gemm!(ta, tb, T(α), A, B, T(β),
                                     iszero(β) ? zeros(T, m, n) : copy(C0))
                ratio = error_ratio(C, to_reference(library), library_bound(S, D, k, T))
                @test record!(worst, (T, ta, tb, alg, :BLAS), ratio) <= 1
            end
        end
    end
    report(worst, "gemm!")
end

@testitem "gemm!: tiles and edges" tags = [:products] setup = [TestUtils, GemmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(101)
    # Tiles with several vectors, R not a power of two, unrolls and narrow
    # vectors, on every number of rows up to three tiles, on 0 to NR + 1
    # columns, which include the tiles of n < NR columns, and on 3NR + 1, for
    # every pair of flags: B as stored and transposed, and op(A) transposed,
    # whose rows the tile reads one element at a time. For a complex type the
    # flags 'C' select the conjugating forms of the tile's products.
    tiles(T) = (IB.Unpacked{64 ÷ sizeof(T),3,4,2}(), IB.Unpacked{64 ÷ sizeof(T),4,6,2}(),
                IB.Unpacked{4,2,5,3}(), IB.Unpacked{1,1,1,1}())
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in tiles(T)
        MR, NR = tile_rows(alg), tile_columns(alg)
        flags = T <: Real ? ('N', 'T') : ('N', 'T', 'C')
        for m in 0:(3MR + 1), n in (0:(NR + 1)..., 3NR + 1), ta in flags,
            tb in flags

            k = rand(rng, 1:20)
            α, β = rand(rng, gemm_scalars(T))
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            expected = IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference())
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg), expected)
        end
    end
end

@testitem "gemm!: narrow tiles of more vectors" tags = [:products] setup = [TestUtils, GemmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(106)
    # The w < NR columns after the last group of NR columns take tiles of
    # NR ÷ w vectors, at most NARROW_COMPLEX_VECTORS for a complex type, for
    # A by columns, tiles of one vector and w <= NARROW_TILE_COLUMNS, then
    # tiles of one vector and the masked edge: every number of rows up to
    # past three of the widest of those tiles, for w = 1, 2, 3 alone and
    # after a group, for A stored with B stored, transposed and conjugated,
    # for both transposed (the store of transpose(C) into rows of C, whose
    # narrow side is the rows of C), and for a C with strided rows. The
    # default tile, one of 8 columns, and one of several vectors, which keeps
    # its tiles.
    tiles(T) = (IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                     zeros(T, 0, 0)),
                IB.Unpacked{W1(T),1,8,1}(), IB.Unpacked{W1(T),2,6,1}())
    # The lanes of a vector of the default tile.
    W1(T) = tile_rows(IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0),
                                           zeros(T, 0, 0)))
    vectors(T, NR, w) = T <: Complex ? min(IB.NARROW_COMPLEX_VECTORS, NR ÷ w) : NR ÷ w
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in tiles(T)
        MR, NR = tile_rows(alg), tile_columns(alg)
        flags = T <: Real ? (('N', 'N'), ('N', 'T'), ('T', 'T')) :
                (('N', 'N'), ('N', 'T'), ('N', 'C'), ('T', 'T'), ('C', 'C'))
        for w in 1:3, n in (w, NR + w), (ta, tb) in flags
            wide = MR == W1(T) && w <= IB.NARROW_TILE_COLUMNS
            t = MR * max(1, wide ? vectors(T, NR, w) : 1)
            edges = [j * t + d for j in 1:3 for d in -1:1]
            for m in unique([0:(2MR + 1); edges; rand(rng, 1:(3t), 4)])
                k = rand(rng, 1:9)
                α, β = rand(rng, gemm_scalars(T))
                # For both transposed, the narrow side of the tile is m.
                p, q = ta == 'T' ? (n, m) : (m, n)
                A = ta == 'N' ? test_randn(rng, T, p, k) : test_randn(rng, T, k, p)
                B = tb == 'N' ? test_randn(rng, T, k, q) : test_randn(rng, T, q, k)
                C0 = iszero(β) ? nan_filled(T, p, q) : test_randn(rng, T, p, q)
                expected = IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference())
                @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg), expected)
                Cs = copyto!(view(zeros(T, 2p, q), 1:2:(2p), :), C0)
                IB.gemm!(ta, tb, α, A, B, β, Cs, alg)
                @test bits_equal(collect(Cs), expected)
            end
        end
    end
end

@testitem "gemm!: the store of transpose(C) into the rows of C" tags = [:products] setup = [TestUtils, GemmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(103)
    # With both operands transposed, the tile of transpose(C) is stored into
    # the rows of C, transposed in registers in blocks of P = min(W,
    # nextpow2(NR)) lanes, or one element at a time for narrow rows and for
    # few rows or columns to store. Tiles with NR above, at and below W, of
    # one and several vectors, every number of rows of C up to past one
    # group, and columns up to two tiles and more; real and complex scalars.
    # C is a view of a matrix with more rows, which must not be written.
    tiles(T) = (IB.Unpacked{64 ÷ sizeof(T),1,6,1}(), IB.Unpacked{64 ÷ sizeof(T),2,12,1}(),
                IB.Unpacked{64 ÷ sizeof(T),4,6,2}(), IB.Unpacked{4,2,5,3}(),
                IB.Unpacked{8,1,3,1}())
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in tiles(T)
        MR, NR = tile_rows(alg), tile_columns(alg)
        t = T <: Complex ? 'C' : 'T'
        R = real(T)
        scalars = T <: Complex ? ((R(0.7), zero(R)), (R(1.3), R(-0.4)), (T(0.3 - 1im), T(2))) :
                  ((R(0.7), zero(R)), (R(1.3), R(-0.4)))
        for m in 0:(NR + 3), n in (0:(2MR + 1)..., 3MR + 5), (α, β) in scalars
            k = rand(rng, 1:6)
            A, B = test_randn(rng, T, k, m), test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            expected = IB.gemm!(t, t, α, A, B, β, copy(C0), IB.Reference())
            Cp = fill(T(7), m + 3, n)
            Cp[1:m, :] = C0
            IB.gemm!(t, t, α, A, B, β, view(Cp, 1:m, :), alg)
            @test bits_equal(Cp[1:m, :], expected)
            @test all(==(T(7)), Cp[(m + 1):end, :])
        end
    end
end

@testitem "gemm!, syrk!: blocks of steps from the rows of A" tags = [:products] setup = [TestUtils, GemmCases] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(104)
    # With op(A) transposed, a tile reads the rows of op(A) from a row panel in
    # blocks of KB steps, transposed in registers, and the steps after them one
    # element at a time; fewer than KB steps, KB = 1, and complex tiles of
    # several vectors or of rows of blocks of more than 64 bytes, take one
    # element at a time. Blocks of W steps and of fewer, inner dimensions
    # around one and several blocks, tiles of one and several vectors, every
    # number of rows up to two tiles and more, and the small triangles of
    # syrk! and herk!, whose tiles repeat their last row.
    tiles(T) = (IB.Unpacked{64 ÷ sizeof(T),1,6,1}(), IB.Unpacked{64 ÷ sizeof(T),2,5,2}(),
                IB.Unpacked{32 ÷ sizeof(T),1,4,1}(), IB.Unpacked{4,2,3,1}(),
                IB.Unpacked{1,1,2,1}(), IB.Unpacked{64 ÷ sizeof(T),1,6,1,2}(),
                IB.Unpacked{64 ÷ sizeof(T),2,5,2,1}(),
                IB.Unpacked{32 ÷ sizeof(T),1,4,1,2}(), IB.Unpacked{8,2,3,1,4}())
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in tiles(T)
        MR, NR = tile_rows(alg), tile_columns(alg)
        W = MR ÷ (alg isa IB.Unpacked{<:Any,2} ? 2 : 1)
        KB = typeof(alg).parameters[5]
        t = T <: Complex ? 'C' : 'T'
        R = real(T)
        α, β = T <: Complex ? (T(0.3 - 1im), T(0.5)) : (R(1.3), R(-0.4))
        for k in unique((1, KB - 1, KB + 1, 3KB + 1, W - 1, W, W + 1, 2W + 3, 5W)),
            m in (0:(2MR + 1)..., 3MR + 2),
            n in (1, NR, NR + 2)

            k < 1 && continue
            A, B = test_randn(rng, T, k, m), test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, m, n)
            expected = IB.gemm!(t, 'N', α, A, B, β, copy(C0), IB.Reference())
            @test bits_equal(IB.gemm!(t, 'N', α, A, B, β, copy(C0), alg), expected)
        end
        f = T <: Complex ? IB.herk! : IB.syrk!
        for k in unique((KB + 1, W, 2W + 3)), n in 0:(MR + NR + 2), uplo in ('U', 'L')
            A = test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            expected = f(uplo, t, R(0.7), A, R(1.1), copy(C0), IB.Reference())
            @test bits_equal(f(uplo, t, R(0.7), A, R(1.1), copy(C0), alg), expected)
        end
    end
end

@testitem "gemm!: evaluation, layouts and wrapper form" tags = [:products] setup = [TestUtils, GemmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(102)
    for T in (Float32, Float64, ComplexF32, ComplexF64), ta in ('N', 'T', 'C'),
        tb in ('N', 'T', 'C'), alg in gemm_algorithms(T)
        α, β = rand(rng, gemm_scalars(T))
        m, n, k = 11, 9, 5
        A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
        B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
        C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
        C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg)
        opA, opB = op_matrix(ta, A), op_matrix(tb, B)
        # The documented evaluation of one element, written out.
        s = zero(T)
        for p in 1:k
            s = fma_dot_written(s, opA[3, p], opB[p, 2])
        end
        t = iszero(β) ? -zero(T) : scale_written(β, C0[3, 2])
        @test bits_equal(C[3, 2], fma_axpy_written(α, s, T(t)))
        # The wrapper form gives the same bits.
        @test bits_equal(IB.gemm!(α, opA, opB, β, copy(C0), alg), C)
        # So does every layout of A, B and C, each paired with a different
        # layout of the others.
        As, Bs = matrix_variants(A), matrix_variants(B)
        for (i, (_, Cv)) in enumerate(matrix_variants(C0))
            Av = As[mod1(i + 1, length(As))][2]
            Bv = Bs[mod1(i + 2, length(Bs))][2]
            IB.gemm!(ta, tb, α, Av, Bv, β, Cv, alg)
            @test bits_equal(collect(Cv), C)
        end
    end
    # For real matrices, 'C' and adjoint are the same operation as 'T'.
    A, B = test_randn(rng, Float64, 4, 6), test_randn(rng, Float64, 5, 4)
    Ct = IB.gemm!('T', 'T', 1.5, A, B, 0.0, zeros(6, 5))
    @test bits_equal(IB.gemm!('C', 'C', 1.5, A, B, 0.0, zeros(6, 5)), Ct)
    @test bits_equal(IB.gemm!(1.5, A', B', 0.0, zeros(6, 5)), Ct)
    # β == 0 writes the rounded product α*s, including a negative zero.
    for alg in gemm_algorithms(Float64)
        @test bits_equal(IB.gemm!('N', 'N', -1.0, [0.0;;], [1.0;;], 0.0, [NaN;;], alg),
                         [-0.0;;])
    end
end

@testitem "gemm!: quick paths and errors" tags = [:products] setup = [TestUtils, GemmCases] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF32), alg in gemm_algorithms(T)
        A, B = nan_filled(T, 3, 4), nan_filled(T, 4, 2)
        C0 = T[1 2; 3 4; 5 6]
        # α == 0 or an empty inner dimension gives β*C without reading A or B.
        @test IB.gemm!('N', 'N', 0, A, B, 2, copy(C0), alg) == 2 .* C0
        @test IB.gemm!('N', 'N', 1, zeros(T, 3, 0), zeros(T, 0, 2), 2, copy(C0), alg) ==
              2 .* C0
        # With β == 0, C is set to zero without being read.
        @test IB.gemm!('N', 'N', 0, A, B, 0, nan_filled(T, 3, 2), alg) == zeros(T, 3, 2)
        # With β == 1, C is unchanged.
        @test IB.gemm!('N', 'N', 0, A, B, 1, copy(C0), alg) == C0
        # An empty C is neither read nor written, and A and B are not read.
        @test size(IB.gemm!('N', 'N', 1, nan_filled(T, 0, 4), B, 1, zeros(T, 0, 2), alg)) ==
              (0, 2)
        @test size(IB.gemm!('N', 'N', 1, A, nan_filled(T, 4, 0), 1, zeros(T, 3, 0), alg)) ==
              (3, 0)
    end
    A, B, C = ones(3, 4), ones(4, 2), zeros(3, 2)
    @test_throws DimensionMismatch IB.gemm!('N', 'N', 1.0, A, B, 0.0, zeros(3, 3))
    @test_throws DimensionMismatch IB.gemm!('T', 'N', 1.0, A, B, 0.0, C)
    @test_throws DimensionMismatch IB.gemm!('N', 'T', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemm!('X', 'N', 1.0, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0im, A, B, 0.0, C)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, A, B, 1.0im, C)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, ones(ComplexF64, 3, 4), B, 0.0, C)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, A, B, 0.0, zeros(Int, 3, 2))
    @test_throws ArgumentError IB.gemm!(1.0, transpose(adjoint(ones(ComplexF64, 4, 3))),
                                        ones(ComplexF64, 4, 2), 0.0,
                                        zeros(ComplexF64, 3, 2))
    # Unsupported algorithms raise an error before the quick paths.
    @test_throws ArgumentError IB.gemm!('N', 'N', 0.0, A, B, 0.0, C, IB.Streaming{8,2}(0))
    @test_throws ArgumentError IB.gemm!('N', 'N', 1.0, Float32.(A), B, 0.0, C,
                                        IB.Unpacked{8,1,6,1}())
    @test_throws ArgumentError IB.Unpacked{3,1,6,1}()
    @test_throws ArgumentError IB.Unpacked{8,1,6,9}()
    for KB in (0, 3, 16, 2.0, -2)
        @test_throws ArgumentError IB.Unpacked{8,1,6,1,KB}()
    end
    @test IB.Unpacked{8,1,6,1}() === IB.Unpacked{8,1,6,1,8}()
    # Other kernels do not accept the algorithm of gemm!.
    @test_throws ArgumentError IB.gemv!('N', 1.0, A, ones(4), 0.0, zeros(3),
                                        IB.Unpacked{8,1,6,1}())
end

@testitem "gemm!: mixed element types" tags = [:products] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(103)
    A = test_randn(rng, Float32, 5, 4)
    B = test_randn(rng, ComplexF64, 4, 3)
    C = zeros(ComplexF64, 5, 3)
    IB.gemm!('N', 'N', 2, A, B, 0, C)
    @test C ≈ 2 .* (Float64.(A) * B)
    # The accumulator has the precision of the output: in Float32, 1e8 + 1
    # rounds to 1e8 and the sum would be 0.
    C = IB.gemm!('N', 'N', 1.0, Float32[1e8 1 -1e8], ones(Float32, 3, 1), 0.0, zeros(1, 1))
    @test C == [1.0;;]
    # Elements are promoted before conjugation.
    A8 = [Complex{Int8}(0, -128);;]
    @test IB.gemm!('C', 'N', 1.0, A8, [1.0 + 0im;;], 0.0, zeros(ComplexF64, 1, 1)) ==
          [128.0im;;]
    @test IB.gemm!('N', 'C', 1.0, [1.0 + 0im;;], A8, 0.0, zeros(ComplexF64, 1, 1)) ==
          [128.0im;;]
    Bg = big.([1.0 2.0; 3.0 4.0])
    I2 = big.([1.0 0.0; 0.0 1.0])
    @test IB.gemm!('T', 'N', 1.0, Bg, I2, 0.0, zeros(BigFloat, 2, 2)) == transpose(Bg)
end

@testitem "gemm!: allocation and concurrent calls" tags = [:products, :allocation] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M = Matrix{T}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        R = real(T)
        # A call with an algorithm or a workspace allocates nothing; the call
        # without either can take the workspace of the task.
        D = typeof(IB.default_algorithm(IB.gemm!, T))
        V = Vector{UInt8}
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, D))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, V))
        @test isempty(allocations(IB.gemm!, Char, Char, R, Ms, M, R, M, D))
        @test isempty(allocations(IB.gemm!, Char, Char, Int, M, M, Float64, Ms,
                                  IB.Reference))
        @test isempty(allocations(IB.gemm!, T, Transpose{T,M}, M, T, M, D))
        @test isempty(allocations(IB.gemm!, R, M, Adjoint{T,M}, R, M, V))
    end
    rng = StableRNG(104)
    A = test_randn(rng, Float64, 40, 30)
    B = test_randn(rng, Float64, 25, 30)
    call(out) = IB.gemm!('N', 'T', 0.5, A, B, 0.0, out)
    @test concurrent_results_match(call, () -> fill(NaN, 40, 25), (A, B))
end

@testitem "gemm!: depth and underflow weight" tags = [:products] begin
    const IB = InnerBLAS
    for alg in (IB.Reference(), IB.Unpacked{8,1,6,1}())
        @test IB.rounding_depth(IB.gemm!, alg, Float64, 0, 3, 5) == 0
        @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 0, 5) == 0
        @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 2, 0) == 1
        @test IB.rounding_depth(IB.gemm!, alg, Float64, 3, 2, 5) == 6
        @test IB.rounding_depth(IB.gemm!, alg, ComplexF32, 3, 2, 5) == 12
        μ = IB.underflow_weight(IB.gemm!, alg, Float64, -0.5, 3, 2, 5)
        @test 4.5 <= μ <= 4.5 * (1 + 1e-14)
        @test_throws ArgumentError IB.underflow_weight(IB.gemm!, alg, Float64, 1im, 3, 2, 5)
        @test_throws ArgumentError IB.rounding_depth(IB.gemm!, alg, Float64, -1, 2, 5)
    end
end

@testitem "gemm!: Unpacked spans and profile block sizes change the speed only" tags = [:products] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(20261107)
    # Spans of one tile and of a few rows force blocks of rows for every
    # flag pair, with blocks that end inside a tile and at its edge; the bits
    # stay those of Reference (k <= kc) or of BySize on blocks of kc steps.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W = 64 ÷ sizeof(real(T))
        spans = ((IB.GEMM_ROW_BLOCK_SPAN, IB.GEMM_COLUMN_BLOCK_SPAN), (1, 1),
                 (3W * 5 * sizeof(T), 1), (1, 7W * 5 * sizeof(T)))
        for (row_span, column_span) in spans,
            (ta, tb) in (('N', 'N'), ('N', 'T'), ('T', 'N'), ('T', 'T'), ('C', 'C')),
            (m, n, k) in ((0, 3, 5), (1, 1, 1), (W - 1, 7, 5), (3W + 1, 13, 9), (5W, 6, 300))

            alg = IB.Unpacked{W,1,6,1}(; row_span, column_span)
            @test (alg.row_span, alg.column_span) == (row_span, column_span)
            A = test_randn(rng, T, (ta == 'N' ? (m, k) : (k, m))...)
            B = test_randn(rng, T, (tb == 'N' ? (k, n) : (n, k))...)
            C = nan_filled(T, m, n)
            expected = IB.gemm!(ta, tb, 0.7, A, B, 0, copy(C), IB.Unpacked{W,1,6,1}())
            k <= 256 && @test bits_equal(expected,
                                         IB.gemm!(ta, tb, 0.7, A, B, 0, copy(C), IB.Reference()))
            @test bits_equal(IB.gemm!(ta, tb, 0.7, A, B, 0, copy(C), alg), expected)
            d = IB.default_algorithm(IB.gemm!, T)
            s = IB.gemm_profile(T, :default; row_span, column_span).bysize
            @test bits_equal(IB.gemm!(ta, tb, 0.7, A, B, 0, copy(C), s),
                             IB.gemm!(ta, tb, 0.7, A, B, 0, copy(C), d))
        end
    end
    # The profile keywords: the spans of the unpacked algorithm and the
    # bytes of the packed block of op(A) from which mc follows.
    for T in (Float64, ComplexF32), file in (:default, :avx512, :neon)
        p = IB.gemm_profile(T, file; a_block_bytes=64 * 1024, row_span=4096,
                            column_span=8192)
        q = IB.gemm_profile(T, file)
        @test (p.unpacked.row_span, p.unpacked.column_span) == (4096, 8192)
        @test p.bysize.unpacked === p.unpacked && p.bysize.packed === p.packed
        @test p.packed.kc == q.packed.kc == IB.PROFILE_KC
        @test p.packed.mc < q.packed.mc
        @test p.bysize.a_columns == q.bysize.a_columns
        # The trsm! of a named profile takes its packed blocks; that of the
        # default keeps the default algorithm of trsm!.
        @test file === :default ? p.trsm === q.trsm :
              p.trsm.left.packed === p.trsm.right.packed === p.packed
        @test (q.unpacked.row_span, q.unpacked.column_span) ==
              (IB.GEMM_ROW_BLOCK_SPAN, IB.GEMM_COLUMN_BLOCK_SPAN)
    end
    # One tile of 4 vectors of 8 rows at least, and 384 KiB of 256 steps.
    @test IB.gemm_profile(Float64, :avx512; a_block_bytes=1).packed.mc == 32
    @test IB.gemm_profile(Float64, :avx512).packed.mc == 192
    for bad in ((; row_span=0), (; column_span=-1), (; a_block_bytes=0), (; nc=3),
                (; row_span=1.5))
        @test_throws ArgumentError IB.gemm_profile(Float64, :avx2; bad...)
        @test_throws ArgumentError IB.measure_gemm_profile(Float64; bad...)
    end
    @test_throws ArgumentError IB.Unpacked{8,1,6,1}(; row_span=0)
    @test_throws ArgumentError IB.Unpacked{8,1,6,1,8}(; column_span=typemin(Int))
end
