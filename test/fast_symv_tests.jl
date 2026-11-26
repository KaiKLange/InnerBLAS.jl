# Tests of `symv!` and `hemv!` with `Fast` (src/level2/symv_fused.jl): the
# selection of `FusedSymv`, the default up to `FAST_SYMV_DEFAULT_ORDERS` and
# the fallback to the default, determinism,
# accuracy within the Fast bound against higher precision and the BLAS, the
# other triangle and the imaginary diagonal not read, the sign of zero sums,
# layouts, allocation and concurrent calls.

@testitem "Fast: symv! and hemv! sum the other triangle's products in lanes" tags = [:other] setup = [
    TestUtils, SymvCases, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2311)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.symv!, zeros(T, 0, 0), zeros(T, 0), zeros(T, 0))
        fused = IB.fused_symv(d, T)
        @test fused isa IB.FusedSymv
        W = typeof(d).parameters[1]
        C = IB.SYMV_FUSED_COLUMNS
        orders = values(IB.type_entry(IB.FAST_SYMV_DEFAULT_ORDERS, T))
        for n in [0:(3W + 1); (C * W - 1):(C * W + 1); random_sizes(rng, 3, 40, 200);
                  orders...; (orders .+ 1)...],
            uplo in ('U', 'L'), f in (IB.symv!, IB.hemv!), (α, β) in symv_scalars(T)
            herm = f === IB.hemv! && T <: Complex
            # The default up to the order of the type and triangle, the fused
            # columns above it.
            selected = n <= IB.fast_symv_default_order(T, IB.uplo_flag(uplo)) ? d : fused
            # The other triangle holds NaN and the diagonal of a complex
            # matrix a nonzero imaginary part, which hemv! must not read.
            A = symmetric_matrix(rng, T, uplo, n)
            x = test_randn(rng, T, n)
            y = iszero(β) ? nan_filled(T, n) : test_randn(rng, T, n)
            ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
            Mr = op_symmetric(reference_type(T), A, uplo, herm)
            yr = iszero(β) ? zeros(reference_type(T), n) : to_reference(y)
            exact = to_reference(α) .* (Mr * to_reference(x)) .+ to_reference(β) .* yr
            S = abs(to_reference(α)) .* (abs.(Mr) * abs.(to_reference(x))) .+
                abs(to_reference(β)) .* abs.(yr)
            D = IB.rounding_depth(f, IB.Fast(), T, n)
            μ = IB.underflow_weight(f, IB.Fast(), T, α, n)
            bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
            Az = replace(A, T(NaN) => zero(T))
            library = herm ? BLAS.hemv!(uplo, T(α), Az, x, T(β), iszero(β) ? zeros(T, n) : copy(y)) :
                      BLAS.symv!(uplo, T(α), Az, x, T(β), iszero(β) ? zeros(T, n) : copy(y))
            for w in (nothing, ws)
                args = w === nothing ? () : (w,)
                r = f(uplo, α, A, x, β, copy(y), args..., IB.Fast())
                # The selection: the bits of the explicit algorithm, the same
                # on every call.
                @test bits_equal(r, f(uplo, α, A, x, β, copy(y), args..., selected))
                @test bits_equal(r, f(uplo, α, A, x, β, copy(y), args..., IB.Fast()))
                # The fused columns at every order, within the Fast bound.
                for r in (r, f(uplo, α, A, x, β, copy(y), args..., fused))
                    @test record!(worst, (T, f), error_ratio(r, exact, bound)) <= 1
                    @test record!(worst, (T, f, :BLAS),
                                  error_ratio(r, to_reference(library),
                                              library_bound(S, D, n, T))) <= 1
                end
            end
            # Without a workspace the sums are in a buffer on the stack.
            @test bits_equal(f(uplo, α, A, x, β, copy(y), IB.Fast()),
                             f(uplo, α, A, x, β, copy(y), ws, IB.Fast()))
            # Strided operands take the default; the layouts of y keep the
            # fused sums with a workspace.
            n in (1, W - 1, W, W + 1, 2W + 3) || continue
            expected = f(uplo, α, A, x, β, copy(y), ws, IB.Fast())
            for (name, Av) in matrix_variants(A)
                other = IB.layout(Av) isa IB.UnitStride ? selected : d
                @test bits_equal(f(uplo, α, Av, x, β, copy(y), ws, IB.Fast()),
                                 f(uplo, α, Av, x, β, copy(y), ws, other))
            end
            for (_, xv) in vector_variants(x)
                other = IB.layout(xv) isa IB.UnitStride ? selected : d
                @test bits_equal(f(uplo, α, A, xv, β, copy(y), ws, IB.Fast()),
                                 f(uplo, α, A, xv, β, copy(y), ws, other))
            end
            for (_, yv) in vector_variants(y)
                @test bits_equal(collect(f(uplo, α, A, x, β, yv, ws, IB.Fast())), expected)
            end
        end
    end
    report(worst, "Fast symv!, hemv!")
end

@testitem "Fast: symv! and hemv! keep the sign of zero sums" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    # Products that are all -0.0 and outputs of -0.0: the sums start at
    # +0.0 as in the default, so the results have the default's signs.
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (1, 3, 9, 17, 33, 70),
        uplo in ('U', 'L'), f in (IB.symv!, IB.hemv!)
        A = fill(T <: Complex ? T(1, 0) : T(1), n, n)
        x = fill(T <: Complex ? T(-0.0, -0.0) : T(-0.0), n)
        ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
        for β in (0, 1)
            y0 = fill(T <: Complex ? T(-0.0, -0.0) : T(-0.0), n)
            @test bits_equal(f(uplo, 1, A, x, β, copy(y0), ws, IB.Fast()),
                             f(uplo, 1, A, x, β, copy(y0),
                               IB.default_algorithm(IB.symv!, A, x, y0)))
        end
    end
end

@testitem "Fast: symv! and hemv! allocation, concurrent calls and depth" tags = [:other, :allocation] setup = [
    TestUtils,
] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2312)
    P = typeof(IB.Fast())
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.symv!, IB.hemv!)
        V, M, Ws = Vector{T}, Matrix{T}, Vector{UInt8}
        @test isempty(allocations(f, Char, T, M, V, T, V, P))
        @test isempty(allocations(f, Char, T, M, V, T, V, Ws, P))
        @test isempty(allocations(f, Char, T, M, typeof(view(zeros(T, 4), 1:2:3)), T,
                                  typeof(view(zeros(T, 4), 4:-1:1)), Ws, P))
        n = 37
        A = test_randn(rng, T, n, n)
        x, y0 = test_randn(rng, T, n), test_randn(rng, T, n)
        ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
        call(out) = f('L', T(0.7), A, x, T(0.5), copyto!(out.y, y0), out.ws, IB.Fast())
        @test concurrent_results_match(call, () -> (; y=copy(y0), ws=copy(ws)), (A, x))
        # The lane tree, the rows left and the sum before them beyond the
        # reference chain.
        W = typeof(IB.default_gemv(T)).parameters[1]
        reference = IB.rounding_depth(f, IB.Reference(), T, n)
        @test IB.rounding_depth(f, IB.Fast(), T, n) == reference + trailing_zeros(W) + 2
        @test IB.rounding_depth(f, IB.Fast(), T, 0) == 0
        @test IB.symv_workspace_size(T, n, IB.Fast()) == IB.symv_workspace_size(T, n)
    end
    # The larger buffers on the stack, for more accumulators than the one
    # before holds, and a strided y; without a workspace as with one.
    for T in (Float64, ComplexF64), uplo in ('U', 'L'), tier in (1, 2)
        n = IB.SYMV_STACK_BYTES[tier] ÷ sizeof(T) + 3
        A = test_randn(rng, T, n, n)
        x, y0 = test_randn(rng, T, n), test_randn(rng, T, 2n)
        ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
        for y in (() -> y0[1:n], () -> view(copy(y0), 1:2:(2n)))
            @test bits_equal(collect(IB.hemv!(uplo, T(0.7), A, x, T(0.5), y(), IB.Fast())),
                             collect(IB.hemv!(uplo, T(0.7), A, x, T(0.5), y(), ws, IB.Fast())))
        end
    end
    # Element types without a vectorized default keep its depth.
    @test IB.rounding_depth(IB.symv!, IB.Fast(), Float16, 9) ==
          IB.rounding_depth(IB.symv!, IB.Reference(), Float16, 9)
end
