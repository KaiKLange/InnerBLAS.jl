@testitem "Fast congruences: selection and structure" begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261108)
    function compare_call(f, args...)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        @test isequal(a[1:(end - 1)], b[1:(end - 1)])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16),
        n in ((0:49)..., 65, 257), herm in (false, true), transposed in (false, true),
        ua in ('U', 'L'), uc in ('U', 'L')
        m = n > 49 ? 7 : n
        trans = transposed ? (herm ? 'C' : 'T') : 'N'
        A = randn(rng, T, m, m)
        for j in 1:m, i in 1:m
            (ua == 'U' ? i > j : i < j) && (A[i, j] = T(NaN))
        end
        U = randn(rng, T, transposed ? (m, n) : (n, m))
        V = randn(rng, T, size(U))
        C = fill(T(NaN), n, n)
        ws = zeros(UInt8, max(IB.sycong_workspace_size(T, trans, m, n, IB.Fast()),
                             IB.sy2cong_workspace_size(T, trans, m, n, IB.Fast())))
        f, g = herm ? (IB.hecong!, IB.he2cong!) : (IB.sycong!, IB.sy2cong!)
        compare_call(f, uc, trans, ua, 0.7, A, U, 0, C, ws)
        compare_call(g, uc, trans, ua, 0.7, A, U, V, 0, C, ws)
        out = f(uc, trans, ua, 0.7, A, U, 0, copy(C), ws, IB.Fast())
        @test all((uc == 'U' ? i <= j : i >= j) ? isfinite(out[i, j]) :
                  isnan(out[i, j]) for j in 1:n for i in 1:n)
        herm && @test all(iszero, imag.(diag(out)))
    end
    strided(M) = view(repeat(M; inner=(2, 2)), 1:2:2size(M, 1), 1:2:2size(M, 2))
    for T in (Int, BigFloat, Float64, ComplexF64), f in (IB.sycong!, IB.hecong!)
        A, U, C = ones(T, 3, 3), ones(T, 3, 2), zeros(T, 2, 2)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'C', 3, 2, IB.Fast()))
        compare_call(f, 'l', f === IB.sycong! ? 't' : 'c', 'u', 1,
                     strided(A), strided(U), 0, strided(C), ws)
    end
    for T in (Float16, Float64, ComplexF64, BigFloat), uf in ('U', 'L'), uc in ('U', 'L')
        F = Matrix{T}(2I, 7, 7)
        U, C = ones(T, 7, 3), fill(T(NaN), 3, 3)
        ws = zeros(UInt8, IB.pocong_workspace_size(T, 7, 3, IB.Fast()))
        compare_call(IB.pocong!, uc, uf, 0.7, strided(F), strided(U), 0, strided(C), ws)
    end
    for T in (Float64, ComplexF64), wrap in (Symmetric, Hermitian)
        A = wrap(randn(rng, T, 7, 7), :L)
        U = randn(rng, T, 7, 3)
        C = wrap(fill(T(NaN), 3, 3), :U)
        ws = zeros(UInt8, IB.sycong_workspace_size(T, 'C', 7, 3, IB.Fast()))
        compare_call(IB.congruence!, 0.7, A, U, 0, C, ws)
        basis = wrap === Hermitian ? adjoint(copy(U')) : transpose(copy(transpose(U)))
        ws_basis = zeros(UInt8, IB.sycong_workspace_size(T, 'N', 7, 3, IB.Fast()))
        compare_call(IB.congruence!, 0.7, A, basis, 0, C, ws_basis)
    end
    F, U, C = Matrix{Float32}(2I, 7, 7), ones(7, 65), zeros(65, 65)
    bytes = IB.pocong_workspace_size(Float64, 7, 65, IB.Fast())
    @test_throws ArgumentError IB.pocong!('L', 'U', 1, F, U, 0, C,
                                         zeros(UInt8, bytes - 1), IB.Fast())
    @test iszero(C)
    compare_call(IB.pocong!, 'L', 'U', 1, F, U, 0, C, zeros(UInt8, bytes))
    A, U, V, C = ones(Float32, 7, 7), ones(7, 65), ones(Float32, 7, 65), zeros(65, 65)
    for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!)
        paired = f in (IB.sy2cong!, IB.he2cong!)
        query = paired ? IB.sy2cong_workspace_size : IB.sycong_workspace_size
        bytes = query(Float64, 'C', 7, 65, IB.Fast())
        args = paired ? (A, U, V) : (A, U)
        @test_throws ArgumentError f('U', 'C', 'L', 1, args..., 0, C,
                                     zeros(UInt8, bytes - 1), IB.Fast())
        @test iszero(C)
        compare_call(f, 'U', 'C', 'L', 1, args..., 0, C, zeros(UInt8, bytes))
    end
end

@testitem "Fast congruences: bounds and allocation" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        for f in (IB.sycong!, IB.hecong!, IB.sy2cong!, IB.he2cong!, IB.pocong!),
            alg in (IB.default_gemm(T), IB.Reference())
            @test IB.rounding_depth(f, IB.Fast(), T, 7, 257) >=
                  IB.rounding_depth(f, alg, T, 7, 257)
        end
        M, W = Matrix{T}, Vector{UInt8}
        for f in (IB.sycong!, IB.hecong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, Int, M, W, IB.Fast))
        end
        for f in (IB.sy2cong!, IB.he2cong!)
            @test isempty(allocations(f, Char, Char, Char, Int, M, M, M, Int, M, W, IB.Fast))
        end
        @test isempty(allocations(IB.pocong!, Char, Char, Int, M, M, Int, M, W, IB.Fast))
        for S in (Symmetric{T,M}, Hermitian{T,M})
            @test isempty(allocations(IB.congruence!, Int, S, M, Int, S, W, IB.Fast))
        end
    end
end
