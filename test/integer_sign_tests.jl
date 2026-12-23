# Signed and unsigned machine integers promote to an unsigned compute type,
# which holds no negative element. The entries that compute in that type
# reject the combination before any write. `copy!` with `Reference()` assigns
# elements instead (test/entry_validation_tests.jl).

@testitem "integers: signed with unsigned arrays are rejected before a write" tags = [:contracts] begin
    const IB = InnerBLAS
    x, y = Int8[1, 2, -1, 3], UInt8[10, 10, 10, 10]
    @test_throws ArgumentError IB.axpy!(1, x, y)
    @test y == UInt8[10, 10, 10, 10]
    # The third operand can widen the joint type without changing the update.
    for alg in (IB.Reference(), IB.Fast(), IB.Checked(), IB.Saturating()), α in (0, 1)
        output = UInt8[1, 1]
        @test_throws ArgumentError IB.axpy_dot!(α, Int8[1, -1], output, Int16[1, 1], alg)
        @test output == UInt8[1, 1]
        @test_throws ArgumentError IB.axpy_dot!(α, UInt8[1, 1], output, Int8[1, -1], alg)
        @test output == UInt8[1, 1]
    end
    A, B, C = Int8[1 -1; 1 1], UInt8[1 2; 3 4], fill(UInt8(7), 2, 2)
    @test_throws ArgumentError IB.gemm!('N', 'N', 1, A, B, 1, C)
    @test C == fill(UInt8(7), 2, 2)
    v = fill(UInt8(8), 2)
    @test_throws ArgumentError IB.gemv!('N', 1, A, UInt8[1, 2], 1, v)
    @test v == fill(UInt8(8), 2)
    @test_throws ArgumentError IB.dot(Int[1, 2], UInt[1, 2])
    for alg in (IB.Checked(), IB.Saturating())
        @test_throws ArgumentError IB.dot(Int8[-2, 1], UInt8[3, 1], alg)
    end
    @test IB.dot(Int8[-2, 1], UInt8[3, 1], IB.Widened{Float64}(IB.Reference())) === -5.0
    # One signedness, and a wider signed type that holds the unsigned one.
    @test IB.axpy!(1, UInt8[1, 2], UInt8[3, 4]) == UInt8[4, 6]
    @test IB.axpy!(1, UInt8[1, 2], Int16[-3, 4]) == Int16[-2, 6]
end
