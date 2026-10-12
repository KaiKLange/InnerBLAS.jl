@testitem "gemv!: unit-stride views and reversed matrix columns" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(69)
    function check_case(rng, ::Type{T}, m, n, reversed, trans, alg::Alg) where {T,Alg}
        parent_A = fill(T(NaN), m + 2, n + 2)
        columns = reversed ? ((n + 1):-1:2) : (2:1:(n + 1))
        A = view(parent_A, 2:(m + 1), columns)
        A .= randn(rng, T, m, n)
        rows, cols = trans == 'N' ? (m, n) : (n, m)
        parent_x = randn(rng, T, cols + 2)
        x = view(parent_x, 2:(cols + 1))
        initial = randn(rng, T, rows)
        ws = fill(0xff, IB.gemv_workspace_size(T, rows, cols, alg))
        for beta in (0.0, -0.25), workspace in (false, true)
            parent_y = fill(T(NaN), rows + 2)
            y = view(parent_y, 2:(rows + 1))
            copyto!(y, initial)
            @test IB.layout(A, x, y) isa IB.UnitStride
            expected = IB.gemv!(trans, 0.5, copy(A), copy(x), beta, copy(initial), alg)
            if workspace
                fill!(ws, 0xff)
                IB.gemv!(trans, 0.5, A, x, beta, y, ws, alg)
                columns = alg isa IB.Streaming ||
                          (n >= IB.GEMV_COLUMNS_MIN && m * n * sizeof(T) >= IB.GEMV_COLUMNS_BYTES)
                if trans == 'N' && m > 0 && n > 0 && beta != 0 && columns
                    @test any(!=(0xff), ws)
                end
            else
                IB.gemv!(trans, 0.5, A, x, beta, y, alg)
            end
            @test bits_equal(y, expected)
            @test isnan(parent_y[1]) && isnan(parent_y[end])
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        A, x, y = zeros(T, 1, 1), zeros(T, 1), zeros(T, 1)
        default = IB.default_algorithm(IB.gemv!, A, x, y)
        W, U = typeof(default).parameters
        for alg in (default, IB.Vectorized{W,3}(), IB.Streaming{W,3}(0)),
            reversed in (false, true), trans in ('N', 'T', 'C'), m in 0:(3W * max(U, 3) + 1)
            check_case(rng, T, m, 5, reversed, trans, alg)
        end
        # Exercise automatic column-form selection on padded matrix views.
        n = IB.GEMV_COLUMNS_MIN
        m = cld(IB.GEMV_COLUMNS_BYTES, n * sizeof(T)) + 1
        for reversed in (false, true)
            check_case(rng, T, m, n, reversed, 'N', default)
        end
    end
end
