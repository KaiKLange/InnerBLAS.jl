# Tests of `symv!` and `hemv!`: the bits of
# `gemv!('N')` on the dense symmetric or Hermitian matrix for every
# algorithm and layout, with and without a workspace; the other triangle
# and the imaginary diagonal of `hemv!` not read; accuracy in higher
# precision and against LinearAlgebra.BLAS and the `Symmetric` and
# `Hermitian` wrappers; the quick paths, the workspace contract, errors,
# allocation, concurrent calls and the depths.

@testsetup module SymvCases
using InnerBLAS
export symv_algorithms, symv_scalars
symv_algorithms(::Type{T}) where {T} =
    unique((InnerBLAS.Reference(),
            InnerBLAS.default_algorithm(InnerBLAS.symv!, zeros(T, 0, 0), zeros(T, 0),
                                        zeros(T, 0)),
            InnerBLAS.Vectorized{2,3}(), InnerBLAS.Vectorized{16,1}(),
            InnerBLAS.Streaming{4,2}(0)))
symv_scalars(::Type{T}) where {T} =
    T <: Complex ? ((T(0.3 - 1.1im), zero(T)), (real(T)(0.7), one(T)), (T(0.3 - 1.1im), T(-0.5 + 0.25im))) :
    ((T(0.7), zero(T)), (T(0.7), one(T)), (T(-2.5), T(-0.5)))
end

@testitem "symv!, hemv!: the bits of gemv! on the dense matrix" tags = [:other] setup = [
    TestUtils, SymvCases, TriangularCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2301)
    for T in (Float32, Float64, ComplexF32, ComplexF64), alg in symv_algorithms(T)
        W = alg isa IB.Reference ? 4 : typeof(IB.loop_algorithm(alg)).parameters[1]
        # Full row blocks and their remainders, including every halving width,
        # and the orders around those up to which the default takes the
        # blocks of rows with a workspace or with y as the accumulators. In
        # the column form, every number of columns left after the groups and
        # pairs of groups of L columns, above these orders and for the
        # explicit algorithms from 4L.
        V = IB.symv_row_vectors(T)
        L = min(W, 8)
        orders = IB.symv_row_orders(T)
        for n in [0:(3W + 1); (V * W - 1):(V * W + 1); V * W + W - 1;
                  2V * W + 3; 2V * W + W - 1; random_sizes(rng, 2, 40, 150);
                  (4L):(6L); orders.upper:(orders.upper + 8);
                  orders.lower:(orders.lower + 8)],
            uplo in ('U', 'L'),
            f in (IB.symv!, IB.hemv!), (α, β) in symv_scalars(T)
            herm = f === IB.hemv! && T <: Complex
            # The other triangle holds NaN and the diagonal has a nonzero
            # imaginary part, which hemv! must not read.
            A = symmetric_matrix(rng, T, uplo, n)
            x = test_randn(rng, T, n)
            y = iszero(β) ? nan_filled(T, n) : test_randn(rng, T, n)
            M = op_symmetric(T, A, uplo, herm)
            expected = IB.gemv!('N', α, M, x, β, copy(y), IB.Reference())
            @test bits_equal(f(uplo, α, A, x, β, copy(y), alg), expected)
            ws = zeros(UInt8, IB.symv_workspace_size(T, n, alg))
            @test bits_equal(f(uplo, α, A, x, β, copy(y), ws, alg), expected)
            # Every layout of each operand, the others dense, at the sizes
            # around one vector, with a zero and a nonzero β: a strided y
            # takes the workspace with and the reference without one.
            n in (1, W - 1, W, W + 1, 2W + 3) || continue
            (α, β) == first(symv_scalars(T)) || (α, β) == last(symv_scalars(T)) || continue
            for (_, Av) in matrix_variants(A)
                @test bits_equal(f(uplo, α, Av, x, β, copy(y), ws, alg), expected)
            end
            for (_, xv) in vector_variants(x)
                @test bits_equal(f(uplo, α, A, xv, β, copy(y), ws, alg), expected)
            end
            for (_, yv) in vector_variants(y)
                @test bits_equal(collect(f(uplo, α, A, x, β, yv, ws, alg)), expected)
            end
            for (_, yv) in vector_variants(y)
                @test bits_equal(collect(f(uplo, α, A, x, β, yv, alg)), expected)
            end
        end
    end
end

@testitem "symv!, hemv!: accuracy" tags = [:other] setup = [TestUtils, SymvCases, TriangularCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2302)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        for n in [1:9; random_sizes(rng, 2, 20, 150)], uplo in ('U', 'L'), f in (IB.symv!, IB.hemv!),
            (α, β) in symv_scalars(T)
            herm = f === IB.hemv! && T <: Complex
            A = symmetric_matrix(rng, T, uplo, n)
            x, y = test_randn(rng, T, n), test_randn(rng, T, n)
            Mr = op_symmetric(reference_type(T), A, uplo, herm)
            exact = to_reference(α) .* (Mr * to_reference(x)) .+ to_reference(β) .* to_reference(y)
            S = abs(to_reference(α)) .* (abs.(Mr) * abs.(to_reference(x))) .+
                abs(to_reference(β)) .* abs.(to_reference(y))
            # The BLAS: symv! for every type, hemv! for the complex ones, on
            # the stored triangle with zeros elsewhere.
            Az = replace(A, T(NaN) => zero(T))
            library = herm ? BLAS.hemv!(uplo, T(α), Az, x, T(β), copy(y)) :
                      BLAS.symv!(uplo, T(α), Az, x, T(β), copy(y))
            # The wrappers of LinearAlgebra on the stored triangle.
            Wm = herm ? Hermitian(Az, Symbol(uplo)) : Symmetric(Az, Symbol(uplo))
            wrapped = mul!(copy(y), Wm, x, α, β)
            for alg in symv_algorithms(T)
                r = f(uplo, α, A, x, β, copy(y), alg)
                D = IB.rounding_depth(f, alg, T, n)
                μ = IB.underflow_weight(f, alg, T, α, n)
                bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
                @test record!(worst, (T, f, alg), error_ratio(r, exact, bound)) <= 1
                @test record!(worst, (T, f, alg, :BLAS),
                              error_ratio(r, to_reference(library), library_bound(S, D, n, T))) <= 1
                @test record!(worst, (T, f, alg, :wrapper),
                              error_ratio(r, to_reference(wrapped), library_bound(S, D, n, T))) <= 1
            end
        end
    end
    report(worst, "symv!, hemv!")
end

@testitem "symv!, hemv!: quick paths, workspace, errors and mixed types" tags = [:other] setup = [
    TestUtils, SymvCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2303)
    # Only the default algorithm takes the blocks of rows up to the orders of
    # SYMV_ROW_ORDERS when y or a workspace can hold the accumulators.
    for T in (Float32, Float64, ComplexF32, ComplexF64), uplo in (IB.Upper(), IB.Lower())
        d = IB.default_algorithm(IB.symv!, T)
        orders = IB.symv_row_orders(T)
        @test IB.symv_row_order(d, T, uplo) ==
              (uplo isa IB.Upper ? orders.upper : orders.lower) > 0
        W, U = typeof(d).parameters
        @test IB.symv_row_order(IB.Streaming{W,U}(0), T, uplo) == 0
        @test IB.symv_row_order(IB.Vectorized{W,U + 1}(), T, uplo) == 0
        @test IB.symv_row_order(IB.Reference(), T, uplo) == 0
    end
    @test IB.symv_row_order(IB.Vectorized{16,1}(), Float16, IB.Upper()) == 0
    for T in (Float64, ComplexF32), f in (IB.symv!, IB.hemv!), uplo in ('U', 'L')
        n = 7
        A = test_randn(rng, T, n, n)
        x, y = test_randn(rng, T, n), test_randn(rng, T, n)
        α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
        # An empty A returns y; α == 0 scales y without reading A or x; β == 0
        # overwrites a NaN y.
        y0 = T[]
        @test f(uplo, α, nan_filled(T, 0, 0), T[], T(NaN), y0) === y0
        @test f(uplo, zero(T), nan_filled(T, n, n), nan_filled(T, n), T(2), copy(y)) == 2 .* y
        @test all(isfinite, f(uplo, α, A, x, zero(T), nan_filled(T, n)))
        # The workspace: the query, a short one rejected before any write,
        # and the bits with one.
        alg = IB.default_algorithm(f, A, x, y)
        bytes = IB.symv_workspace_size(T, n, alg)
        @test bytes == n * sizeof(T) + 63 && IB.symv_workspace_size(T, n, IB.Reference()) == 0
        @test_throws ArgumentError IB.symv_workspace_size(T, -1)
        y1 = copy(y)
        @test_throws ArgumentError f(uplo, α, A, x, one(T), y1, zeros(UInt8, bytes - 1))
        @test bits_equal(y1, y)
        expected = f(uplo, α, A, x, T(-0.5), copy(y), IB.Reference())
        @test bits_equal(f(uplo, α, A, x, T(-0.5), copy(y), zeros(UInt8, bytes + 7)), expected)
        # Errors before any write.
        @test_throws DimensionMismatch f(uplo, α, randn(T, n, n + 1), x, one(T), y1)
        @test_throws DimensionMismatch f(uplo, α, A, x[1:(n - 1)], one(T), y1)
        @test_throws DimensionMismatch f(uplo, α, A, x, one(T), y1[1:(n - 1)])
        @test_throws ArgumentError f('X', α, A, x, one(T), y1)
        @test_throws ArgumentError f(uplo, α, A, x, one(T), rand(Int, n))
        @test_throws ArgumentError f(uplo, α, A, x, one(T), y1, IB.Widened{Float32}(IB.Vectorized{8,2}()))
        @test bits_equal(y1, y)
        T <: Real && @test_throws ArgumentError f(uplo, 1.0 + 1.0im, A, x, one(T), y1)
        # Mixed element types take the reference in the promoted type.
        xm = Float32.(real.(x))
        @test IB.default_algorithm(f, A, xm, y) === IB.Reference()
        @test bits_equal(f(uplo, α, A, xm, one(T), copy(y)), f(uplo, α, A, T.(xm), one(T), copy(y), IB.Reference()))
    end
    # A real A is both symmetric and Hermitian: hemv! with a real A and a
    # complex x or y is symv!, whose diagonal is the real stored element.
    # Both give the bits of gemv!('N') on the dense real matrix for every
    # accepted algorithm and agree with the BLAS hemv! on a complex copy of A.
    for (R, C) in ((Float64, ComplexF64), (Float32, ComplexF32)), uplo in ('U', 'L'),
        xreal in (true, false), (α, β) in ((C(0.3 - 1.1im), zero(C)), (R(0.7), C(-0.5 + 0.25im)))
        n = 6
        A = test_randn(rng, R, n, n)
        Md = Matrix(Symmetric(A, Symbol(uplo)))
        x = xreal ? test_randn(rng, R, n) : test_randn(rng, C, n)
        y = iszero(β) ? nan_filled(C, n) : test_randn(rng, C, n)
        library = BLAS.hemv!(uplo, C(α), complex(Md), C.(x), β, copy(y))
        S = abs(α) .* (abs.(Md) * abs.(x)) .+ abs(β) .* abs.(iszero(β) ? zeros(C, n) : y)
        D = IB.rounding_depth(IB.hemv!, IB.Reference(), C, n)
        for alg in (IB.Reference(), IB.Fast(), IB.default_algorithm(IB.hemv!, A, x, y),
                    IB.Widened{Float64}(IB.Reference()), IB.Widened{Float64}(IB.Fast()))
            inner = alg isa IB.Widened ? IB.Widened{Float64}(IB.Reference()) : IB.Reference()
            expected = IB.gemv!('N', α, Md, x, β, copy(y), inner)
            @test bits_equal(IB.symv!(uplo, α, A, x, β, copy(y), alg), expected)
            r = IB.hemv!(uplo, α, A, x, β, copy(y), alg)
            @test bits_equal(r, expected)
            @test error_ratio(r, to_reference(library), library_bound(S, D, n, C)) <= 1
        end
    end
    # Infinities in either part of x: the real diagonal of a real A takes no
    # zero terms of a complex product, so its products give no NaN.
    for xe in ([complex(Inf, 1.0), 1.0 + 0.0im], [complex(1.0, Inf), 1.0 + 0.0im]), uplo in ('U', 'L')
        Ae = [2.0 1.0; 1.0 3.0]
        expected = IB.gemv!('N', 1.0, Ae, xe, 0.0, zeros(ComplexF64, 2), IB.Reference())
        @test !any(isnan, expected)
        for alg in (IB.Reference(), IB.Fast(), IB.Widened{Float64}(IB.Reference()))
            @test bits_equal(IB.hemv!(uplo, 1.0, Ae, xe, 0.0, zeros(ComplexF64, 2), alg), expected)
            @test bits_equal(IB.symv!(uplo, 1.0, Ae, xe, 0.0, zeros(ComplexF64, 2), alg), expected)
        end
    end
    # The diagonal of hemv! is a complex number with a zero imaginary part,
    # as the dense Hermitian matrix holds it, so exceptional values take the
    # zero terms of the complex product: the bits of gemv! on the dense
    # matrix, NaN included.
    Ad = reshape([complex(1.0, NaN)], 1, 1)
    xd = [complex(Inf, 1.0)]
    Md = ComplexF64[complex(1.0, 0.0);;]
    expected = IB.gemv!('N', 1, Md, xd, 0, zeros(ComplexF64, 1), IB.Reference())
    @test isnan(imag(expected[1]))
    for alg in symv_algorithms(ComplexF64)
        @test bits_equal(IB.hemv!('U', 1, Ad, xd, 0, zeros(ComplexF64, 1), alg), expected;
                         nan_bits=false)
    end
    # A signed zero: the zero product of the diagonal's imaginary part adds
    # -0 to a positive-zero sum, as the dense product does.
    Az = ComplexF64[2.0 1.0; 0.0 3.0]
    xz = ComplexF64[complex(0.0, -1.0), 0.0]
    Mz = ComplexF64[2.0 1.0; 1.0 3.0]
    ez = IB.gemv!('N', 1, Mz, xz, 0, zeros(ComplexF64, 2), IB.Reference())
    for alg in symv_algorithms(ComplexF64)
        @test bits_equal(IB.hemv!('U', 1, Az, xz, 0, zeros(ComplexF64, 2), alg), ez)
    end
    # The widened reference computes Float16 data in Float32.
    h = Float16.(randn(rng, 3, 3))
    hx = Float16.(randn(rng, 3))
    @test IB.symv!('L', 0.5, h, hx, 0.0, zeros(Float16, 3), IB.Widened{Float32}(IB.Reference())) ==
          Float16.(IB.symv!('L', 0.5f0, Float32.(h), Float32.(hx), 0.0f0, zeros(Float32, 3), IB.Reference()))
end

@testitem "symv!, hemv!: allocation, concurrent calls and depth" tags = [:other, :allocation] setup = [
    TestUtils, SymvCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2304)
    for T in (Float32, Float64, ComplexF32, ComplexF64), f in (IB.symv!, IB.hemv!)
        V, M, Ws = Vector{T}, Matrix{T}, Vector{UInt8}
        @test isempty(allocations(f, Char, T, M, V, T, V))
        @test isempty(allocations(f, Char, T, M, V, T, V, Ws))
        @test isempty(allocations(f, Char, T, M, V, T, V, IB.Reference))
        @test isempty(allocations(f, Char, T, M, typeof(view(zeros(T, 4), 1:2:3)), T,
                                  typeof(view(zeros(T, 4), 4:-1:1)), Ws))
        n = 24
        A = test_randn(rng, T, n, n)
        x, y0 = test_randn(rng, T, n), test_randn(rng, T, n)
        α = T <: Complex ? T(0.3 - 1.1im) : T(0.7)
        ws = zeros(UInt8, IB.symv_workspace_size(T, n))
        # Each task owns an output and a workspace.
        call(out) = f('U', α, A, x, T(0.5), copyto!(out.y, y0), out.ws)
        @test concurrent_results_match(call, () -> (; y=copy(y0), ws=copy(ws)), (A, x))
        for alg in symv_algorithms(T)
            @test IB.rounding_depth(f, alg, T, n) == IB.rounding_depth(IB.gemv!, IB.Reference(), T, n, n)
            @test IB.underflow_weight(f, alg, T, α, n) ==
                  IB.underflow_weight(IB.gemv!, IB.Reference(), T, α, n, n)
        end
        @test IB.rounding_depth(f, IB.Reference(), T, 0) == 0
        @test IB.storage_roundings(f, IB.Widened{Float32}(IB.Reference()), n) == 1
        @test_throws ArgumentError IB.symv_workspace_size(Float16, n,
                                                          IB.Widened{Float32}(IB.Vectorized{8,2}()))
    end
    @test IB.default_algorithm(IB.symv!, zeros(Float32, 2, 2), zeros(Float32, 2), zeros(Float32, 2)) ===
          IB.default_algorithm(IB.gemv!, zeros(Float32, 2, 2), zeros(Float32, 2), zeros(Float32, 2))
    @test IB.default_algorithm(IB.hemv!, zeros(Float16, 2, 2), zeros(Float16, 2), zeros(Float16, 2)) ===
          IB.Reference()
end

@testitem "symv!, hemv!: independent stepped views do not allocate" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2311)
    function check_views(f::F, A, x, y, beta, ws, alg::G) where {F,G}
        y0 = copy(y)
        expected = copy(y)
        args = ws === nothing ? () : (ws,)
        f('L', 0.7, copy(A), copy(x), beta, expected, args..., alg)
        f('L', 0.7, A, x, beta, y, args..., alg)
        @test alg isa IB.Fast ? isapprox(y, expected; rtol=64eps(real(eltype(y))), atol=64eps(real(eltype(y)))) : isequal(y, expected)
        copyto!(y, y0)
        @test (@allocated f('L', 0.7, A, x, beta, y, args..., alg)) == 0
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64),
        f in (IB.symv!, IB.hemv!), sa in (1, 2), sx in (1, 2), sy in (1, 2)
        n = 7
        A = view(test_randn(rng, T, sa*n+3, n), 1:sa:sa*n, :)
        x = view(test_randn(rng, T, sx*n), 1:sx:sx*n)
        y = view(test_randn(rng, T, sy*n), 1:sy:sy*n)
        for beta in (0.0, -0.3), scratch in (false, true),
            alg in (IB.default_algorithm(f, T), IB.Fast())
            ws = scratch ? zeros(UInt8, IB.symv_workspace_size(T, n)) : nothing
            check_views(f, A, x, y, beta, ws, alg)
        end
    end
end
