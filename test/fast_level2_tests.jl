@testitem "Fast level 2: selection, flags and workspace" begin
    using LinearAlgebra
    const IB = InnerBLAS
    function compare_call(f, args)
        a, b = deepcopy(args), deepcopy(args)
        @test isequal(f(a..., IB.Fast()), f(b...))
        # Scratch offsets depend on each buffer's address, not on arithmetic.
        last_operand = args[end] isa Vector{UInt8} ? length(args) - 1 : length(args)
        @test isequal(a[1:last_operand], b[1:last_operand])
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16), n in (0:49..., 65)
        A = T[i == j ? 4 : (i + j) / 128 for i in 1:n, j in 1:n]
        T <: Complex && (A .+= T(0, 1 / 64))
        x, y = T[mod(i, 7) / 8 for i in 1:n], T[mod(i, 5) / 8 for i in 1:n]
        for trans in ('N', 'T', 'C')
            B = T[(i + j) / 128 for i in 1:n, j in 1:(n + 2)]
            m, k = trans == 'N' ? size(B) : reverse(size(B))
            v, out = ones(T, k), fill(T(NaN), m)
            compare_call(IB.gemv!, (trans, 1.25, B, v, 0, out))
            ws = zeros(UInt8, IB.gemv_workspace_size(T, m, k, IB.Fast()))
            compare_call(IB.gemv!, (trans, 1.25, B, v, 0, out, ws))
            for uplo in ('U', 'L'), diag in ('N', 'U'), f in (IB.trsv!, IB.trmv!)
                compare_call(f, (uplo, trans, diag, A, x))
            end
        end
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            compare_call(f, (1.25, x, y, A))
        end
        for uplo in ('U', 'L')
            for f in (IB.symv!, IB.hemv!)
                compare_call(f, (uplo, 1.25, A, x, 0.5, y))
                ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
                compare_call(f, (uplo, 1.25, A, x, 0.5, y, ws))
            end
            for f in (IB.syr!, IB.her!)
                compare_call(f, (uplo, 1.25, x, A))
            end
            for f in (IB.syr2!, IB.her2!)
                compare_call(f, (uplo, 1.25, x, y, A))
            end
        end
    end
end

@testitem "Fast level 2: layouts, wrappers and validation" setup = [TestUtils] begin
    using LinearAlgebra
    const IB = InnerBLAS
    A = [i == j ? 4.0 : (i + j) / 128 for i in 1:7, j in 1:7]
    x = collect(1.0:7.0)
    for (_, M) in matrix_variants(A)
        for trans in ('N', 'T', 'C')
            a, b = view(zeros(14), 1:2:14), view(zeros(14), 1:2:14)
            IB.gemv!(trans, 1, M, x, 0, a, IB.Fast())
            IB.gemv!(trans, 1, M, x, 0, b)
            @test a == b
            for f in (IB.trsv!, IB.trmv!)
                a .= x; b .= x
                f('L', trans, 'N', M, a, UInt8[], IB.Fast())
                f('L', trans, 'N', M, b)
                @test a == b
            end
        end
        for f in (IB.symv!, IB.hemv!)
            @test f('L', 1, M, x, 0, zeros(7), IB.Fast()) ==
                  f('L', 1, M, x, 0, zeros(7))
        end
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            a, b = deepcopy(M), deepcopy(M)
            @test f(1, x, x, a, IB.Fast()) == f(1, x, x, b)
        end
    end
    @test IB.gemv!(1, transpose(A), x, 0, zeros(7), IB.Fast()) ==
          IB.gemv!(1, transpose(A), x, 0, zeros(7))
    for f in (IB.trsv!, IB.trmv!), M in (LowerTriangular(A), adjoint(UnitUpperTriangular(A)))
        @test f(M, copy(x), IB.Fast()) == f(M, copy(x))
    end
    # Query bounds are enforced even when mixed types select a no-scratch fallback.
    B = Float32.(A)
    for (f, query, args) in (
        (IB.gemv!, IB.gemv_workspace_size, ('N', 1, B, x, 0, zeros(7))),
        (IB.symv!, IB.symv_workspace_size, ('L', 1, B, x, 0, zeros(7))))
        bytes = query === IB.gemv_workspace_size ? query(Float64, 7, 7, IB.Fast()) :
                query(Float64, 7, IB.Fast())
        @test bytes > 0
        @test_throws ArgumentError f(args..., zeros(UInt8, bytes - 1), IB.Fast())
        @test args[end] == zeros(7)
        @test f(args..., zeros(UInt8, bytes), IB.Fast()) == f(deepcopy(args)...)
    end
    @test IB.gemv!('N', 1, Int.(round.(A)), Int.(x), 0, zeros(Int, 7), IB.Fast()) ==
          IB.gemv!('N', 1, Int.(round.(A)), Int.(x), 0, zeros(Int, 7))
    @test_throws ArgumentError IB.gemv!('X', 1, A, x, 0, zeros(7), IB.Fast())
    @test_throws DimensionMismatch IB.gemv!('N', 1, A, ones(6), 0, zeros(7), IB.Fast())
    @test_throws ArgumentError IB.her!('L', 1im, x, copy(A), IB.Fast())
    for query in (IB.symv_workspace_size, IB.trsv_workspace_size)
        @test_throws ArgumentError query(Float64, -1, IB.Fast())
    end
    @test_throws ArgumentError IB.gemv_workspace_size(Float64, -1, 7, IB.Fast())
end

@testitem "Fast level 2: accuracy queries and allocation" setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF64)
        A, x, y = ones(T, 7, 7), ones(T, 7), ones(T, 7)
        for (f, args, dims, scalars) in (
            (IB.gemv!, ('N', 1, A, x, 0, y), (7, 7), (1,)),
            (IB.symv!, ('L', 1, A, x, 0, y), (7,), (1,)),
            (IB.hemv!, ('L', 1, A, x, 0, y), (7,), (1,)),
            (IB.ger!, (1, x, y, A), (7, 7), (1,)),
            (IB.geru!, (1, x, y, A), (7, 7), (1,)),
            (IB.gerc!, (1, x, y, A), (7, 7), (1,)),
            (IB.syr!, ('L', 1, x, A), (7,), (1,)),
            (IB.her!, ('L', 1, x, A), (7,), (1,)),
            (IB.syr2!, ('L', 1, x, y, A), (7,), (1,)),
            (IB.her2!, ('L', 1, x, y, A), (7,), (1,)),
            (IB.trsv!, ('L', 'N', 'N', A, x), (7,), ()),
            (IB.trmv!, ('L', 'N', 'N', A, x), (7,), ()))
            @test isempty(allocations(f, map(typeof, args)..., typeof(IB.Fast())))
            for inner in (IB.default_algorithm(f, T), IB.Reference())
                @test IB.rounding_depth(f, IB.Fast(), T, dims...) >=
                      IB.rounding_depth(f, inner, T, dims...)
                @test IB.underflow_weight(f, IB.Fast(), T, scalars..., dims...) >=
                      IB.underflow_weight(f, inner, T, scalars..., dims...)
            end
        end
        ws = zeros(UInt8, IB.gemv_workspace_size(T, 7, 7, IB.Fast()))
        @test isempty(allocations(IB.gemv!, Char, Int, typeof(A), typeof(x), Int,
                                 typeof(y), typeof(ws), typeof(IB.Fast())))
        @test isempty(allocations(IB.hemv!, Char, Int, typeof(A), typeof(x), Int,
                                 typeof(y), typeof(ws), typeof(IB.Fast())))
    end
end
