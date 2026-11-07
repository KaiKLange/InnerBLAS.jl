@testitem "Widened Fast remaining vectors, triangle products and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    using StableRNGs, LinearAlgebra
    const IB = InnerBLAS
    rng = StableRNG(20261109)
    alg, ref = IB.Widened{Float64}(IB.Fast()), IB.Widened{Float64}(IB.Reference())
    for T in (Float16, Float32, ComplexF32), n in 0:24
        x, y = randn(rng, T, n), randn(rng, T, n)
        for f in (IB.asum, IB.iamax, IB.nrm2)
            @test isequal(f(x, alg), f(x, ref))
        end
        @test IB.nrm2(IB.sumsq(x, alg)) == IB.nrm2(x, ref)
        for f in (IB.axpy!, IB.copy!, IB.swap!)
            args = f === IB.axpy! ? (0.7,) : ()
            a, b, c, d = copy(x), copy(y), copy(x), copy(y)
            @test isequal(f(args..., a, b, alg), f(args..., c, d, ref))
            @test a == c && b == d
        end
        @test IB.scal!(0.7, copy(x), alg) == IB.scal!(0.7, copy(x), ref)
        @test IB.fill!(copy(x), 2, alg) == IB.fill!(copy(x), 2, ref)
        @test IB.axpby!(0.7, x, 0.2, copy(y), alg) == IB.axpby!(0.7, x, 0.2, copy(y), ref)
        a, b, c, d = copy(x), copy(y), copy(x), copy(y)
        IB.rot!(a, b, 0.6, 0.8, alg); IB.rot!(c, d, 0.6, 0.8, ref)
        @test a == c && b == d
        a, b = copy(y), copy(y)
        @test IB.axpy_dot!(0.7, x, a, x, alg) == IB.axpy_dot!(0.7, x, b, x, ref)
        @test a == b
        A = randn(rng, T, n, n)
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            @test f(0.7, x, y, copy(A), alg) == f(0.7, x, y, copy(A), ref)
        end
        for u in ('U', 'L')
            for f in (IB.symv!, IB.hemv!)
                @test f(u, 0.7, A, x, 0.2, copy(y), alg) == f(u, 0.7, A, x, 0.2, copy(y), ref)
                @test IB.symv_workspace_size(T, n, alg) == 0
            end
            for f in (IB.syr!, IB.her!)
                @test f(u, 0.7, x, copy(A), alg) == f(u, 0.7, x, copy(A), ref)
            end
            for f in (IB.syr2!, IB.her2!)
                @test f(u, 0.7, x, y, copy(A), alg) == f(u, 0.7, x, y, copy(A), ref)
            end
        end
        X, Y, AA = reshape(x, n, 1), reshape(y, n, 1), reshape(A, n, n, 1)
        for f in (IB.ger_batch!, IB.gerc_batch!)
            @test f(0.7, X, Y, copy(AA), alg) == f(0.7, X, Y, copy(AA), ref)
        end
        @test IB.nrm2_batch!(zeros(real(T), 1), X, alg) == IB.nrm2_batch!(zeros(real(T), 1), X, ref)
    end
    for T in (Float16, Float32, ComplexF32), n in (0:24..., 65), k in (0, 7, 257), u in ('L', 'U')
        S = promote_type(Float64, T)
        concrete = IB.Widened{Float64}(IB.default_algorithm(IB.gemm!, S))
        A, B, C = randn(rng, T, n, k), randn(rng, T, n, k), fill(T(NaN), n, n)
        for f in (IB.syrk!, IB.herk!, IB.syr2k!, IB.her2k!, IB.gemmt!)
            rk = f in (IB.syrk!, IB.herk!)
            query = rk ? IB.syrk_workspace_size : IB.gemmt_workspace_size
            bytes = query(T, n, k, alg)
            @test bytes == query(T, n, k, concrete)
            @test bytes <= query(T, alg)
            for trans in ('N', 'T'), workspace in (false, true)
                herm = f in (IB.herk!, IB.her2k!)
                t = trans == 'T' && herm ? 'C' : trans
                a, b = trans == 'N' ? (A, B) : (copy(transpose(A)), copy(transpose(B)))
                args = f === IB.gemmt! ? (u, 'N', 'T', 0.7, A, B) :
                       rk ? (u, t, 0.7, a) : (u, t, 0.7, a, b)
                ws = workspace ? (zeros(UInt8, bytes),) : ()
                got = f(args..., 0, copy(C), ws..., alg)
                expected = f(args..., 0, copy(C), ws..., concrete)
                @test isequal(got, expected)
                if n == 7 && k == 7
                    exact = f(args..., 0, zeros(T, n, n), ref)
                    for j in 1:n, i in (u == 'U' ? (1:j) : (j:n))
                        @test isapprox(got[i,j], exact[i,j]; atol=100eps(real(T)), rtol=100eps(real(T)))
                    end
                end
            end
            @test IB.rounding_depth(f, alg, S, n, k) >= IB.rounding_depth(f, concrete, S, n, k)
            @test IB.storage_roundings(f, alg, n, k) >= IB.storage_roundings(f, concrete, n, k)
        end
    end
    V, M, P = Vector{Float32}, Matrix{Float32}, typeof(alg)
    for f in (IB.asum, IB.iamax, IB.nrm2, IB.sumsq)
        @test isempty(allocations(f, V, P))
    end
    @test isempty(allocations(IB.axpy!, Float64, V, V, P))
    @test isempty(allocations(IB.axpby!, Float64, V, Float64, V, P))
    @test isempty(allocations(IB.rot!, V, V, Float64, Float64, P))
    @test isempty(allocations(IB.symv!, Char, Float64, M, V, Float64, V, P))
    @test isempty(allocations(IB.syrk!, Char, Char, Float64, M, Float64, M, P))
    @test isempty(allocations(IB.her2k!, Char, Char, Float64, M, M, Float64, M, Vector{UInt8}, P))
    @test isempty(allocations(IB.gemmt!, Char, Char, Char, Float64, M, M, Float64, M, P))
end

@testitem "Widened Fast triangle query precision" tags = [:other] begin
    const IB = InnerBLAS
    alg=IB.Widened{Float64}(IB.Fast())
    for f in (IB.symv!,IB.hemv!,IB.syrk!,IB.herk!,IB.gemmt!,IB.syr2k!,IB.her2k!)
        dims=f in (IB.symv!,IB.hemv!) ? (3,) : (3,4)
        # Converting the scalar to the storage type would overflow here.
        @test IB.underflow_weight(f,alg,Float16,1e8,dims...) ==
              IB.underflow_weight(f,alg,Float64,1e8,dims...)
    end
end
