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
