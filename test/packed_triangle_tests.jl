# Tests of the packed triangle of `trsm!`: the bits of the flag form, those
# of the reference, for every side, triangle, operation and diagonal, with
# sizes around the blocks and micro-panels and every layout of `B`; the
# triangle alone is read; the quick path of α = 0; the reuse of one packed
# triangle by many calls and by concurrent calls; the sizes, the errors and
# allocation.

@testitem "trsm! with a packed triangle: the bits of the flag form" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3401)
    # A well-conditioned triangle with NaN in the other triangle, and on the
    # diagonal for a unit one, which the packing must not read.
    function triangle(T, k, uplo, diag)
        A = test_randn(rng, T, k, k) ./ max(k, 1) + 2I
        for j in 1:k, i in 1:k
            other = uplo == 'U' ? i > j : i < j
            (other || (diag == 'U' && i == j)) && (A[i, j] = T(NaN))
        end
        return A
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), side in ('L', 'R')
        d = IB.default_algorithm(IB.trsm!, T, T)
        dp = side == 'L' ? d.left.packed : d.right.packed
        for p in (typeof(dp)(16, 6, 10), dp), uplo in ('U', 'L'), ta in ('N', 'T', 'C'),
            diag in ('N', 'U'), (k, other) in ((0, 3), (1, 2), (6, 5), (13, 11), (31, 20))

            A = triangle(T, k, uplo, diag)
            m, n = side == 'L' ? (k, other) : (other, k)
            B = test_randn(rng, T, m, n)
            PA = IB.pack_triangle(side, uplo, ta, diag, A,
                                  fill(0xff, IB.packed_triangle_size(T, side, k, p)), p)
            @test size(PA) == (k, k) && eltype(PA) === T
            ws = fill(0xff, IB.trsm_workspace_size(PA, side == 'L' ? n : m))
            for α in (T(0.5), one(real(T)))
                expected = IB.trsm!(side, uplo, ta, diag, α, A, copy(B), IB.Reference())
                @test bits_equal(IB.trsm!(α, PA, copy(B), ws), expected)
                # Every layout of B, each a fresh view solved in place: the
                # strided ones take the loops of the reference kernel on the
                # packed triangle. The elements of the parent outside the
                # view stay unchanged.
                for (_, Bv) in matrix_variants(B)
                    outside = Bv isa SubArray ? copy(parent(Bv)) : nothing
                    @test IB.trsm!(α, PA, Bv, ws) === Bv
                    @test bits_equal(collect(Bv), expected)
                    if outside !== nothing
                        view(outside, Bv.indices...) .= expected
                        @test bits_equal(parent(Bv), outside)
                    end
                end
            end
            # α = 0 sets B to zero without reading it.
            if m > 0 && n > 0
                @test bits_equal(IB.trsm!(0, PA, nan_filled(T, m, n), ws), zeros(T, m, n))
            end
        end
    end
end

@testitem "trsm! with a packed triangle: output views and buffer checks" tags = [:structured] begin
    const IB = InnerBLAS
    for side in ('L', 'R')
        bytes = IB.packed_triangle_size(Float64, side, 1)
        PA = IB.pack_triangle(side, 'L', 'N', 'N', fill(2.0, 1, 1), zeros(UInt8, bytes))
        ws = zeros(UInt8, IB.trsm_workspace_size(PA, 2))
        P = fill(8.0, side == 'L' ? (1, 2) : (2, 1))
        for idx in ([1, 1], StepRangeLen(1, 0, 2)), α in (0.0, 1.0)
            B = side == 'L' ? view(P, :, idx) : view(P, idx, :)
            @test_throws ArgumentError IB.trsm!(α, PA, B, ws)
            @test all(==(8.0), P)
        end
        @test_throws ArgumentError IB.trsm!(1, PA, reshape(1.0:2.0, size(P)), ws)
        for (buffer, offset) in ((PA.buffer, -1), (PA.buffer, 64),
                                  (view(zeros(UInt8, 2bytes), 1:2:2bytes), PA.offset))
            bad = IB.PackedTriangle{Float64}(PA.alg, buffer, offset, PA.left, PA.forward,
                                             PA.unit, PA.k)
            @test_throws ArgumentError IB.trsm!(0, bad, P, ws)
            @test all(==(8.0), P)
        end
        @test_throws ArgumentError IB.packed_triangle_size(Float64, side, big(2)^150)
    end
end

@testitem "trsm! with a packed triangle: reuse, concurrent calls, errors and allocation" tags = [:structured, :allocation] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3402)
    for T in (Float64, ComplexF32)
        d = IB.default_algorithm(IB.trsm!, T, T)
        k = 29
        A = Matrix(UpperTriangular(test_randn(rng, T, k, k) ./ k + 2I))
        for (side, dp) in (('L', d.left.packed), ('R', d.right.packed))
            p = typeof(dp)(16, 6, 10)
            # The default algorithm is the packed one of the default for the side.
            @test IB.pack_triangle(side, 'U', 'N', 'N', A,
                                   zeros(UInt8, IB.packed_triangle_size(T, side, k))).alg === dp
            PA = IB.pack_triangle(side, 'U', 'C', 'N', A,
                                  zeros(UInt8, IB.packed_triangle_size(T, side, k, p)), p)
            # One packed triangle, many solves: each the flag form with A.
            for other in (1, 9, 40)
                B = side == 'L' ? test_randn(rng, T, k, other) : test_randn(rng, T, other, k)
                ws = zeros(UInt8, IB.trsm_workspace_size(PA, other))
                @test bits_equal(IB.trsm!(2, PA, copy(B), ws),
                                 IB.trsm!(side, 'U', 'C', 'N', 2, A, copy(B)))
            end
            # Later changes of A do not reach the packed triangle.
            B = side == 'L' ? test_randn(rng, T, k, 7) : test_randn(rng, T, 7, k)
            ws = zeros(UInt8, IB.trsm_workspace_size(PA, 7))
            before = IB.trsm!(1, PA, copy(B), ws)
            Ac = copy(A)
            A .= 0
            @test bits_equal(IB.trsm!(1, PA, copy(B), ws), before)
            A .= Ac
            # A copy of the bytes at another offset from a 64-byte boundary
            # reads the blocks at the stored offset.
            len = length(PA.buffer)
            for shift in (0, 8, 16, 40)
                base = zeros(UInt8, len + 128)
                s = shift + IB.aligned_offset(UInt(pointer(base)), 64)
                moved = view(base, (s + 1):(s + len))
                copyto!(moved, PA.buffer)
                PM = IB.PackedTriangle{T}(PA.alg, moved, PA.offset, PA.left, PA.forward,
                                          PA.unit, k)
                @test bits_equal(IB.trsm!(1, PM, copy(B), ws), before)
            end
            @test bits_equal(IB.trsm!(1, deepcopy(PA), copy(B), ws), before)
            # A buffer that shrank after the packing raises before any write.
            short = IB.PackedTriangle{T}(PA.alg, PA.buffer[1:(end - 64)], PA.offset, PA.left,
                                         PA.forward, PA.unit, k)
            Bs = copy(B)
            @test_throws ArgumentError IB.trsm!(1, short, Bs, ws)
            @test bits_equal(Bs, B)
            # Concurrent calls share the packed triangle, each with its own B
            # and workspace.
            call(out) = IB.trsm!(1, PA, copyto!(out.B, B), out.ws)
            @test concurrent_results_match(call, () -> (; B=copy(B), ws=copy(ws)), (B,))
            # Errors before any write.
            small = zeros(UInt8, IB.packed_triangle_size(T, side, k, p) - 1)
            @test_throws ArgumentError IB.pack_triangle(side, 'U', 'N', 'N', A, small, p)
            @test all(iszero, small)
            big = zeros(UInt8, IB.packed_triangle_size(T, side, k, p))
            @test_throws ArgumentError IB.pack_triangle('X', 'U', 'N', 'N', A, big, p)
            @test_throws ArgumentError IB.pack_triangle(side, 'X', 'N', 'N', A, big, p)
            @test_throws ArgumentError IB.pack_triangle(side, 'U', 'X', 'N', A, big, p)
            @test_throws ArgumentError IB.pack_triangle(side, 'U', 'N', 'X', A, big, p)
            @test_throws DimensionMismatch IB.pack_triangle(side, 'U', 'N', 'N', A[:, 1:(end - 1)],
                                                            big, p)
            @test all(iszero, big)
            @test_throws ArgumentError IB.packed_triangle_size(T, side, -1, p)
            @test_throws ArgumentError IB.packed_triangle_size(Float16, side, 2)
            # Orders whose sizes overflow Int128 or Int in a single block or
            # over many blocks.
            for q in (IB.Packed{2,1,2,1}(3, typemax(Int), 3),
                      IB.Packed{2,1,2,1}(typemax(Int), 4, typemax(Int)))
                @test_throws ArgumentError IB.packed_triangle_size(T, side, typemax(Int) - 15, q)
            end
            @test_throws ArgumentError IB.packed_triangle_size(T, side, 1 << 62)
            Bw = side == 'L' ? test_randn(rng, T, k + 1, 3) : test_randn(rng, T, 3, k + 1)
            Bc = copy(Bw)
            @test_throws DimensionMismatch IB.trsm!(1, PA, Bc, zeros(UInt8, 10^6))
            @test bits_equal(Bc, Bw)
            W = real(T) === Float64 ? Float32 : Float64
            Bc = copy(B)
            @test_throws ArgumentError IB.trsm!(1, PA, W.(real.(B)), ws)
            @test_throws ArgumentError IB.trsm!(1, PA, Bc, ws[1:(end - 1)])
            T <: Real && @test_throws ArgumentError IB.trsm!(1im, PA, Bc, ws)
            @test bits_equal(Bc, B)
            # Allocation.
            M, V = Matrix{T}, Vector{UInt8}
            @test isempty(allocations(IB.pack_triangle, Char, Char, Char, Char, M, V, typeof(p)))
            @test isempty(allocations(IB.trsm!, real(T), typeof(PA), M, V))
            @test isempty(allocations(IB.trsm!, T, typeof(PA), typeof(view(B, 1:2:7, :)), V))
        end
    end
end
