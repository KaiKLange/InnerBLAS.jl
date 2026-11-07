# Tests of `symm!` and `hemm!` with `Widened{F}` over `Packed`, `Unpacked`
# and `BySize`: the bits of the widened `gemm!` on the dense matrix of the
# stored triangle, for both sides and triangles, scalars and edges;
# `BySize` with and without a workspace; the errors and allocation.

@testitem "symm!, hemm!: widened packed products have the bits of widened gemm!" tags = [:structured] setup = [
    TestUtils,
] begin
    using BFloat16s
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4401)
    for (T, F) in ((Float16, Float32), (BFloat16, Float32), (ComplexF16, Float32), (Float32, Float64),
                   (ComplexF32, Float64)), (m, n) in ((1, 1), (5, 7), (40, 33), (130, 70)),
        side in ('L', 'R'), uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!)

        S = promote_type(F, T)
        d = IB.default_algorithm(IB.gemm!, S)
        k = side == 'L' ? m : n
        A, B, C0 = test_randn(rng, T, k, k), test_randn(rng, T, m, n), test_randn(rng, T, m, n)
        herm = f === IB.hemm! && T <: Complex
        # The dense matrix of the stored triangle, as the view gives it.
        D = [(uplo == 'U' ? i <= j : i >= j) ? A[i, j] : (herm ? conj(A[j, i]) : A[j, i])
             for i in 1:k, j in 1:k]
        herm && for i in 1:k
            D[i, i] = real(D[i, i])
        end
        for p in (d.packed, typeof(d.packed)(16, 24, 12)), (α, β) in ((T(0.5), T(-0.25)),
                                                                     (one(T), zero(T)))
            alg = IB.Widened{F}(p)
            ws = zeros(UInt8, max(IB.symm_workspace_size(T, side, m, n, alg),
                                  IB.gemm_workspace_size(T, m, n, k, alg)))
            start = iszero(β) ? fill(T(NaN), m, n) : C0
            expected = side == 'L' ? IB.gemm!('N', 'N', α, D, B, β, copy(start), ws, alg) :
                       IB.gemm!('N', 'N', α, B, D, β, copy(start), ws, alg)
            @test bits_equal(f(side, uplo, α, A, B, β, copy(start), ws, alg), expected)
        end
        # The unpacked tiles read the stored triangle converted.
        alg = IB.Widened{F}(d.unpacked)
        expected = side == 'L' ? IB.gemm!('N', 'N', T(0.5), D, B, T(2), copy(C0), alg) :
                   IB.gemm!('N', 'N', T(0.5), B, D, T(2), copy(C0), alg)
        @test bits_equal(f(side, uplo, T(0.5), A, B, T(2), copy(C0), alg), expected)
        alg = IB.Widened{F}(d)
        ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
        @test bits_equal(f(side, uplo, T(0.5), A, B, T(2), copy(C0), ws, alg),
                         f(side, uplo, T(0.5), A, B, T(2), copy(C0), alg))
    end
end

@testitem "symm!, hemm!: widened packed products check and do not allocate" tags = [:structured, :allocation] setup = [
    TestUtils,
] begin
    using BFloat16s
    const IB = InnerBLAS
    d = IB.default_algorithm(IB.gemm!, Float32)
    WP, WB = IB.Widened{Float32}(d.packed), IB.Widened{Float32}(d)
    A, B, C = Float16.(ones(4, 4)), Float16.(ones(4, 3)), Float16.(ones(4, 3))
    Cc = copy(C)
    @test_throws ArgumentError IB.symm!('L', 'U', 1, A, B, 0, Cc, WP)
    # Two storage types; an operand of the compute type is accepted.
    @test_throws ArgumentError IB.symm!('L', 'U', 1, A, BFloat16.(B), 0, Cc, WB)
    @test Cc == C
    for T in (Float16, BFloat16, ComplexF16)
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.symm!, Char, Char, T, M, M, T, M, V, typeof(WP)))
        @test isempty(allocations(IB.hemm!, Char, Char, T, M, M, T, M, typeof(WB)))
        @test isempty(allocations(IB.symm!, Char, Char, T, M, M, T, M,
                                  typeof(IB.Widened{Float32}(d.unpacked))))
    end
end
