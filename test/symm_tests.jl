# Tests of `symm!` and `hemm!`: the bits of `gemm!` on the dense
# symmetric or Hermitian matrix for every algorithm, side, triangle, scalar
# and layout, with and without a workspace; the other triangle and the
# imaginary diagonal of `hemm!` not read; accuracy in higher precision and
# against LinearAlgebra.BLAS; the quick paths, the workspace contract,
# mixed and integer types, errors, allocation, concurrent calls and the
# depths.

@testsetup module SymmCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export symm_algorithms, symm_scalars, symmetric_matrix, op_symmetric, dense_product
include(joinpath(@__DIR__, "support", "triangular_fixtures.jl"))
# The reference, the default of gemm! with its unpacked and packed drivers,
# and a packed algorithm with small blocks, so that small products take
# several blocks of each dimension.
function symm_algorithms(::Type{T}) where {T}
    d = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
    small = typeof(d.packed)(2 * IB.default_width(T), 5, 7)
    return (IB.Reference(), d, d.unpacked, d.packed, small)
end
symm_scalars(::Type{T}) where {T} =
    T <: Complex ? ((one(real(T)), zero(T)), (T(0.3, -1.1), T(-0.5, 0.25)), (real(T)(0.7), one(T))) :
    ((one(T), zero(T)), (T(-2.5), T(-0.5)), (T(0.7), one(T)))
# gemm! on the dense matrix with the same algorithm and workspace.
function dense_product(side, M, α, B, β, C, ws, alg)
    X, Y = side == 'L' ? (M, B) : (B, M)
    return ws === nothing ? IB.gemm!('N', 'N', α, X, Y, β, copy(C), alg) :
           IB.gemm!('N', 'N', α, X, Y, β, copy(C), ws, alg)
end
end

@testitem "symm!, hemm!: the bits of gemm! on the dense matrix" tags = [:structured] setup = [
    TestUtils, SymmCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2801)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in symm_algorithms(T)
        W = IB.default_width(T)
        shapes = [(k, 3) for k in 0:(2W + 1)]
        append!(shapes, [(3, k) for k in 0:(2W + 1)])
        append!(shapes, [(m, n) for (m, n) in zip(random_sizes(rng, 3, 20, 80),
                                                  random_sizes(rng, 3, 20, 80))])
        for (m, n) in shapes, side in ('L', 'R'), uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!),
            (α, β) in symm_scalars(T)
            # hemm! of a real type is symm! after the first line of its entry.
            f === IB.hemm! && T <: Real && continue
            herm = f === IB.hemm! && T <: Complex
            k = side == 'L' ? m : n
            A = symmetric_matrix(rng, T, uplo, k)
            B = test_randn(rng, T, m, n)
            C = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            M = op_symmetric(T, A, uplo, herm)
            ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
            expected = dense_product(side, M, α, B, β, C, ws, alg)
            @test bits_equal(f(side, uplo, α, A, B, β, copy(C), ws, alg), expected)
            if !(alg isa IB.Packed)
                @test bits_equal(f(side, uplo, α, A, B, β, copy(C), alg),
                                 dense_product(side, M, α, B, β, C, nothing, alg))
            end
            # Every layout of each operand, the others dense, at the shapes
            # around one vector, with a zero and a nonzero β: a C without
            # unit-stride columns takes the reference loops.
            (m in (1, W - 1, W, W + 1, 2W + 1) && n == 3) || continue
            (α, β) == first(symm_scalars(T)) || (α, β) == symm_scalars(T)[2] || continue
            for (_, Av) in matrix_variants(A)
                @test bits_equal(f(side, uplo, α, Av, B, β, copy(C), ws, alg), expected)
            end
            for (_, Bv) in matrix_variants(B)
                @test bits_equal(f(side, uplo, α, A, Bv, β, copy(C), ws, alg), expected)
            end
            for (_, Cv) in matrix_variants(C)
                @test bits_equal(collect(f(side, uplo, α, A, B, β, Cv, ws, alg)), expected)
            end
        end
    end
end

@testitem "symm!, hemm!: the dense matrix of a small order" tags = [:structured] setup = [
    TestUtils, SymmCases,
] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2805)
    # With a workspace of the query, BySize multiplies by the dense matrix of
    # the view for small orders, from the blocks of the stored triangle and
    # their transposes; the bits are those of its packed algorithm, which
    # packs the view, and of gemm! on the dense matrix. The orders cross the
    # blocks of the copy and the order limits of each tile: up to `wide` for
    # every B, and up to `limit` for a B with at most 16 columns (A on the
    # left) or rows, which the shapes with 17 take beyond `wide`.
    for T in (Float32, Float64, ComplexF32, ComplexF64), profile in (:default, :avx512)
        alg = profile === :default ? IB.default_gemm(T) : IB.gemm_profile(T, profile).bysize
        P = 64 ÷ sizeof(T)
        limit = IB.symm_dense_max_order(T, alg)
        wide = IB.symm_dense_wide_order(T, alg)
        @test wide <= limit <= max(wide, 64)
        @test IB.symm_dense_order(T, wide, 1000, alg)
        @test IB.symm_dense_order(T, limit, 16, alg)
        @test !IB.symm_dense_order(T, limit + 1, 1, alg)
        if limit > wide
            @test !IB.symm_dense_order(T, wide + 1, 17, alg)
            # The query covers the copy only for the shapes that take it.
            @test IB.symm_workspace_size(T, 'L', limit, 17, alg) ==
                  IB.symm_minimum_workspace(:symm_workspace_size, T, 'L', limit, 17, alg)
            @test IB.symm_workspace_size(T, 'L', limit, 16, alg) >=
                  IB.symm_dense_bytes(T, limit) +
                  IB.gemm_workspace_size(T, limit, 16, limit, alg)
        end
        orders = filter(<=(limit + 1), unique([1:(P + 2); 2P - 1; 2P; 2P + 1; 3P + 2;
                                                wide; wide + 1; limit - 1; limit; limit + 1]))
        for k in orders, other in (5, 17), side in ('L', 'R'), uplo in ('U', 'L'),
            f in (IB.symm!, IB.hemm!)

            other == 17 && k ∉ (wide, wide + 1, limit) && continue
            herm = f === IB.hemm! && T <: Complex
            m, n = side == 'L' ? (k, other) : (other == 5 ? 3 : other, k)
            A = symmetric_matrix(rng, T, uplo, k)
            B, C = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            α, β = T <: Complex ? (T(0.3, -1.1), T(-0.5, 0.25)) : (T(0.7), T(-0.5))
            ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
            pws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg.packed))
            expected = f(side, uplo, α, A, B, β, copy(C), pws, alg.packed)
            @test bits_equal(f(side, uplo, α, A, B, β, copy(C), ws, alg), expected)
            M = op_symmetric(T, A, uplo, herm)
            @test bits_equal(dense_product(side, M, α, B, β, C, ws, alg), expected)
        end
    end
end

@testitem "symm!, hemm!: thin products take the unpacked driver with a workspace" tags = [
    :structured,
] setup = [TestUtils, SymmCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2806)
    # Beyond the dense orders, a BySize product with a workspace whose B has
    # at most SYMM_THIN.left columns (A on the left) or SYMM_THIN.right rows
    # (A on the right) takes the unpacked driver, and one with more the packed
    # driver: both give the
    # bits of the packed algorithm, of the call without a workspace and of
    # gemm! on the dense matrix, also over several blocks of kc steps.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        alg = IB.default_gemm(T)
        limit = IB.symm_dense_max_order(T, alg)
        for k in (limit + 1, limit + 13, 300), other in 1:(IB.SYMM_THIN.right + 1),
            side in ('L', 'R'), uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!)

            herm = f === IB.hemm! && T <: Complex
            m, n = side == 'L' ? (k, other) : (other, k)
            A = symmetric_matrix(rng, T, uplo, k)
            B = test_randn(rng, T, m, n)
            α, β = rand(rng, symm_scalars(T))
            C = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
            pws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg.packed))
            expected = f(side, uplo, α, A, B, β, copy(C), pws, alg.packed)
            @test bits_equal(f(side, uplo, α, A, B, β, copy(C), ws, alg), expected)
            @test bits_equal(f(side, uplo, α, A, B, β, copy(C), alg), expected)
            M = op_symmetric(T, A, uplo, herm)
            @test bits_equal(dense_product(side, M, α, B, β, C, nothing, alg), expected)
        end
    end
    d = IB.default_gemm(Float64)
    @test IB.symm_thin(d, true, IB.SYMM_THIN.left) &&
          !IB.symm_thin(d, true, IB.SYMM_THIN.left + 1)
    @test IB.symm_thin(d, false, IB.SYMM_THIN.right) &&
          !IB.symm_thin(d, false, IB.SYMM_THIN.right + 1)
    @test !IB.symm_thin(d.packed, true, 1)
end

@testitem "symm!, hemm!: accuracy" tags = [:structured] setup = [TestUtils, SymmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2802)
    worst = WorstRatios()
    # The reference, the default and the small packed blocks: the other
    # algorithms give the bits of gemm! with them, which the item above checks.
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in symm_algorithms(T)[[1, 2, 5]]
        for (m, n) in [(5, 7), (7, 5), (40, 33), (33, 40), (130, 20), (20, 130)],
            side in ('L', 'R'), uplo in ('U', 'L'), f in (IB.symm!, IB.hemm!),
            (α, β) in symm_scalars(T)
            herm = f === IB.hemm! && T <: Complex
            k = side == 'L' ? m : n
            A = symmetric_matrix(rng, T, uplo, k)
            B, C = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.symm_workspace_size(T, side, m, n, alg))
            r = f(side, uplo, α, A, B, β, copy(C), ws, alg)
            Mr = op_symmetric(reference_type(T), A, uplo, herm)
            Br, Cr = to_reference(B), to_reference(C)
            prod = side == 'L' ? Mr * Br : Br * Mr
            aprod = side == 'L' ? abs.(Mr) * abs.(Br) : abs.(Br) * abs.(Mr)
            exact = to_reference(α) .* prod .+ to_reference(β) .* Cr
            S = abs(to_reference(α)) .* aprod .+ abs(to_reference(β)) .* abs.(Cr)
            D = IB.rounding_depth(f, alg, T, m, n, k)
            μ = IB.underflow_weight(f, alg, T, α, m, n, k)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            @test record!(worst, (T, f, alg), error_ratio(r, exact, bound)) <= 1
            # The BLAS on the stored triangle with zeros elsewhere and a real
            # diagonal for hemm!.
            Az = replace(A, T(NaN) => zero(T))
            herm && foreach(i -> (Az[i, i] = real(Az[i, i])), 1:k)
            library = herm ? BLAS.hemm!(side, uplo, T(α), Az, B, T(β), copy(C)) :
                      BLAS.symm!(side, uplo, T(α), Az, B, T(β), copy(C))
            @test record!(worst, (T, f, alg, :BLAS),
                          error_ratio(r, to_reference(library), library_bound(S, D, k, T))) <= 1
        end
    end
    report(worst, "symm!, hemm!")
end

@testitem "symm!, hemm!: quick paths, workspace, mixed types and errors" tags = [:structured] setup = [
    TestUtils, SymmCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2803)
    for T in (Float64, ComplexF32), f in (IB.symm!, IB.hemm!), side in ('L', 'R')
        m, n = 6, 5
        k = side == 'L' ? m : n
        A = symmetric_matrix(rng, T, 'U', k)
        B, C = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        # An empty C returns C; α == 0 scales C without reading A or B; β == 0
        # overwrites a NaN C.
        E = zeros(T, 0, 3)
        @test f(side, 'U', α, zeros(T, side == 'L' ? 0 : 3, side == 'L' ? 0 : 3),
                zeros(T, 0, 3), T(2), E) === E
        @test f(side, 'U', zero(T), nan_filled(T, k, k), nan_filled(T, m, n), T(2), copy(C)) ==
              2 .* C
        @test all(isfinite, f(side, 'U', α, A, B, zero(T), nan_filled(T, m, n)))
        # The workspace: the call needs that of the packed algorithm of the
        # default BySize, which runs with a workspace at every size, and the
        # query also covers the dense matrix of a small order; a short one is
        # rejected before any write, and the bits with one are those without.
        default = IB.default_algorithm(f, A, B, C)
        @test default isa IB.BySize && default === IB.default_algorithm(IB.gemm!, A, B, C)
        bytes = IB.symm_workspace_size(T, side, m, n)
        packed_bytes = IB.gemm_workspace_size(T, m, n, k, default.packed)
        @test bytes >= packed_bytes > 0
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), copy(C),
                                     zeros(UInt8, packed_bytes - 1))
        @test bits_equal(f(side, 'U', α, A, B, T(-0.5), copy(C), zeros(UInt8, packed_bytes)),
                         f(side, 'U', α, A, B, T(-0.5), copy(C)))
        @test IB.symm_workspace_size(T, side, m, n, IB.Reference()) == 0
        @test_throws ArgumentError IB.symm_workspace_size(T, 'X', m, n)
        packed = default.packed
        pbytes = IB.symm_workspace_size(T, side, m, n, packed)
        C1 = copy(C)
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), C1, zeros(UInt8, pbytes - 1), packed)
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), C1, packed)
        @test bits_equal(C1, C)
        expected = f(side, 'U', α, A, B, T(-0.5), copy(C))
        @test bits_equal(f(side, 'U', α, A, B, T(-0.5), copy(C), zeros(UInt8, bytes + 7)), expected)
        # Errors before any write.
        @test_throws DimensionMismatch f(side, 'U', α, A[1:(k - 1), 1:(k - 1)], B, one(T), C1)
        @test_throws DimensionMismatch f(side, 'U', α, A, B[1:(m - 1), :], one(T), C1)
        @test_throws DimensionMismatch f(side, 'U', α, A, B, one(T), C1[:, 1:(n - 1)])
        @test_throws ArgumentError f('X', 'U', α, A, B, one(T), C1)
        @test_throws ArgumentError f(side, 'X', α, A, B, one(T), C1)
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), C1, IB.Vectorized{4,2}())
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), C1,
                                     IB.Widened{Float64}(IB.Vectorized{8,2}()))
        @test_throws ArgumentError f(side, 'U', α, A, B, one(T), rand(Int, m, n))
        @test bits_equal(C1, C)
        T <: Real && @test_throws ArgumentError f(side, 'U', 1.0 + 1.0im, A, B, one(T), C1)
        # Mixed element types take the reference in the promoted type.
        Bm = Float32.(real.(B))
        @test IB.default_algorithm(f, A, Bm, C) === IB.Reference()
        @test bits_equal(f(side, 'U', α, A, Bm, one(T), copy(C)),
                         f(side, 'U', α, A, T.(Bm), one(T), copy(C), IB.Reference()))
    end
    # A narrow complex integer A with a wider compute type: each element is
    # converted before it is conjugated, so the imaginary minimum of Int8
    # mirrors to +128, as the dense Hermitian matrix in ComplexF64 and hemv!
    # give it.
    for uplo in ('U', 'L'), side in ('L', 'R')
        A8 = uplo == 'U' ? Complex{Int8}[3 1-128im; 0 -2] : Complex{Int8}[3 0; 1+127im -2]
        M = ComplexF64.(A8)
        uplo == 'U' ? (M[2, 1] = conj(M[1, 2])) : (M[1, 2] = conj(M[2, 1]))
        Bm = ComplexF64[1 2; -1 0.5]
        expected = side == 'L' ? M * Bm : Bm * M
        @test IB.hemm!(side, uplo, 1, A8, Bm, 0, zeros(ComplexF64, 2, 2), IB.Reference()) == expected
        @test IB.hemm!(side, uplo, 1, A8, Bm, 0, zeros(ComplexF64, 2, 2)) == expected
        @test IB.hemv!(uplo, 1, A8, Bm[:, 1], 0, zeros(ComplexF64, 2)) == M * Bm[:, 1]
    end
    # Integer components, as gemm! accepts them: exact against the dense
    # product, with the other triangle not read.
    A = [2 7 7; 1 3 7; -4 5 -2]
    B = [1 2; -3 4; 5 -6]
    M = [2 1 -4; 1 3 5; -4 5 -2]
    @test IB.symm!('L', 'L', 2, A, B, 1, copy(B)) == 2 * (M * B) + B
    @test IB.symm!('R', 'L', 1, A, Matrix(B'), 0, zeros(Int, 2, 3)) == B' * M
    # The widened reference computes Float16 data in Float32.
    rngh = StableRNG(2804)
    h = Float16.(randn(rngh, 4, 4))
    hb = Float16.(randn(rngh, 4, 3))
    @test IB.symm!('L', 'U', 0.5, h, hb, 0.25, copy(hb), IB.Widened{Float32}(IB.Reference())) ==
          Float16.(IB.symm!('L', 'U', 0.5f0, Float32.(h), Float32.(hb), 0.25f0, Float32.(hb),
                            IB.Reference()))
end

@testitem "symm!, hemm!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [
    TestUtils, SymmCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2805)
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.symm!, IB.hemm!)
        # hemm! of a real type is symm! after the first line of its entry,
        # which the contract items check (test/contract_tests.jl).
        f === IB.hemm! && T <: Real && continue
        M, Ws = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(f, Char, Char, T, M, M, T, M,
                                  typeof(IB.default_algorithm(f, T))))
        @test isempty(allocations(f, Char, Char, real(T), M, M, real(T), M, Ws))
        @test isempty(allocations(f, Char, Char, T, M, M, T, M, IB.Reference))
        default = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
        @test isempty(allocations(f, Char, Char, T, M, M, T, M, Ws, typeof(default.packed)))
        Ms = typeof(view(zeros(T, 4, 4), 1:2:3, :))
        @test isempty(allocations(f, Char, Char, T, Ms, M, T, M, Ws))
        @test isempty(allocations(f, Char, Char, T, Ms, M, T, M,
                                  typeof(IB.default_algorithm(f, T))))
        m, n = 70, 50
        A = symmetric_matrix(rng, T, 'L', m)
        B, C0 = test_randn(rng, T, m, n), test_randn(rng, T, m, n)
        α = T <: Complex ? T(0.3, -1.1) : T(0.7)
        ws = zeros(UInt8, IB.symm_workspace_size(T, 'L', m, n))
        # Each task owns an output and a workspace.
        call(out) = f('L', 'L', α, A, B, T(0.5), copyto!(out.C, C0), out.ws)
        @test concurrent_results_match(call, () -> (; C=copy(C0), ws=copy(ws)), (A, B))
        for alg in symm_algorithms(T)
            @test IB.rounding_depth(f, alg, T, m, n, m) ==
                  IB.rounding_depth(IB.gemm!, alg, T, m, n, m)
            @test IB.underflow_weight(f, alg, T, α, m, n, m) ==
                  IB.underflow_weight(IB.gemm!, alg, T, α, m, n, m)
        end
        @test IB.rounding_depth(f, IB.Reference(), T, 0, n, 0) == 0
    end
    @test IB.default_algorithm(IB.hemm!, zeros(Float16, 2, 2), zeros(Float16, 2, 2),
                               zeros(Float16, 2, 2)) === IB.Reference()
end
