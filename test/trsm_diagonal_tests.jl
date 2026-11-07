@testitem "trsm!: default zero, subnormal and extreme diagonals" tags = [:structured] setup = [TestUtils] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        m, n = 2 * IB.default_width(T) + 1, 19
        for side in ('L', 'R'), uplo in ('L', 'U'), trans in ('N', 'T', 'C'),
            diag in ('N', 'U')
            order = side == 'L' ? m : n
            for value in (zero(R), nextfloat(zero(R)), floatmax(R), R(Inf), R(NaN)),
                position in unique((1, cld(order, 2), order))
                A = fill(T(0.125), order, order)
                for i in 1:order
                    A[i, i] = T(2)
                end
                A[position, position] = T <: Complex ? complex(value, value / 2) : value
                B = fill(T(0.5), m, n)
                alg = IB.default_algorithm(IB.trsm!, A, B)
                expected = IB.trsm!(side, uplo, trans, diag, 0.5, A, copy(B), IB.Reference())
                actual = IB.trsm!(side, uplo, trans, diag, 0.5, A, copy(B), alg)
                @test classes_match(actual, expected)
                ws = fill(0xff, IB.trsm_workspace_size(T, side, m, n, alg))
                actual = IB.trsm!(side, uplo, trans, diag, 0.5, A, copy(B), ws, alg)
                @test classes_match(actual, expected)
                # Unit diagonals must ignore even NaN or infinite stored values.
                diag == 'U' && @test all(isfinite, actual)
            end
        end
    end
end
