# Tests of the algorithm and argument forms of the Enzyme rules: Tuned() and
# packed algorithms, real operands of complex calls, mixed storage types of
# the products on a triangle, and the cotangents of the solves with a
# constant triangle.

@testitem "Enzyme rules: Tuned in reverse and Packed in forward" tags = [:enzyme, :ad] setup = [TestUtils] begin
    pin_tuned_profiles!()
    using Enzyme
    const IB = InnerBLAS
    A = [1.0 2.0 0.5; 3.0 4.0 -1.0; 5.0 -1.0 2.0]
    B = [2.0 -1.0; 0.5 3.0; 1.0 1.0]
    U = [2.0 1.0 -1.0; 0.0 3.0 0.5; 0.0 0.0 4.0]
    # The reverse rules resolve Tuned() for their pullbacks: the cotangents
    # are those of the default call.
    function grads(f, X, Y, alg...)
        dX, dY = zero(X), zero(Y)
        autodiff(Reverse, f, Active, Duplicated(copy(X), dX), Duplicated(copy(Y), dY),
                 Const.(alg)...)
        return dX, dY
    end
    gemm_loss(A, B, alg...) = (C = zeros(3, 2); IB.gemm!('N', 'N', 1.0, A, B, 0.0, C, alg...);
                               sum(C))
    trsm_loss(U, B, alg...) = (IB.trsm!('L', 'U', 'N', 'N', 2.0, U, B, alg...); sum(B))
    trmm_loss(U, B, alg...) = (IB.trmm!('L', 'U', 'T', 'N', 2.0, U, B, alg...); sum(B))
    syrk_loss(A, C, alg...) = (IB.syrk!('L', 'N', 1.0, A, 0.5, C, alg...); sum(C))
    for (f, X, Y) in ((gemm_loss, A, B), (trsm_loss, U, B), (trmm_loss, U, B),
                      (syrk_loss, A, copy(A)))
        tuned, default = grads(f, X, Y, IB.Tuned()), grads(f, X, Y)
        @test all(tuned .≈ default)
    end
    # The forward rules give the tangents of a Packed call a workspace.
    p = IB.default_gemm(Float64).packed
    dA, dB = [0.0 1.0 0.0; 1.0 0.0 2.0; 0.0 -1.0 1.0], [1.0 0.0; 0.0 1.0; 2.0 -1.0]
    ws = zeros(UInt8, 1 << 16)
    C, dC = zeros(3, 2), zeros(3, 2)
    autodiff(Forward, IB.gemm!, Const('N'), Const('N'), Const(1.0), Duplicated(A, dA),
             Duplicated(B, dB), Const(0.0), Duplicated(C, dC), Const(ws), Const(p))
    @test dC ≈ dA * B + A * dB
    C, dC = zeros(3, 2), zeros(3, 2)
    autodiff(Forward, IB.symm!, Const('L'), Const('U'), Const(1.0), Duplicated(U, dA),
             Const(B), Const(0.0), Duplicated(C, dC), Const(ws), Const(p))
    M(X) = [i <= j ? X[i, j] : X[j, i] for i in 1:3, j in 1:3]
    @test dC ≈ M(dA) * B
    C, dC = zeros(3, 3), zeros(3, 3)
    autodiff(Forward, IB.syrk!, Const('U'), Const('N'), Const(1.0), Duplicated(A, dA),
             Const(0.0), Duplicated(C, dC), Const(ws), Const(p))
    E = dA * A' + A * dA'
    @test all(dC[i, j] ≈ E[i, j] for j in 1:3 for i in 1:j)
end

@testitem "Enzyme rules: real operands, mixed storage and constant triangles" tags = [:enzyme, :ad] setup = [
    TestUtils,
] begin
    using Enzyme
    const IB = InnerBLAS
    # A real operand of a complex call takes the real part of the cotangent
    # of its complex copy.
    function real_part(loss, R, Z)
        dR, dC = zero(R), zero(complex(R))
        autodiff(Reverse, loss, Active, Duplicated(copy(R), dR), Const(Z))
        autodiff(Reverse, loss, Active, Duplicated(complex(R), dC), Const(Z))
        return dR ≈ real.(dC)
    end
    A = [2.0 1.0 -1.0; 0.5 3.0 0.5; 1.0 -2.0 4.0]
    x = [1.0, -2.0, 0.5]
    Z = ComplexF64[1+2im 3; -1im 2-1im; 1 1im]
    z = ComplexF64[1 + 1im, 2 - 1im, -1im]
    syrk_loss(A, Z) = (C = zeros(ComplexF64, 3, 3) .+ Z[1:3, 1:1];
                       IB.syrk!('L', 'N', 1 + 2im, A, 1, C); real(sum(C)))
    herk_loss(A, Z) = (C = zeros(ComplexF64, 3, 3) .+ Z[1:3, 1:1];
                       IB.herk!('U', 'N', 2.0, A, 1.0, C); real(sum(C .* (1 + 2im))))
    trsv_loss(A, z) = (y = copy(z); IB.trsv!('U', 'T', 'N', A, y); real(sum(y .* (2 - 1im))))
    trmv_loss(A, z) = (y = copy(z); IB.trmv!('L', 'C', 'N', A, y); real(sum(y .* (2 - 1im))))
    symv_a_loss(A, z) = (y = zeros(ComplexF64, 3); IB.symv!('U', 1 + 1im, A, z, 0, y);
                         real(sum(y .* (1 - 2im))))
    symv_x_loss(x, Z) = (y = zeros(ComplexF64, 2); IB.symv!('L', 1, Z[1:2, 1:2], x[1:2], 0, y);
                         real(sum(y .* (1 - 2im))))
    her_loss(x, Z) = (C = zeros(ComplexF64, 3, 3) .+ Z[1:3, 2:2]; IB.her!('L', 2.0, x, C);
                      real(sum(C .* (1 + 2im))))
    for (loss, R, Q) in ((syrk_loss, A, Z), (herk_loss, A, Z), (trsv_loss, A, z),
                         (trmv_loss, A, z), (symv_a_loss, A, z), (symv_x_loss, x, Z),
                         (her_loss, x, Z))
        @test real_part(loss, R, Q)
    end
    # The products on a triangle with Float32 operands and a Float64 output
    # take the reference: the cotangents of A are those of Float64 copies.
    A32 = Float32[1 2 0.5; 3 4 -1]
    B32 = Float32[2 -1 1; 0.5 3 1]
    gemmt_loss(A, B) = (C = zeros(3, 3); IB.gemmt!('L', 'T', 'N', 1.0, A, B, 0.0, C); sum(C))
    syr2k_loss(A, B) = (C = zeros(3, 3); IB.syr2k!('U', 'T', 1.0, A, B, 0.0, C); sum(C))
    for loss in (gemmt_loss, syr2k_loss)
        d32, d64 = zero(A32), zeros(2, 3)
        autodiff(Reverse, loss, Active, Duplicated(copy(A32), d32), Const(B32))
        autodiff(Reverse, loss, Active, Duplicated(Float64.(A32), d64), Const(Float64.(B32)))
        @test d32 ≈ d64
    end
    # A constant triangle gives the cotangent of B, x or X the bits of the
    # call that also differentiates the triangle.
    U = ComplexF64[2+1im 1 -1im; 0 3 0.5; 0 0 4-1im]
    W = ComplexF64[1 2im; -1 1; 1im 3]
    function solve_cotangents(f, Y, args...)
        dY1, dY2 = zero(Y), zero(Y)
        autodiff(Reverse, f, Active, Const(U), Duplicated(copy(Y), dY1), Const.(args)...)
        autodiff(Reverse, f, Active, Duplicated(copy(U), zero(U)), Duplicated(copy(Y), dY2),
                 Const.(args)...)
        return bits_equal(dY1, dY2)
    end
    trsm_loss(U, B, t) = (IB.trsm!('L', 'U', t, 'N', 2 - 1im, U, B); real(sum(B .* (1 + 1im))))
    trsv_c_loss(U, y, t) = (IB.trsv!('U', t, 'N', U, y); real(sum(y .* (1 + 1im))))
    trmv_c_loss(U, y, t) = (IB.trmv!('U', t, 'U', U, y); real(sum(y .* (1 + 1im))))
    for t in ('N', 'T', 'C')
        @test solve_cotangents(trsm_loss, W, t)
        @test solve_cotangents(trsv_c_loss, W[:, 1], t)
        @test solve_cotangents(trmv_c_loss, W[:, 1], t)
    end
    dX1, dX2 = zero(W[:, 1:2]), zero(W[:, 1:2])
    U3 = repeat(U, 1, 1, 2)
    batch(A, X) = (IB.trsv_batch!('U', 'T', 'N', A, X); real(sum(X .* (1 + 1im))))
    autodiff(Reverse, batch, Active, Const(U3), Duplicated(W[:, 1:2], dX1))
    autodiff(Reverse, batch, Active, Duplicated(copy(U3), zero(U3)), Duplicated(W[:, 1:2], dX2))
    @test bits_equal(dX1, dX2)
end
