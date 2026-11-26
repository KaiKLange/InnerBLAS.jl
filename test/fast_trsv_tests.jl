# Tests of `trsv!` with `op(A)` transposed and `Fast` (src/level2/trsv_blocked.jl):
# the selection of `BlockedTrsv` and the default it keeps, determinism, the
# residual within the Fast bound and against the BLAS, around the block and
# order boundaries, layouts, allocation and the depth.

@testitem "Fast: trsv! with op(A) transposed solves by blocks" tags = [:other] setup = [
    TestUtils, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2321)
    worst = WorstRatios()
    random = random_sizes(rng, 2, 100, 300)
    # The block size of each type, with the lanes below and from the order
    # of the narrow vectors, the one-block remainders after the order and
    # after the narrow order and a size with a partial last block.
    narrow_order = IB.FAST_NARROW_ORDERS.trsv
    function blocks(T)
        order = IB.trsv_fast_order(T)
        lanes(n) = IB.vector_width(IB.fast_transposed(IB.trsv!, T, n))
        nb = IB.trsv_fast_block(T, lanes(order + 1))
        wb = IB.trsv_fast_block(T, lanes(narrow_order))
        return nb, unique([1, 7, order - 1, order, order + 1, order + nb - 1, order + nb,
                           order + nb + 1, max(3nb, order) + 5, narrow_order - 1,
                           narrow_order + wb - 1, narrow_order + wb + 1, random...])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in ('U', 'L'),
        trans in ('N', 'T', 'C'), diag in ('U', 'N'), n in blocks(T)[2]

        nb = blocks(T)[1]
        order = IB.trsv_fast_order(T)
        R = real(reference_type(T))
        K = T <: Complex ? R(2) : one(R)
        A, x = triangular_operands(rng, T, uplo, diag, n)
        d = IB.default_algorithm(IB.trsv!, A, x)
        y = IB.trsv!(uplo, trans, diag, A, copy(x), IB.Fast())
        # The selection: the blocks for op(A) transposed from the order on,
        # the default otherwise, with 8 lanes for the types of 16 below
        # FAST_NARROW_ORDERS; the same bits on every call.
        narrow = trans == 'N' ? d : IB.fast_narrow(IB.trsv!, d, IB.Trans(), n)
        expected = trans != 'N' && n > order ?
                   IB.trsv!(uplo, trans, diag, A, copy(x), IB.BlockedTrsv{typeof(narrow).parameters...}()) :
                   IB.trsv!(uplo, trans, diag, A, copy(x), narrow)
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
        n in (order + 1, max(3nb, order) + 5) || continue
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

@testitem "Fast: trsv! blocks, allocation and depth" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    P = typeof(IB.Fast())
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        order = IB.trsv_fast_order(T)
        n = order + 1
        M, V = Matrix{T}, Vector{T}
        # test/trsv_tests.jl checks the call without a workspace, which is this one.
        @test isempty(allocations(IB.trsv!, Char, Char, Char, M, V, Vector{UInt8}, P))
        @test IB.trsv_workspace_size(T, n, IB.Fast()) == n * sizeof(T) + 63
        reference = IB.rounding_depth(IB.trsv!, IB.Reference(), T, n)
        @test IB.rounding_depth(IB.trsv!, IB.Fast(), T, n) >= reference
        @test IB.rounding_depth(IB.trsv!, IB.Fast(), T, order) ==
              IB.rounding_depth(IB.trsv!, IB.Reference(), T, order)
        @test IB.underflow_weight(IB.trsv!, IB.Fast(), T, n) >=
              IB.underflow_weight(IB.trsv!, IB.Reference(), T, n)
    end
    @test IB.rounding_depth(IB.trsv!, IB.Fast(), Float16, 200) ==
          IB.rounding_depth(IB.trsv!, IB.Reference(), Float16, 200)
end

@testitem "Fast: narrow vectors for transposed trmv! and trsv! of 16 lanes" tags = [:other] setup = [
    TestUtils, TriangularCases,
] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2341)
    orders = IB.FAST_NARROW_ORDERS
    for T in (Float32, ComplexF32, Float64, ComplexF64), uplo in ('U', 'L'), trans in ('T', 'C'),
        n in (1, orders.trsv - 1, orders.trsv, orders.trmv - 1, orders.trmv)
        A, x = triangular_operands(rng, T, uplo, 'N', n)
        d = IB.default_algorithm(IB.trmv!, A, x)
        W, U = typeof(d).parameters
        narrow_m = W == 16 && n < orders.trmv
        expected = narrow_m ? IB.trmv!(uplo, trans, 'N', A, copy(x), IB.Vectorized{8,U}()) :
                   IB.trmv!(uplo, trans, 'N', A, copy(x), IB.fast_peeled(d, IB.peel_size(IB.trmv!, d, IB.op_flag(trans, T), A)))
        @test bits_equal(IB.trmv!(uplo, trans, 'N', A, copy(x), IB.Fast()), expected)
        @test IB.rounding_depth(IB.trmv!, IB.Fast(), T, n) >=
              IB.rounding_depth(IB.trmv!, IB.Vectorized{8,U}(), T, n)
        narrow_s = W == 16 && n < orders.trsv
        @test (IB.fast_narrow(IB.trsv!, d, IB.Trans(), n) !== d) == narrow_s
    end
end
