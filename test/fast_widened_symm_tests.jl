@testitem "Widened Fast SYMM HEMM: structure, workspace and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261107)
    alg = IB.Widened{Float64}(IB.Fast())
    ref = IB.Widened{Float64}(IB.Reference())
    for T in (Float16, Float64, ComplexF16, ComplexF64), k in ((0:24)..., 65, 257),
        side in ('L', 'R'), u in ('U', 'L'), f in (IB.symm!, IB.hemm!)
        m, n = side == 'L' ? (k, 3) : (3, k)
        A, B = randn(rng, T, k, k), randn(rng, T, m, n)
        for j in 1:k, i in 1:k
            if u == 'U' ? i > j : i < j
                A[i, j] = T(NaN)
            elseif f === IB.hemm! && T <: Complex && i == j
                A[i, j] = complex(real(A[i, j]), real(T)(NaN))
            end
        end
        C = fill(T(NaN), m, n)
        S = promote_type(Float64, T)
        concrete = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, S))
        bytes = IB.symm_workspace_size(T, side, m, n, alg)
        @test bytes == IB.symm_workspace_size(T, side, m, n, concrete)
        @test bytes <= IB.symm_workspace_size(T, alg)
        for ws in (nothing, zeros(UInt8, bytes))
            args = ws === nothing ? () : (ws,)
            got = f(side, u, 0.7, A, B, 0, copy(C), args..., alg)
            @test isequal(got, f(side, u, 0.7, A, B, 0, copy(C), args..., concrete))
            if k == 5
                M = Matrix(f === IB.hemm! ? Hermitian(S.(A), Symbol(u)) :
                                           Symmetric(S.(A), Symbol(u)))
                expected = 0.7 .* (side == 'L' ? M * S.(B) : S.(B) * M)
                @test isapprox(got, expected; rtol=20k * eps(real(T)), atol=20k * eps(real(T)))
            end
        end
        @test IB.rounding_depth(f, alg, T, m, n, k) >=
              IB.rounding_depth(f, concrete, S, m, n, k)
        @test IB.underflow_weight(f, alg, T, 0.7, m, n, k) >=
              IB.underflow_weight(f, concrete, S, 0.7, m, n, k)
        @test IB.storage_roundings(f, alg, m, n, k) >=
              IB.storage_roundings(f, concrete, m, n, k)
    end
    # A small order with many columns, which a native call copies into a
    # dense matrix: the queries and the check are those of the selected
    # widened algorithm, which makes no dense copy.
    a32 = IB.Widened{Float32}(IB.Fast())
    concrete = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
    @test IB.symm_workspace_size(Float16, a32) == IB.symm_workspace_size(Float16, concrete)
    for side in ('L', 'R')
        m, n = side == 'L' ? (64, 512) : (512, 64)
        bytes = IB.symm_workspace_size(Float16, side, m, n, concrete)
        @test IB.symm_workspace_size(Float16, side, m, n, a32) == bytes
        A, B = randn(rng, Float16, 64, 64), randn(rng, Float16, m, n)
        @test isequal(IB.symm!(side, 'L', 1, A, B, 0, zeros(Float16, m, n),
                               zeros(UInt8, bytes), a32),
                      IB.symm!(side, 'L', 1, A, B, 0, zeros(Float16, m, n),
                               zeros(UInt8, bytes), concrete))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for f in (IB.symm!, IB.hemm!)
        A, B, C = Float16[3 1; NaN 4], ones(Float32, 2, 3), ones(Float32, 2, 3)
        bytes = IB.symm_workspace_size(Float32, 'L', 2, 3, alg)
        ws = zeros(UInt8, bytes)
        @test f('L', 'U', 1, strided(A), strided(B), 0.2, strided(copy(C)), ws, alg) ==
              f('L', 'U', 1, A, B, 0.2, copy(C), ref)
        out = copy(C)
        @test_throws ArgumentError f('L', 'U', 1, A, B, 0, out, zeros(UInt8, bytes - 1), alg)
        @test out == C
        @test_throws DimensionMismatch f('R', 'U', 1, A, B, 0, out, alg)
        @test out == C
        for T in (Float16, Float64, ComplexF16, ComplexF64)
            M = Matrix{T}
            # A BLAS type that the widening keeps takes the selection of
            # Fast, whose call without a workspace can take that of the task.
            IB.task_algorithm(alg, M(undef, 0, 0)) isa IB.Fast ||
                @test isempty(allocations(f, Char, Char, Int, M, M, Int, M, typeof(alg)))
            @test isempty(allocations(f, Char, Char, Int, M, M, Int, M,
                                     Vector{UInt8}, typeof(alg)))
        end
    end
end

@testitem "Enzyme rules: widened Fast SYMM HEMM precision" tags = [:enzyme, :ad] begin
    using Enzyme, EnzymeTestUtils, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    for alg in (IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference())),
        f in (IB.symm!, IB.hemm!)
        A = Float32[1e8 1 -1e8; NaN 1 0; NaN NaN 1]
        B, C, dC = ones(Float32, 3, 1), zeros(Float32, 3, 1), zeros(Float32, 3, 1)
        autodiff(Forward, f, Const('L'), Const('U'), Const(1), Const(A),
                 Duplicated(B, ones(Float32, 3, 1)), Const(0), Duplicated(C, dC), Const(alg))
        @test C[1] == dC[1] == 1
        for T in (Float32, ComplexF32)
            C = reshape(T[1e8, 1, -1e8], 3, 1)
            dC = ones(T, 3, 1)
            derivatives = only(autodiff(Reverse, f, Const, Const('L'), Const('U'), Const(0),
                                       Const(zeros(T, 3, 3)), Const(ones(T, 3, 1)), Active(1.0),
                                       Duplicated(C, dC), Const(alg)))
            @test derivatives[6] == 1.0
        end
        for T in (Float64, ComplexF64), side in ('L', 'R'), u in ('U', 'L')
            A, B, C = T[3 1; 0.2 4], T[2 3; 4 5], T[0.1 0.2; 0.3 0.4]
            test_forward(f, Duplicated, (side, Const), (u, Const), (0.7, Duplicated),
                         (A, Duplicated), (B, Duplicated), (0.2, Duplicated), (C, Duplicated),
                         (alg, Const); rng)
            test_reverse(f, Duplicated, (side, Const), (u, Const), (0.7, Active),
                         (A, Duplicated), (B, Duplicated), (0.2, Active), (C, Duplicated),
                         (alg, Const); rng)
        end
    end
end

@testitem "Widened Fast SYMM HEMM: beta tangents and Float32 compute, and allocation" tags = [:enzyme, :ad, :allocation] setup = [TestUtils] begin
    using Enzyme
    const IB = InnerBLAS
    for inner in (IB.Fast(), IB.Reference()), f in (IB.symm!, IB.hemm!),
        T in (Float32, ComplexF32)
        alg = IB.Widened{Float64}(inner)
        e = Float32(2^-12)
        C, dC = fill(T(1 + e), 1, 1), fill(T(-1 - 2e), 1, 1)
        autodiff(Forward, f, Const('L'), Const('U'), Const(0), Const(zeros(T, 1, 1)),
                 Const(zeros(T, 1, 1)), Duplicated(1.0f0, 1.0f0 + e),
                 Duplicated(C, dC), Const(alg))
        @test dC == fill(T(2^-24), 1, 1)
    end
    alg = IB.Widened{Float32}(IB.Fast())
    concrete = IB.Widened{Float32}(IB.default_algorithm(IB.gemm!, Float32))
    for f in (IB.symm!, IB.hemm!)
        A, B, C = Float16[1 2; NaN 3], ones(Float16, 2, 3), zeros(Float16, 2, 3)
        bytes = IB.symm_workspace_size(Float16, 'L', 2, 3, alg)
        ws = zeros(UInt8, bytes)
        @test f('L', 'U', 1, A, B, 0, copy(C), ws, alg) ==
              f('L', 'U', 1, A, B, 0, copy(C), ws, concrete)
        M = Matrix{Float16}
        @test isempty(allocations(f, Char, Char, Int, M, M, Int, M,
                                 Vector{UInt8}, typeof(alg)))
    end
end

@testitem "Widened Fast SYMM workspace for BFloat16 storage" tags = [:structured] begin
    using BFloat16s: BFloat16
    const IB = InnerBLAS
    A = ones(BFloat16, 4, 4)
    for F in (Float32, Float64), side in ('L', 'R')
        alg = IB.Widened{F}(IB.Fast())
        bytes = IB.symm_workspace_size(BFloat16, side, 4, 4, alg)
        @test bytes == IB.symm_workspace_size(F, side, 4, 4, alg)
        @test bytes <= IB.symm_workspace_size(BFloat16, alg)
        @test IB.symm!(side, 'U', 1, A, A, 0, similar(A), zeros(UInt8, bytes), alg) ==
              fill(BFloat16(4), 4, 4)
    end
end
