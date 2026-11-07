@testitem "BLAS character flags" tags = [:other] begin
    const IB = InnerBLAS
    for (c, T, flag) in (('N', Float64, IB.NoTrans()), ('n', ComplexF64, IB.NoTrans()),
                         ('T', Float64, IB.Trans()), ('t', ComplexF32, IB.Trans()),
                         ('C', ComplexF64, IB.ConjTrans()),
                         ('c', ComplexF64, IB.ConjTrans()),
                         ('C', Float64, IB.Trans()), ('C', BigFloat, IB.Trans()))
        @test IB.op_flag(c, T) === flag
    end
    @test_throws ArgumentError IB.op_flag('X', Float64)
    @test_throws ArgumentError IB.op_flag('H', ComplexF64)
    # The side and diagonal flags of trsm!, as run-time values.
    @test IB.side_flag('L') && IB.side_flag('l')
    @test !IB.side_flag('R') && !IB.side_flag('r')
    @test IB.diag_flag('U') && IB.diag_flag('u')
    @test !IB.diag_flag('N') && !IB.diag_flag('n')
    @test_throws ArgumentError IB.side_flag('U')
    @test_throws ArgumentError IB.diag_flag('L')
    # op(A) is lower triangular for a lower A as stored and an upper A
    # transposed.
    @test IB.op_lower(false, IB.NoTrans()) && IB.op_lower(true, IB.ConjTrans())
    @test !IB.op_lower(true, IB.NoTrans()) && !IB.op_lower(false, IB.Trans())
end

@testitem "LinearAlgebra wrappers" tags = [:other] begin
    using LinearAlgebra
    const IB = InnerBLAS
    A = ones(3, 2)
    Z = ones(ComplexF64, 3, 2)
    @test IB.unwrap_op(A) === (IB.NoTrans(), A)
    @test IB.unwrap_op(transpose(A)) === (IB.Trans(), A)
    @test IB.unwrap_op(A') === (IB.Trans(), A)
    @test IB.unwrap_op(transpose(Z)) === (IB.Trans(), Z)
    @test IB.unwrap_op(Z') === (IB.ConjTrans(), Z)
    V = view(A, 1:2, :)
    @test IB.unwrap_op(transpose(V)) === (IB.Trans(), V)
    # Transpose of an adjoint: conjugation without transposition.
    @test_throws ArgumentError IB.unwrap_op(transpose(Z'))
    @test_throws ArgumentError IB.unwrap_op(adjoint(transpose(Z)))
    W = transpose(A')
    @test IB.unwrap_op(W)[1] === IB.NoTrans()
    @test IB.unwrap_op(W)[2] == A
    # A wrapped vector has no stored matrix behind it.
    x = ones(3)
    @test IB.unwrap_op(transpose(x)) === (IB.NoTrans(), transpose(x))
end

@testitem "op size and conjugation" tags = [:other] begin
    const IB = InnerBLAS
    A = zeros(3, 2)
    @test IB.op_size(IB.NoTrans(), A) == (3, 2)
    @test IB.op_size(IB.Trans(), A) == (2, 3)
    @test IB.op_size(IB.ConjTrans(), A) == (2, 3)
    @test IB.op_conj(IB.ConjTrans(), 1.0 + 2im) == 1.0 - 2im
    @test IB.op_conj(IB.Trans(), 1.0 + 2im) == 1.0 + 2im
    @test IB.op_conj(IB.NoTrans(), 1.0 + 2im) == 1.0 + 2im
end
