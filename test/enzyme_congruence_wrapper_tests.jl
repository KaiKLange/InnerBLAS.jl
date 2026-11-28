@testitem "Enzyme congruence wrapper uses the stored triangle" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra
    const IB = InnerBLAS
    alg = IB.Reference()
    for wrapper in (Symmetric, Hermitian), wrapped in (false, true)
        A = wrapper([2.0 0; 0 3], :U)
        basis = [1.0 2; 3 4]
        U = wrapped ? transpose(basis) : basis
        expected = Matrix(U)' * Matrix(A) * Matrix(U)
        ws = zeros(UInt8, IB.sycong_workspace_size(Float64, wrapped ? 'N' : 'T', 2, 2, alg))
        C = wrapper(zeros(2, 2), :L)
        dC = wrapper(zeros(2, 2), :L)
        autodiff(Forward, IB.congruence!, Duplicated(1.0, 1.0), Const(A), Const(U),
                 Const(0.0), Duplicated(C, dC), Const(ws), Const(alg))
        @test Matrix(C) == Matrix(dC) == expected
        @test parent(dC)[1, 2] == 0
        parent(dC) .= 1
        r = only(autodiff(Reverse, IB.congruence!, Const, Active(1.0), Const(A), Const(U),
                          Const(0.0), Duplicated(C, dC), Const(ws), Const(alg)))
        @test first(r) == sum(LowerTriangular(expected))
    end
end

@testitem "Enzyme congruence wrapper shares the primal across tangent directions" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra
    const IB = InnerBLAS
    alg = IB.Reference()
    A = Hermitian(ComplexF64[2 im; 0 3], :U)
    V = ComplexF64[1 im; 2 3]
    expected = V * Matrix(A) * V'
    output() = Hermitian(zeros(ComplexF64, 2, 2), :L)
    C, d1, d2 = output(), output(), output()
    ws = zeros(UInt8, IB.sycong_workspace_size(ComplexF64, 'N', 2, 2, alg))
    autodiff(Forward, IB.congruence!, BatchDuplicated(1.0, (2.0, -1.0)), Const(A),
             Const(V'), Const(0.0), BatchDuplicated(C, (d1, d2)), Const(ws), Const(alg))
    @test Matrix(C) == expected
    @test Matrix(d1) == 2expected
    @test Matrix(d2) == -expected
end
