@testitem "stepped product views share a type and preserve signed strides" tags = [:other] begin
    const IB = InnerBLAS
    P = reshape(collect(1.0:120.0), 12, 10)
    for rows in (1:2:11, 11:-2:1, 3:1:6, 5:3:5, 9:2:4), cols in (2:5, 1:10, 5:4, Colon())
        A = view(P, rows, cols)
        X = @inferred IB.product_view(A)
        @test typeof(X) === typeof(view(P, 1:2:11, 1:2:9))
        @test parent(X) === P
        @test axes(X) == axes(A) && strides(X) == strides(A)
        @test X == A
        isempty(A) || @test pointer(X) == pointer(A)
    end
    for A in (P, view(P, :, 9:-2:1), view(P, [1, 1], :), view(P, 9:-2:1, 7:-2:1))
        @test IB.product_view(A) === A
    end
end

@testitem "stepped product views retain the output and parent guards" tags = [:products, :allocation] begin
    using LinearAlgebra
    const IB = InnerBLAS
    function product!(f, A, B, C)
        f === IB.gemm! && return f('N', 'N', 1, A, B, 0, C, IB.Reference())
        f === IB.gemmt! && return f('L', 'N', 'N', 1, A, B, 0, C, IB.Reference())
        return f('L', 'N', 1, A, 0, C, IB.Reference())
    end
    function check(f::F, A, B) where {F}
        # Small Gaussian integers make the products exact.
        X = Matrix(A)
        R = X * (f === IB.syrk! ? transpose(X) : Matrix(B))
        P = fill(17.0 + 3im, 10, 7)
        C = view(P, 9:-2:3, 2:5)
        fill!(C, NaN)
        expected = copy(P)
        for j in 1:4, i in 1:4
            if f === IB.gemm! || i >= j
                expected[11 - 2i, 1 + j] = R[i, j]
            end
        end
        @test product!(f, A, B, C) === C
        @test isequal(P, expected)
        fill!(C, NaN)
        @test (@allocated product!(f, A, B, C)) == 0
        @test isequal(P, expected)
    end
    P = reshape(collect(1.0:80.0), 10, 8) .+ im
    A = view(P, 2:2:8, 2:5)
    # The read-only operands alias. A unit-range sibling takes the
    # canonical driver, while the two stepped operands keep their strides.
    for f in (IB.gemm!, IB.gemmt!)
        check(f, A, view(P, 9:-2:3, 3:6))
        check(f, A, view(P, 3:6, 3:6))
    end
    check(IB.syrk!, A, A)
end
