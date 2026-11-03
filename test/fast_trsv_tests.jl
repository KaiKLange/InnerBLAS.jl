# Tests of `trsv!` with `op(A)` transposed and `Fast` (src/level2/trsv_blocked.jl):
# the selection of `BlockedTrsv` and the default it keeps, determinism, the
# residual within the Fast bound and against the BLAS, around the block and
# order boundaries, layouts, allocation and the depth.

@testitem "Fast: trsv! with op(A) transposed solves by blocks" setup = [
    TestUtils, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2321)
    worst = WorstRatios()
    nb, order = IB.TRSV_FAST_BLOCK, IB.TRSV_FAST_ORDER
    sizes = [1, 7, order - 1, order, order + 1, order + nb - 1, order + nb, order + nb + 1,
             3nb + 5, random_sizes(rng, 2, 100, 300)...]
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('U', 'N'), n in sizes

        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        A, x = triangular_operands(rng, T, uplo, diag, n)
        d = IB.default_algorithm(IB.trsv!, A, x)
        y = IB.trsv!(uplo, trans, diag, A, copy(x), IB.Fast())
        # The selection: the blocks for op(A) transposed from the order on,
        # the default otherwise; the same bits on every call.
        expected = trans != 'N' && n > order ?
                   IB.trsv!(uplo, trans, diag, A, copy(x), IB.BlockedTrsv{typeof(d).parameters...}()) :
                   IB.trsv!(uplo, trans, diag, A, copy(x), d)
        @test bits_equal(y, expected)
        @test bits_equal(y, IB.trsv!(uplo, trans, diag, A, copy(x), IB.Fast()))
        M = op_dense(to_reference, A, uplo, trans, diag)
        xr, yr = to_reference(x), to_reference(y)
        S = abs.(M) * abs.(yr) + abs.(xr)
        D = IB.rounding_depth(IB.trsv!, IB.Fast(), T, n)
        μ = IB.underflow_weight(IB.trsv!, IB.Fast(), T, n) + maximum(i -> abs(M[i, i]), 1:n)
        bound = product_bound(S, D, K, μ, T)
        @test record!(worst, (T, :trsv), residual_ratio(xr - M * yr, bound)) <= 1
        L = to_reference(BLAS.trsv!(uplo, trans, diag, A, copy(x)))
        library_residual = K * gamma_bound(library_solve_depth(T, n), T) .*
                           (abs.(M) * abs.(L) + abs.(xr))
        tol = abs.(inv(M)) * (K * gamma_bound(D, T) .* S .+ library_residual)
        @test record!(worst, (T, :trsv, :BLAS), error_ratio(y, L, tol)) <= 1
        # The layouts of A and x: unit stride takes the blocks, others the
        # default; the wrappers select as the character form.
        n in (order + 1, 3nb + 5) || continue
        for (_, Av) in matrix_variants(A)
            other = IB.layout(Av, x) isa IB.UnitStride ? expected :
                    IB.trsv!(uplo, trans, diag, Av, copy(x), d)
            @test bits_equal(IB.trsv!(uplo, trans, diag, Av, copy(x), IB.Fast()), other)
        end
        for (_, xv) in vector_variants(x)
            other = IB.layout(A, xv) isa IB.UnitStride ? expected :
                    collect(IB.trsv!(uplo, trans, diag, A, deepcopy(xv), d))
            @test bits_equal(collect(IB.trsv!(uplo, trans, diag, A, deepcopy(xv), IB.Fast())), other)
        end
    end
    report(worst, "Fast trsv!")
end

@testitem "Fast: trsv! blocks, allocation and depth" setup = [TestUtils] begin
    const IB = InnerBLAS
    P = typeof(IB.Fast())
    n = IB.TRSV_FAST_ORDER + 1
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, V = Matrix{T}, Vector{T}
        @test isempty(allocations(IB.trsv!, Char, Char, Char, M, V, P))
        @test isempty(allocations(IB.trsv!, Char, Char, Char, M, V, Vector{UInt8}, P))
        @test IB.trsv_workspace_size(T, n, IB.Fast()) == 0
        reference = IB.rounding_depth(IB.trsv!, IB.Reference(), T, n)
        @test IB.rounding_depth(IB.trsv!, IB.Fast(), T, n) >= reference
        @test IB.rounding_depth(IB.trsv!, IB.Fast(), T, IB.TRSV_FAST_ORDER) ==
              IB.rounding_depth(IB.trsv!, IB.Reference(), T, IB.TRSV_FAST_ORDER)
        @test IB.underflow_weight(IB.trsv!, IB.Fast(), T, n) >=
              IB.underflow_weight(IB.trsv!, IB.Reference(), T, n)
    end
    @test IB.rounding_depth(IB.trsv!, IB.Fast(), Float16, 200) ==
          IB.rounding_depth(IB.trsv!, IB.Reference(), Float16, 200)
end
