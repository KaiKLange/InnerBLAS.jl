# Tests of `trsm!` with one right-hand side: a `B` of one column on the left,
# and of one row on the right, which the unpacked driver solves with the
# kernel of `trsv!` for a column and for a row of unit or other stride, gives
# the bits of the reference kernel for every triangle, flag, diagonal, scalar
# and order, with and without a workspace; two or more columns on the left, which take the column form
# of `trsv!` from an order, give the bits of the reference on either side of
# that order; allocation.

@testitem "trsm!: one right-hand side has the bits of the reference" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3901)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.trsm!, T)
        scalars = T <: Complex ? (one(T), T(0.5), T(0.25 - 0.5im)) : (one(T), T(0.5))
        for k in [0:20; 33; 64; 131; 300], side in ('L', 'R'), uplo in ('U', 'L'),
            ta in ('N', 'T', 'C'), diag in ('N', 'U')

            A = test_randn(rng, T, k, k) ./ max(k, 1) + 2I
            # One column on the left; on the right one row, contiguous and
            # at a stride of 2. Each call solves a fresh array or view of the
            # same values in place; the elements of a parent outside the
            # view stay unchanged.
            B0 = side == 'L' ? test_randn(rng, T, k, 1) : test_randn(rng, T, 1, k)
            fresh = side == 'L' ? (() -> copy(B0),) :
                    (() -> copy(B0),
                     () -> copyto!(view(fill(T(NaN), 2, 2k), 1:1, 1:2:(2k)), B0))
            for make in fresh, α in scalars
                expected = IB.trsm!(side, uplo, ta, diag, α, A, copy(B0), IB.Reference())
                ws = zeros(UInt8, IB.trsm_workspace_size(T, side, size(B0)...))
                alg = side == 'L' ? d.left.unpacked : d.right.unpacked
                for call in (B -> IB.trsm!(side, uplo, ta, diag, α, A, B),
                             B -> IB.trsm!(side, uplo, ta, diag, α, A, B, ws),
                             B -> IB.trsm!(side, uplo, ta, diag, α, A, B, alg))
                    B = make()
                    @test call(B) === B
                    @test bits_equal(collect(B), expected)
                    B isa SubArray && @test count(isnan, parent(B)) == 3k
                end
            end
        end
    end
end

@testitem "trsm!: two or more columns on the left have the bits of the reference" tags = [:structured] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3902)
    # Orders just below, at and above the order from which the unpacked
    # driver takes the column form, for each number of columns: groups of
    # four and a last group of one to three for five or more, and 13 columns;
    # B contiguous and with columns farther apart than its rows. Five or more
    # columns take one flag form, since their orders are large. The complex
    # tiles of the AVX-512 profile take the orders of `wide`.
    for T in (Float32, Float64, ComplexF32, ComplexF64), wide in (false, true)
        wide && !(T <: Complex) && continue
        d = wide ? IB.gemm_profile(T, :avx512).trsm : IB.default_algorithm(IB.trsm!, T)
        α = T <: Complex ? T(0.25 - 0.5im) : T(0.5)
        orders = (wide ? IB.TRSM_COLUMN_ORDERS.wide : IB.TRSM_COLUMN_ORDERS)[Symbol(T)]
        for n in (2, 3, 4, 5, 6, 7, 13)
            o = orders[min(n, 5) - 1]
            o == typemax(Int) && (o = 300)
            few = n <= 4
            for k in unique(filter(>=(0), [o - 1, o, o + 5])), uplo in ('U', 'L'),
                ta in (few ? ('N', 'C') : ('N',)), diag in (few ? ('N', 'U') : ('N',)),
                s in (few ? (one(T), α) : (α,))

                A = test_randn(rng, T, k, k) ./ max(k, 1) + 2I
                B0 = test_randn(rng, T, k, n)
                expected = IB.trsm!('L', uplo, ta, diag, s, A, copy(B0), IB.Reference())
                ws = zeros(UInt8, IB.trsm_workspace_size(T, 'L', k, n, d))
                tiles = B -> IB.trsm!('L', uplo, ta, diag, s, A, B, d.left.unpacked)
                calls = wide ? (B -> IB.trsm!('L', uplo, ta, diag, s, A, B, ws, d), tiles) :
                        (B -> IB.trsm!('L', uplo, ta, diag, s, A, B),
                         B -> IB.trsm!('L', uplo, ta, diag, s, A, B, ws), tiles)
                for make in (() -> copy(B0),
                             () -> copyto!(view(fill(T(NaN), k + 3, n), 1:k, :), B0)),
                    call in calls

                    B = make()
                    @test call(B) === B
                    @test bits_equal(collect(B), expected)
                    B isa SubArray && @test count(isnan, parent(B)) == 3n
                end
            end
        end
    end
end

@testitem "trsm!: one right-hand side does not allocate" tags = [:structured, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M,
                                  typeof(IB.default_algorithm(IB.trsm!, T))))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, real(T), M, M, Vector{UInt8}))
    end
end
