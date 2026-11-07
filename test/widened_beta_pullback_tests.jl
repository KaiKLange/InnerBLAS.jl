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
