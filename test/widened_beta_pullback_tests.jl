@testitem "Enzyme rules: widened GEMV beta cotangent precision" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB = InnerBLAS
    for inner in (IB.Fast(), IB.Reference()), T in (Float32, ComplexF32)
        alg = IB.Widened{Float64}(inner)
        y = T[1e8, 1, -1e8]
        T <: Complex && (y .+= T(im) .* T[1e8, 2, -1e8])
        dy = ones(T, 3)
        derivatives = only(autodiff(Reverse, IB.gemv!, Const, Const('N'), Const(0),
                                   Const(zeros(T, 3, 1)), Const(ones(T, 1)), Active(1.0),
                                   Duplicated(copy(y), dy), Const(alg)))
        @test derivatives[5] == 1.0
        Y = repeat(y; outer=(1, 2))
        dY = ones(T, 3, 2)
        derivatives = only(autodiff(Reverse, IB.gemv_batch!, Const, Const('N'), Const(0),
                                   Const(zeros(T, 3, 1)), Const(ones(T, 1, 2)), Active(1.0),
                                   Duplicated(Y, dY), Const(alg)))
        @test derivatives[5] == 2.0
    end
end

@testitem "Enzyme widened product tangents round after cancellation" tags = [:enzyme, :ad] begin
    using Enzyme
    const IB = InnerBLAS
    # Exact products of two Float32 values need up to 48 significand bits.
    # Equal and opposite terms must cancel before the shadow store.
    v = nextfloat(1f0)
    for policy in (IB.Reference(), IB.Fast())
        alg = IB.Widened{Float64}(policy)
        operand(x) = Duplicated(fill(v, 1, 1), fill(x, 1, 1))
        C = operand(0f0)
        autodiff(Forward, IB.gemm!, Const('N'), Const('N'), Const(1), operand(v),
                 operand(-v), Const(0), C, Const(alg))
        @test iszero(only(C.dval))
        y = Duplicated([0f0], [0f0])
        autodiff(Forward, IB.gemv!, Const('N'), Const(1), operand(v),
                 Duplicated([v], [-v]), Const(0), y, Const(alg))
        @test iszero(only(y.dval))
        B = operand(-v)
        autodiff(Forward, IB.trmm!, Const('L'), Const('U'), Const('N'), Const('N'),
                 Const(1), operand(v), B, Const(alg))
        @test iszero(only(B.dval))
    end
end
