@testitem "GEMM projection edges and streaming complex rank one" tags = [:products, :allocation] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(1951)

    function check_outer(T, rng)
        for m in (1023, 1024, 1025, 1031), flag in ('N', 'T', 'C')
            A = randn(rng, T, m, 1)
            B = randn(rng, T, flag == 'N' ? (1, 16) : (16, 1))
            C = randn(rng, T, m, 16)
            f = floatmax(real(T))
            A[1] = A[end] = complex(f, -f)
            B[1] = complex(1, -2)
            C[2] = complex(Inf, 2)
            for α in (-1.0, T(0.5im)), β in (0.0, 1.0, one(T), T(0.5im))
                Y = iszero(β) ? fill(T(NaN), size(C)) : copy(C)
                ref = IB.gemm!('N', flag, α, A, B, β, copy(Y), IB.Reference())
                IB.gemm!('N', flag, α, A, B, β, Y, IB.Fast())
                @test isequal(Y, ref)
            end
            IB.gemm!('N', flag, -one(T), A, B, one(T), C, IB.Fast())
            @test (@allocated IB.gemm!('N', flag, -one(T), A, B, one(T), C, IB.Fast())) == 0
        end
    end
    check_outer(ComplexF32, rng)
    check_outer(ComplexF64, rng)

    for T in (Float32, Float64, ComplexF32, ComplexF64)
        g = IB.default_gemm(T)
        for (m, n, k) in ((33, 4, 7), (65, 10, 257), (2048, 16, 32), (4096, 16, 24),
                          (4097, 16, 32), (37, 17, 13), (37, 18, 13))
            A = randn(rng, T, m, k)
            B = randn(rng, T, n, k)
            C = fill(T(NaN), m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, g.packed))
            # With no scratch, BySize runs the same inner blocks directly.
            ref = IB.gemm!('N', 'C', -one(T), A, B, 0, copy(C), g)
            for alg in (g.packed, IB.Fast())
                fill!(C, T(NaN))
                IB.gemm!('N', 'C', -one(T), A, B, 0, C, ws, alg)
                @test isequal(C, ref)
            end
            buffer = zeros(UInt8, IB.packed_b_size(T, k, n, g.packed))
            pb = IB.pack_b('C', B, buffer, g.packed)
            IB.gemm!('N', -one(T), A, pb, 0, C, ws)
            @test isequal(C, ref)
        end
    end
end

@testitem "Fast GEMM tall Float64 updates" tags = [:products, :allocation] begin
    using Random
    const IB = InnerBLAS

    function check_update(rng, m, k, flag, reverse)
        # A, B and C have padding, and the workspace starts at an odd address.
        cols = reverse ? (k:-1:1) : (1:1:k)
        A = view(randn(rng, m + 3, k), 1:m, cols)
        B = view(randn(rng, 19, k), 1:16, cols)
        parent = randn(rng, m + 3, 16)
        guard = copy(parent[m+1:end, :])
        C = view(parent, 1:m, reverse ? (16:-1:1) : (1:1:16))
        A[1, 1] = A[end, 1] = floatmax(Float64)
        B[1, 1] = 2.0
        C[1, 1] = C[end, 1] = floatmax(Float64)
        # Seeding the inner sum with C would hide the overflow above.
        A[2, :] .= -0.0
        C[2, :] .= -0.0
        A[3, 1] = NaN
        bytes = IB.gemm_workspace_size(Float64, m, 16, k, IB.Fast())
        buf = fill(0xa5, bytes + 2)
        ws = view(buf, 2:(bytes + 1))
        ref = IB.gemm!('N', flag, -1, A, B, 1, copy(C), IB.Reference())
        IB.gemm!('N', flag, -1, A, B, 1, C, ws, IB.Fast())
        @test isequal(C, ref)
        @test C[1, 1] == C[end, 1] == -Inf
        @test (@allocated IB.gemm!('N', flag, -1, A, B, 1, C, ws, IB.Fast())) == 0
        @test buf[1] == buf[end] == 0xa5
        @test parent[m+1:end, :] == guard
    end

    rng = Xoshiro(2047)
    for r in 0:9
        check_update(rng, 8192 + r, (24, 32, 39, 48)[1 + r % 4], isodd(r) ? 'T' : 'C', r > 4)
    end
    for m in (8192, 8193, 8194, 8195, 24576)
        check_update(rng, m, 1, 'C', isodd(m))
    end
end
