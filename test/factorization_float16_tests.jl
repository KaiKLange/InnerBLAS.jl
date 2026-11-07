# Tests of the factorizations, inverses and solves of Float16 and ComplexF16
# matrices beyond the order and accuracy items of each kernel, which cover
# potrf! and getrf! and the residual bounds of all seven: the bits of the
# blocked QR, inverses and solves with reference inner kernels against the
# compositions of each kernel's tests, the rejection of vectorized and
# widened inner algorithms, and allocation.

@testitem "Float16: blocked QR with reference inner kernels" tags = [:other] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3201)
    ref = IB.Reference()
    for T in (Float16, ComplexF16),
        (m, n) in [[(n, n) for n in 0:9]; [(1, 5), (5, 1), (13, 7), (7, 13), (30, 20)]]

        A = test_randn(rng, T, m, n)
        k = min(m, n)
        expected, scalars = copy(A), zeros(T, k)
        qr_oracle!(expected, scalars)
        for alg in (ref, IB.Unblocked(ref, ref, ref))
            r, tau = IB.geqrf!(copy(A), zeros(T, k), alg)
            @test bits_equal(r, expected) && bits_equal(tau, scalars)
        end
        @test bits_equal(first(IB.geqrf!(copy(A), zeros(T, k))), expected)
        for nb in unique((1, 3, 8, max(k, 1)))
            alg = IB.Blocked(nb, ref, ref, ref)
            e, s = copy(A), zeros(T, k)
            qr_blocked_oracle!(e, s, nb, ref, ref, ref)
            r, tau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, alg), alg)
            @test bits_equal(r, e) && bits_equal(tau, s)
        end
    end
end

@testitem "Float16: blocked inverse of a triangle with reference inner kernels" tags = [:other] setup = [
    TestUtils, TrtriCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3202)
    ref = IB.Reference()
    for T in (Float16, ComplexF16), uplo in ('U', 'L'), diag in ('N', 'U'), n in [0:12; 30; 70]
        A = triangular_matrix(rng, T, uplo, diag, n)
        expected = first(IB.trtri!(uplo, diag, copy(A), ref))
        @test bits_equal(first(IB.trtri!(uplo, diag, copy(A))), expected)
        @test bits_equal(first(IB.trtri!(uplo, diag, copy(A), IB.Blocked(max(n, 1), ref, ref, ref))),
                         expected)
        for nb in (1, 3, 8)
            alg = IB.Blocked(nb, ref, ref, ref)
            r, info = IB.trtri!(uplo, diag, copy(A), trtri_ws(T, n, alg), alg)
            @test info == 0 && bits_equal(r, trtri_composed!(copy(A), uplo, diag, nb))
        end
    end
end

@testitem "Float16: blocked inverse from a Cholesky factor with reference inner kernels" tags = [:other] setup = [
    TestUtils, PotriCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3203)
    ref = IB.Reference()
    for T in (Float16, ComplexF16), uplo in ('U', 'L'), n in [0:12; 30; 70]
        F = cholesky_factor(rng, T, uplo, n)
        expected = first(IB.potri!(uplo, copy(F), ref))
        @test bits_equal(first(IB.potri!(uplo, copy(F))), expected)
        for nb in (1, 3, 8, max(n, 1))
            alg = IB.Blocked(nb, ref, ref, ref)
            r, info = IB.potri!(uplo, copy(F), potri_ws(T, n, alg), alg)
            @test info == 0 && bits_equal(r, potri_composed!(copy(F), uplo, alg))
        end
    end
end

@testitem "Float16: the Cholesky solve as two solves" tags = [:other] setup = [TestUtils, PotrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3204)
    for T in (Float16, ComplexF16), uplo in ('U', 'L'), n in [0:9; 40], m in (1, 3)
        F = first(IB.potrf!(uplo, spd_matrix(rng, T, uplo, n)))
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        expected = potrs_composed!(F, uplo, copy(B))
        @test bits_equal(IB.potrs!(uplo, F, copy(B)), expected)
        @test bits_equal(IB.potrs!(uplo, F, copy(B), IB.Reference()), expected)
    end
end

@testitem "Float16: the LU solve as interchanges and two solves" tags = [:other] setup = [TestUtils, GetrsCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3205)
    for T in (Float16, ComplexF16), n in [0:9; 40], m in (1, 3), trans in ('N', 'T', 'C')
        A, F, ipiv = lu_fixture(rng, T, n)
        B = [triangular_normal(rng, T) for _ in 1:n, _ in 1:m]
        expected = getrs_composed!(trans, F, ipiv, copy(B))
        @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B)), expected)
        @test bits_equal(IB.getrs!(trans, F, ipiv, copy(B), IB.Reference()), expected)
    end
end

@testitem "Float16: the factorizations reject vectorized and widened inner algorithms" tags = [:other] setup = [
    TestUtils,
] begin
    using LinearAlgebra
    const IB = InnerBLAS
    ref = IB.Reference()
    unpacked = IB.Unpacked{8,1,6,1}()
    wide = IB.Widened{Float32}(ref)
    for T in (Float16, ComplexF16)
        n = 6
        A = Matrix{T}(4I, n, n)
        for alg in (IB.Blocked(4, unpacked, ref), IB.Blocked(4, ref, unpacked),
                    IB.Blocked(4, wide, ref), IB.Blocked(4, ref, wide), IB.Vectorized{4,2}(), wide)
            W = copy(A)
            @test_throws ArgumentError IB.potrf!('L', W, alg)
            @test_throws ArgumentError IB.getrf!(W, zeros(Int, n), alg)
            @test W == A
        end
        # trtri! does not use `update`, the product algorithm of potri!.
        for alg in (IB.Blocked(4, ref, unpacked, ref), IB.Blocked(4, ref, ref, IB.Vectorized{4,2}()),
                    IB.Blocked(4, ref, wide, ref), IB.Vectorized{4,2}(), wide)
            W = copy(A)
            @test_throws ArgumentError IB.trtri!('U', 'N', W, alg)
            @test_throws ArgumentError IB.potri!('U', W, alg)
            @test W == A
        end
        for alg in (IB.Blocked(4, unpacked, ref, ref), IB.Blocked(4, wide, ref, ref))
            W = copy(A)
            @test_throws ArgumentError IB.potri!('U', W, alg)
            @test W == A
        end
        for alg in (IB.Unblocked(IB.Nrm2Sequential{4,2}(), ref, ref),
                    IB.Unblocked(ref, IB.Vectorized{4,2}(), ref), IB.Unblocked(ref, ref, wide),
                    IB.Blocked(4, unpacked, ref, ref), wide)
            W = copy(A)
            @test_throws ArgumentError IB.geqrf!(W, zeros(T, n), alg)
            @test W == A
        end
        B = ones(T, n, 2)
        for alg in (unpacked, IB.Packed{4,1,3,1}(8, 4, 6), wide)
            @test_throws ArgumentError IB.potrs!('L', A, copy(B), alg)
            @test_throws ArgumentError IB.getrs!('N', A, collect(1:n), copy(B), alg)
        end
    end
end

@testitem "Float16: allocation of the factorizations, inverses and solves" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float16, ComplexF16)
        M, V, P = Matrix{T}, Vector{T}, Vector{Int}
        blocked = typeof(IB.Blocked(8, IB.Reference(), IB.Reference()))
        blocked3 = typeof(IB.Blocked(8, IB.Reference(), IB.Reference(), IB.Reference()))
        @test isempty(allocations(IB.potrf!, Char, M))
        @test isempty(allocations(IB.potrf!, Char, M, blocked))
        @test isempty(allocations(IB.getrf!, M, P))
        @test isempty(allocations(IB.getrf!, M, P, blocked))
        @test isempty(allocations(IB.geqrf!, M, V))
        @test isempty(allocations(IB.geqrf!, M, V, Vector{UInt8}, blocked3))
        @test isempty(allocations(IB.trtri!, Char, Char, M))
        @test isempty(allocations(IB.trtri!, Char, Char, M, blocked3))
        @test isempty(allocations(IB.potri!, Char, M))
        @test isempty(allocations(IB.potri!, Char, M, blocked3))
        @test isempty(allocations(IB.potrs!, Char, M, M))
        @test isempty(allocations(IB.getrs!, Char, M, P, M))
    end
end
