@testitem "Fast inverses: contracts and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261025)
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64),
        n in ((0:49)..., 65, 129), workspace in (false, true), u in ('U', 'L')
        A = randn(rng, T, n, n) / T(max(n, 1))
        for j in 1:n, i in 1:n
            i == j && (A[i,j] = T(2))
            (u == 'U' ? i > j : i < j) && (A[i,j] = T(NaN))
        end
        for (f, prefix, query) in ((IB.trtri!, (u, 'N'), IB.trtri_workspace_size),
                                   (IB.trtri!, (u, 'U'), IB.trtri_workspace_size),
                                   (IB.potri!, (u,), IB.potri_workspace_size))
            F = copy(A)
            length(prefix) == 2 && prefix[2] == 'U' && foreach(i -> F[i,i] = T(NaN), 1:n)
            ws = zeros(UInt8, query(T, n, IB.Fast()))
            rest = workspace ? (ws,) : ()
            # The lower product of a real type with a workspace takes copied
            # adjoints of the diagonal blocks (TransposedLauum).
            d = IB.default_algorithm(f, zeros(T, 0, 0))
            copied = f === IB.potri! && u == 'L' && workspace && T <: Union{Float32,Float64}
            expected = copied ? f(prefix..., copy(F), rest..., IB.TransposedLauum(d)) :
                       f(prefix..., copy(F), rest...)
            @test isequal(f(prefix..., copy(F), rest..., IB.Fast()), expected)
        end
    end
    for T in (Float64, ComplexF64), (f, prefix, query) in
        ((IB.trtri!, ('l', 'n'), IB.trtri_workspace_size), (IB.potri!, ('l',), IB.potri_workspace_size))
        A = T[2 0; 1 3]
        S = view(repeat(A; inner=(2,2)), 1:2:4, 1:2:4)
        @test isequal(f(prefix..., S, IB.Fast()), f(prefix..., copy(A)))
        singular = T[2 0; 1 0]
        before = copy(singular)
        @test f(prefix..., singular, IB.Fast())[2] == 2
        @test isequal(singular, before)
        @test IB.rounding_depth(f, IB.Fast(), T, 129) == IB.rounding_depth(f, IB.default_trtri(T), T, 129)
        @test IB.underflow_weight(f, IB.Fast(), T, 129) == IB.underflow_weight(f, IB.default_trtri(T), T, 129)
        for rest in ((), (Vector{UInt8},))
            @test isempty(allocations(f, map(typeof, prefix)..., Matrix{T}, rest..., typeof(IB.Fast())))
        end
        bytes = query(T, 129, IB.Fast())
        @test bytes > 0
        F = Matrix{T}(I, 129, 129)
        @test_throws ArgumentError f(prefix..., F, zeros(UInt8, bytes - 1), IB.Fast())
        @test F == I
        @test_throws DimensionMismatch f(prefix..., ones(T, 2, 3), IB.Fast())
        @test_throws ArgumentError f(prefix..., ones(Int, 2, 2), IB.Fast())
    end
end

@testitem "Fast inverses: lower potri! with copied adjoints" tags = [:other, :allocation] setup = [TestUtils, PotriCases] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2361)
    for T in (Float32, Float64), n in (1, 63, 64, 65, 130, 200)
        F = cholesky_factor(rng, T, 'L', n)
        F .+= triu(fill(T(NaN), n, n), 1)   # the other triangle is not read
        d = IB.default_algorithm(IB.potri!, F)
        alg = IB.TransposedLauum(d)
        ws = zeros(UInt8, IB.potri_workspace_size(T, n, IB.Fast()))
        @test length(ws) == IB.potri_workspace_size(T, n, alg)
        r, info = IB.potri!('L', copy(F), ws, IB.Fast())
        @test info == 0
        @test bits_equal(r, first(IB.potri!('L', copy(F), ws, alg)))
        @test all(isnan, r[i, j] for j in 1:n for i in 1:(j - 1))
        # Without a workspace, and for the upper triangle: the default.
        @test bits_equal(first(IB.potri!('L', copy(F), IB.Fast())), first(IB.potri!('L', copy(F))))
        # The product of the inverse of trtri! with its adjoint within the
        # bound of the depth of the inner algorithm.
        X = Matrix(LowerTriangular(to_reference(first(IB.trtri!('L', 'N', copy(F), ws, d)))))
        P = X' * X
        SP = abs.(X)' * abs.(X)
        EB = product_bound(SP, IB.rounding_depth(IB.potri!, IB.Fast(), T, n), 1,
                           IB.underflow_weight(IB.potri!, IB.Fast(), T, n), T)
        Zh = Matrix(LowerTriangular(to_reference(r)))
        stored = [i >= j for i in 1:n, j in 1:n]
        @test residual_ratio((Zh - P)[stored], EB[stored]) <= 1
        @test isempty(allocations(IB.potri!, Char, Matrix{T}, Vector{UInt8}, typeof(IB.Fast())))
    end
end
