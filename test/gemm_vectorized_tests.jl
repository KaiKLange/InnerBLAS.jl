# Tests of the Vectorized algorithm of `gemm!`, each element of C as an
# element of the 'T' and 'C' forms of the vectorized `gemv!`: the bits of
# that element for every pair of flags, size, layout and scalar pair, β == 0
# with a NaN-filled output, accuracy, allocation, and the factorizations
# that reject it.

@testsetup module GemmDots
using InnerBLAS
export dots_oracle
const IB = InnerBLAS
# C after gemm! with the Vectorized algorithm `alg`, written with gemv! on
# copies: column j of C by the 'T' or 'C' form on the stored rows of op(A)
# and column j of op(B); for op(B) = Bᴴ, the conjugate of the sum with the
# conjugation of op(A) exchanged, finished as gemv! finishes an element.
function dots_oracle(ta, tb, α, A, B, β, C0, alg)
    T = eltype(C0)
    m, n = size(C0)
    As = ta == 'N' ? Matrix(transpose(A)) : Matrix(A)
    fl = ta == 'C' ? 'C' : 'T'
    E = Matrix(C0)
    for j in 1:n
        x = tb == 'N' ? B[:, j] : B[j, :]
        if tb == 'C' && T <: Complex
            s = zeros(T, m)
            IB.gemv!(fl == 'C' ? 'T' : 'C', one(real(T)), As, x, zero(real(T)), s, alg)
            for i in 1:m
                E[i, j] = IB.finish(α, β, conj(s[i]), IB.ElementLoad(view(E, :, j), i))
            end
        else
            y = E[:, j]
            IB.gemv!(fl, α, As, x, β, y, alg)
            E[:, j] = y
        end
    end
    return E
end
end

@testitem "gemm!: Vectorized has the bits of the elements of gemv!" tags = [:products] setup = [
    TestUtils, GemmDots,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4101)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        W, U = IB.default_width(T), T <: Complex ? 2 : 4
        alg = IB.Vectorized{W,U}()
        R = real(T)
        scalars = T <: Complex ? ((R(0.7), zero(R)), (T(0.3 - 1.1im), T(-0.5 + 0.9im))) :
                  ((R(0.7), zero(R)), (R(-1.3), R(0.4)))
        # Every number of rows up to three groups, every number of columns
        # up to three blocks of the transposed rows, every inner dimension up
        # to three vectors, and a long one.
        H = IB.DOTS_ROW_COLUMNS
        shapes = [[(m, 2, 2W + 3) for m in 0:(3U + 1)]; [(3, n, 9) for n in 0:3];
                  [(2IB.DOTS_ROWS + 1, n, W + 3) for n in 0:(3H + 1)];
                  [(2, 3, k) for k in 0:(3W + 1)]; [(5, 2, 1000)]]
        for (m, n, k) in shapes, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'),
            (α, β) in scalars

            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            expected = k == 0 ? IB.gemm!(ta, tb, α, A, B, β, copy(C0), IB.Reference()) :
                       dots_oracle(ta, tb, α, A, B, β, iszero(β) ? zeros(T, m, n) : C0,
                                   alg)
            @test bits_equal(IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg), expected)
            # Every layout of A, B and C.
            As, Bs, Cs = matrix_variants(A), matrix_variants(B), matrix_variants(C0)
            for i in 1:4
                Cv = Cs[i][2]
                IB.gemm!(ta, tb, α, As[i][2], Bs[mod1(i + 1, 4)][2], β, Cv, alg)
                @test bits_equal(collect(Cv), expected)
            end
        end
    end
end

@testitem "gemm!: Vectorized accuracy" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(4102)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        alg = IB.Vectorized{IB.default_width(T),T <: Complex ? 2 : 4}()
        for (m, n, k) in ((1, 1, 500), (3, 2, 77), (9, 4, 1000), (17, 3, 31)),
            ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')

            α, β = T(0.7), T(-0.3)
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, m, n)
            C = IB.gemm!(ta, tb, α, A, B, β, copy(C0), alg)
            exact = IB.gemm!(ta, tb, to_reference(α), to_reference(A), to_reference(B),
                             to_reference(β), to_reference(C0))
            opA, opB = op_matrix(ta, A), op_matrix(tb, B)
            S = abs(to_reference(α)) .* (abs.(to_reference(collect(opA))) *
                                         abs.(to_reference(collect(opB)))) .+
                abs(to_reference(β)) .* abs.(to_reference(C0))
            D = IB.rounding_depth(IB.gemm!, alg, T, m, n, k)
            μ = IB.underflow_weight(IB.gemm!, alg, T, α, m, n, k)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, ta, tb), error_ratio(C, exact, bound)) <= 1
        end
    end
    report(worst, "gemm! Vectorized")
end

@testitem "gemm!: Vectorized allocation and the factorizations that reject it" tags = [:products, :allocation] setup = [
    TestUtils,
] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        V = typeof(IB.Vectorized{IB.default_width(T),2}())
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, V))
        @test isempty(allocations(IB.gemm!, Char, Char, real(T), Ms, Ms, real(T), Ms, V))
        # Matrices of a byte workspace, whose layout depends on the address.
        bytes = zeros(UInt8, 1024)
        R = typeof(IB.workspace_matrix(T, bytes, 0, 2, 2))
        Rv = typeof(view(IB.workspace_matrix(T, bytes, 0, 4, 4), 1:2, 1:2))
        @test isempty(allocations(IB.gemm!, Char, Char, T, R, M, T, R, V))
        @test isempty(allocations(IB.gemm!, Char, Char, T, Rv, Rv, T, M, V))
        @test IB.gemm_workspace_size(T, 5, 5, 5, V()) == 0
    end
    # A matrix of reinterpreted bytes at an odd address takes the generic
    # layout and gives the bits of the same algorithm on a Matrix copy. The
    # matrices of a workspace are aligned (`workspace_matrix`).
    bytes = zeros(UInt8, 8 * 64 + 1)
    A = reshape(reinterpret(Float64, view(bytes, 2:(8 * 64 + 1))), 8, 8)
    A .= reshape(1:64, 8, 8) ./ 7
    @test IB.layout(A) isa IB.GenericLayout
    B, C = reshape(collect(1.0:64.0), 8, 8) ./ 3, fill(NaN, 8, 8)
    for ta in ('N', 'T')
        V = IB.Vectorized{8,2}()
        @test bits_equal(IB.gemm!(ta, 'N', 1.5, A, B, 0.0, copy(C), V),
                         IB.gemm!(ta, 'N', 1.5, Matrix(A), B, 0.0, copy(C), V))
    end
    # getrf! takes the blocks of the reference for its updates.
    d = IB.default_algorithm(IB.getrf!, zeros(2, 2), zeros(Int, 2))
    alg = IB.Blocked(d.nb, IB.Vectorized{8,4}(), d.solve, d.panel)
    @test_throws ArgumentError IB.getrf!(Matrix(1.0I, 3, 3), zeros(Int, 3), alg)
end
