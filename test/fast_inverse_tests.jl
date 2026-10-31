@testitem "Fast inverses: contracts and allocation" setup = [TestUtils] begin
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
            @test isequal(f(prefix..., copy(F), rest..., IB.Fast()), f(prefix..., copy(F), rest...))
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
