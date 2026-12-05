@testitem "Widened Fast TRSM: workspace, structure and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261105)
    alg = IB.Widened{Float64}(IB.Fast())
    ref = IB.Widened{Float64}(IB.Reference())
    for T in (Float16, Float64, ComplexF16, ComplexF64), k in ((0:24)..., 65),
        side in ('L', 'R'), u in ('U', 'L'), t in ('N', 'T', 'C'), d in ('N', 'U')
        m, n = side == 'L' ? (k, 3) : (3, k)
        A, B = randn(rng, T, k, k), randn(rng, T, m, n)
        for j in 1:k, i in 1:k
            if (u == 'U' ? i > j : i < j) || (i == j && d == 'U')
                A[i, j] = T(NaN)
            elseif i == j
                A[i, j] += T(4k + 1)
            end
        end
        S = promote_type(Float64, T)
        # Arrays already in the compute type take the selection of Fast(),
        # without the compute-type copies: the workspace of Fast() suffices,
        # and the query for the compute type covers both selections.
        widened = IB.Widened{Float64}(IB.default_algorithm(IB.trsm!, S))
        concrete = S === T ? IB.Fast() : widened
        plain = S === T ? IB.Fast() : ref
        bytes = IB.trsm_workspace_size(T, side, m, n, alg)
        @test bytes == max(IB.trsm_workspace_size(T, side, m, n, concrete),
                           IB.trsm_workspace_size(T, side, m, n, widened))
        ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, concrete))
        @test isequal(IB.trsm!(side, u, t, d, 0.7, A, copy(B), alg),
                      IB.trsm!(side, u, t, d, 0.7, A, copy(B), plain))
        @test isequal(IB.trsm!(side, u, t, d, 0.7, A, copy(B), ws, alg),
                      IB.trsm!(side, u, t, d, 0.7, A, copy(B), ws, concrete))
        @test IB.rounding_depth(IB.trsm!, alg, T, k) >=
              IB.rounding_depth(IB.trsm!, concrete, S, k)
        @test IB.underflow_weight(IB.trsm!, alg, T, 0.7, k) >=
              IB.underflow_weight(IB.trsm!, concrete, S, 0.7, k)
        @test IB.storage_roundings(IB.trsm!, alg, side, m, n) == 1
    end
    A, B = Float16[3 1; NaN 4], ones(Float32, 2, 3)
    bytes = IB.trsm_workspace_size(Float32, 'L', 2, 3, alg)
    ws = zeros(UInt8, bytes)
    @test IB.trsm!('L', 'U', 'C', 'N', 1, A, copy(B), ws, alg) ==
          IB.trsm!('L', 'U', 'C', 'N', 1, A, copy(B), ref)
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    @test IB.trsm!('L', 'U', 'C', 'N', 1, strided(A), strided(copy(B)), ws, alg) ==
          IB.trsm!('L', 'U', 'C', 'N', 1, A, copy(B), ref)
    out = copy(B)
    @test_throws ArgumentError IB.trsm!('L', 'U', 'N', 'N', 1, A, out,
                                       zeros(UInt8, bytes - 1), alg)
    @test out == B
    @test_throws DimensionMismatch IB.trsm!('R', 'U', 'N', 'N', 1, A, out, alg)
    @test out == B
    @test IB.trsm!('L', 'U', 'N', 'N', 0, fill(NaN32, 2, 2), fill(NaN32, 2, 3),
                   ws, alg) == zeros(Float32, 2, 3)
    @test_throws ArgumentError IB.trsm_workspace_size(Float16, alg)
    @test_throws ArgumentError IB.trsm_workspace_size(Float16, 'L', -1, 3, alg)
    @test_throws ArgumentError IB.trsm_workspace_size(Float16, 'Q', 2, 3, alg)
    for T in (Float16, Float64, ComplexF16, ComplexF64)
        M = Matrix{T}
        # A BLAS type that the widening keeps takes the selection of
        # Fast, whose call without a workspace can take that of the task.
        IB.task_algorithm(alg, M(undef, 0, 0)) isa IB.Fast ||
            @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M, typeof(alg)))
        @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, Int, M, M,
                                 Vector{UInt8}, typeof(alg)))
    end
end

@testitem "Enzyme rules: widened Fast TRSM precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261106)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference()))
        A = Float32[1 0 0 0; 0 1 0 0; 0 0 1 0; 1e8 1 -1e8 1]
        B = reshape(Float32[1, 1, 1, 0], 4, 1)
        dB = copy(B)
        autodiff(Forward, IB.trsm!, Const('L'), Const('L'), Const('N'), Const('N'),
                 Const(1), Const(A), Duplicated(B, dB), Const(alg))
        @test B == dB == reshape(Float32[1, 1, 1, -1], 4, 1)
        B = zeros(Float32, 4, 1)
        dB = reshape(Float32[1, 1, 1, 0], 4, 1)
        autodiff(Reverse, IB.trsm!, Const, Const('L'), Const('L'), Const('T'), Const('N'),
                 Const(1), Const(A), Duplicated(B, dB), Const(alg))
        @test dB == reshape(Float32[1, 1, 1, -1], 4, 1)
        for T in (Float64, ComplexF64), side in ('L', 'R'), t in ('N', 'T', 'C')
            A, B = T[3 1; 0.2 4], T[2 3; 4 5]
            test_forward(IB.trsm!, Duplicated, (side, Const), ('U', Const), (t, Const),
                         ('N', Const), (0.7, Duplicated), (A, Duplicated), (B, Duplicated),
                         (alg, Const); rng)
            test_reverse(IB.trsm!, Duplicated, (side, Const), ('U', Const), (t, Const),
                         ('N', Const), (0.7, Active), (A, Duplicated), (B, Duplicated),
                         (alg, Const); rng)
        end
    end
end

@testitem "Enzyme rules: sided TRSM retains selected precision" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra
    const IB = InnerBLAS
    R = IB.Reference()
    W = IB.Widened{Float64}(R)
    for side in ('L', 'R')
        selected = side == 'L' ? IB.Sided(W, R) : IB.Sided(R, W)
        nested = IB.Sided(selected, selected)
        for alg in (selected, nested, IB.Widened{Float64}(IB.Sided(R, R)))
            A = Float32[1 0 0 0; 0 1 0 0; 0 0 1 0; 1e8 1 -1e8 1]
            B = reshape(Float32[1, 1, 1, 0], 4, 1)
            expected = reshape(Float32[1, 1, 1, -1], 4, 1)
            if side == 'R'
                A, B, expected = copy(transpose(A)), copy(transpose(B)), copy(transpose(expected))
            end
            u = side == 'L' ? 'L' : 'U'
            dB = copy(B)
            autodiff(Forward, IB.trsm!, Const(side), Const(u), Const('N'), Const('N'),
                     Const(1), Const(A), Duplicated(B, dB), Const(alg))
            @test B == dB == expected
            fill!(B, 0)
            dB .= side == 'L' ? reshape(Float32[1, 1, 1, 0], 4, 1) :
                               reshape(Float32[1, 1, 1, 0], 1, 4)
            autodiff(Reverse, IB.trsm!, Const, Const(side), Const(u), Const('T'), Const('N'),
                     Const(1), Const(A), Duplicated(B, dB), Const(alg))
            @test dB == expected
            # Forming dB + dα*B - dA*X in storage precision loses the 1.
            M, dM = ones(Float32, 1, 1), ones(Float32, 1, 1)
            V, dV = fill(1f8, 1, 1), ones(Float32, 1, 1)
            autodiff(Forward, IB.trsm!, Const(side), Const(u), Const('N'), Const('N'),
                     Duplicated(1f0, 1f0), Duplicated(M, dM), Duplicated(V, dV), Const(alg))
            @test dV == ones(Float32, 1, 1)
        end
    end
end

@testitem "Enzyme rules: widened tiled TRSM forward tangents" tags = [:enzyme, :ad] begin
    using Enzyme, LinearAlgebra
    const IB = InnerBLAS
    # The forward rule assembles and solves the tangent in the compute type,
    # which the tiled widened algorithms of the primal do not take beside
    # arrays of the storage type.
    for (T, S) in ((Float32, Float64), (ComplexF32, ComplexF64)), side in ('L', 'R')
        tiled = side == 'L' ? IB.default_trsm(S).left : IB.default_trsm(S).right
        W = IB.Widened{Float64}
        algs = (W(tiled), W(tiled.packed), W(tiled.unpacked),
                side == 'L' ? IB.Sided(W(tiled), IB.Reference()) :
                              IB.Sided(IB.Reference(), W(tiled)))
        k, r = 5, 3
        z = S <: Complex ? im / 8 : 0
        A = T[i == j ? 6 + i : (i > j ? (i - 2j) / 4 + z : NaN) for i in 1:k, j in 1:k]
        dA = T[i >= j ? (2i - j) / 8 - z : NaN for i in 1:k, j in 1:k]
        m, n = side == 'L' ? (k, r) : (r, k)
        B = T[(i + 2j) / 4 + j * z for i in 1:m, j in 1:n]
        dB = T[(i - j) / 2 for i in 1:m, j in 1:n]
        α, dα = 0.75f0, 0.25f0
        # X = α M⁻¹ B or α B M⁻¹, and its tangent M⁻¹ (α dB + dα B - dM X) or
        # (α dB + dα B - X dM) M⁻¹, in the compute type.
        M, dM = LowerTriangular(S.(A)), LowerTriangular(S.(dA))
        if side == 'L'
            X = M \ (α * S.(B))
            dX = M \ (α * S.(dB) + dα * S.(B) - dM * X)
            dXconst = M \ (α * S.(dB))
        else
            X = (α * S.(B)) / M
            dX = (α * S.(dB) + dα * S.(B) - X * dM) / M
            dXconst = (α * S.(dB)) / M
        end
        for alg in algs
            ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n, alg))
            Bc, dBc = copy(B), copy(dB)
            autodiff(Forward, IB.trsm!, Const(side), Const('L'), Const('N'), Const('N'),
                     Duplicated(α, dα), Duplicated(A, dA), Duplicated(Bc, dBc), Const(ws),
                     Const(alg))
            @test Bc ≈ X rtol = 4eps(Float32)
            @test dBc ≈ dX rtol = 4eps(Float32)
            Bc, dBc = copy(B), copy(dB)
            autodiff(Forward, IB.trsm!, Const(side), Const('L'), Const('N'), Const('N'),
                     Const(α), Const(A), Duplicated(Bc, dBc), Const(ws), Const(alg))
            @test dBc ≈ dXconst rtol = 4eps(Float32)
        end
    end
end
