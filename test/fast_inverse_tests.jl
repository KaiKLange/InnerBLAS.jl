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
            # adjoints of the diagonal blocks (TransposedLauum). A BLAS type
            # up to order TRTRI_FAST_UNBLOCKED_ORDER inverts unblocked.
            d = IB.default_algorithm(f, zeros(T, 0, 0))
            copied = f === IB.potri! && u == 'L' && workspace && T <: Union{Float32,Float64}
            inner = copied ? IB.TransposedLauum(d) : d
            alg = T === Float16 ? d : f === IB.trtri! ? IB.default_triangular(T) :
                  IB.UnblockedInverse(inner)
            expected = f(prefix..., copy(F), rest..., alg)
            @test isequal(f(prefix..., copy(F), rest..., IB.Fast()), expected)
        end
    end
    for T in (Float64, ComplexF64), (f, prefix, query) in
        ((IB.trtri!, ('l', 'n'), IB.trtri_workspace_size), (IB.potri!, ('l',), IB.potri_workspace_size))
        A = T[2 0; 1 3]
        S = view(repeat(A; inner=(2,2)), 1:2:4, 1:2:4)
        computed, expected = f(prefix..., S, IB.Fast()), f(prefix..., copy(A), IB.Reference())
        @test rounding_close(first(computed), first(expected), 2)
        @test isequal(Base.tail(computed), Base.tail(expected))
        singular = T[2 0; 1 0]
        before = copy(singular)
        @test f(prefix..., singular, IB.Fast())[2] == 2
        @test isequal(singular, before)
        # The bounds of TRTRI follow the unblocked inverse up to the order
        # of the type; the product of POTRI keeps the default.
        o = IB.type_entry(IB.TRTRI_FAST_UNBLOCKED_ORDER, T)
        for n in (129, o, o + 1)
            unblocked = f === IB.trtri! && n <= o
            alg = unblocked ? IB.default_triangular(T) : IB.default_trtri(T)
            @test IB.rounding_depth(f, IB.Fast(), T, n) == IB.rounding_depth(f, alg, T, n)
            @test IB.underflow_weight(f, IB.Fast(), T, n) == IB.underflow_weight(f, alg, T, n)
            # The requirement of POTRI is that of its product.
            d = IB.default_trtri(T)
            inner = f === IB.potri! && T <: Real ? IB.TransposedLauum(d) : d
            @test query(T, n, IB.Fast()) == (unblocked ? 0 : query(T, n, inner))
        end
        @test isempty(allocations(f, map(typeof, prefix)..., Matrix{T}, Vector{UInt8}, typeof(IB.Fast())))
        # The blocked inverse of a ComplexF64 triangle packs no operand at
        # this order and needs no workspace.
        bytes = query(T, o + 1, IB.Fast())
        @test bytes > 0 || (f === IB.trtri! && T === ComplexF64)
        if bytes > 0
            F = Matrix{T}(I, o + 1, o + 1)
            @test_throws ArgumentError f(prefix..., F, zeros(UInt8, bytes - 1), IB.Fast())
            @test F == I
        end
        @test_throws DimensionMismatch f(prefix..., ones(T, 2, 3), IB.Fast())
        @test_throws ArgumentError f(prefix..., ones(Int, 2, 2), IB.Fast())
    end
end

@testitem "Fast inverses: lower potri! on copies in the workspace" tags = [:other, :allocation] setup = [TestUtils, PotriCases] begin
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
        # These orders take the unblocked inverse (TRTRI_FAST_UNBLOCKED_ORDER).
        r, info = IB.potri!('L', copy(F), ws, IB.Fast())
        @test info == 0
        @test bits_equal(r, first(IB.potri!('L', copy(F), ws, IB.UnblockedInverse(alg))))
        @test all(isnan, r[i, j] for j in 1:n for i in 1:(j - 1))
        # Without a workspace: the default product.
        @test bits_equal(first(IB.potri!('L', copy(F), IB.Fast())),
                         first(IB.potri!('L', copy(F), IB.UnblockedInverse(d))))
        # The product of the inverse of trtri! with Fast with its adjoint
        # within the bound of the depth of the inner algorithm.
        X = Matrix(LowerTriangular(to_reference(first(IB.trtri!('L', 'N', copy(F), ws, IB.Fast())))))
        P = X' * X
        SP = abs.(X)' * abs.(X)
        EB = product_bound(SP, IB.rounding_depth(IB.potri!, IB.Fast(), T, n), 1,
                           IB.underflow_weight(IB.potri!, IB.Fast(), T, n), T)
        Zh = Matrix(LowerTriangular(to_reference(r)))
        stored = [i >= j for i in 1:n, j in 1:n]
        @test residual_ratio((Zh - P)[stored], EB[stored]) <= 1
        # The order is a value of one compiled method.
        n == 1 &&
            @test isempty(allocations(IB.potri!, Char, Matrix{T}, Vector{UInt8}, typeof(IB.Fast())))
    end
end

@testitem "Fast inverses: unblocked inverse up to the threshold order" tags = [:other] setup = [
    TestUtils, PotriCases,
] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2362)
    for T in (Float32, ComplexF64), u in ('U', 'L'), step in (0, 1)
        o = IB.type_entry(IB.TRTRI_FAST_UNBLOCKED_ORDER, T)
        n = o + step
        F = cholesky_factor(rng, T, u, n)
        d = IB.default_trtri(T)
        ws = zeros(UInt8, max(IB.trtri_workspace_size(T, n, IB.Fast()),
                              IB.potri_workspace_size(T, n, IB.Fast())))
        # TRTRI: the unblocked default Vectorized up to the order, then the
        # blocked default, with and without a workspace.
        alg = n <= o ? IB.default_triangular(T) : d
        expected = first(IB.trtri!(u, 'N', copy(F), alg))
        @test bits_equal(first(IB.trtri!(u, 'N', copy(F), IB.Fast())), expected)
        @test bits_equal(first(IB.trtri!(u, 'N', copy(F), ws, IB.Fast())), expected)
        # POTRI: the same inverse, then the product of Fast.
        copied = u == 'L' && T <: Real
        inner = copied ? IB.TransposedLauum(d) : d
        alg = n <= o ? IB.UnblockedInverse(inner) : inner
        @test bits_equal(first(IB.potri!(u, copy(F), ws, IB.Fast())),
                         first(IB.potri!(u, copy(F), ws, alg)))
        alg = n <= o ? IB.UnblockedInverse(d) : d
        @test bits_equal(first(IB.potri!(u, copy(F), IB.Fast())), first(IB.potri!(u, copy(F), alg)))
    end
end
