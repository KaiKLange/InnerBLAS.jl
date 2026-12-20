@testitem "GEMM projection edges and streaming rank one" tags = [:products, :allocation] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(1951)

    # One inner step: every route rounds each product once, so Fast gives
    # the bits of the reference. The row counts pass the stream thresholds
    # of both architectures, and the column counts every pass width.
    function check_outer(T, rng)
        f = floatmax(real(T))
        for m in (15, 16, 17, 31, 32, 33, 63, 64, 79, 1023, 1024, 1025, 1031),
            n in (1, 2, 3, 4, 7, 16), flag in ('N', 'T', 'C')
            A = randn(rng, T, m, 1)
            B = randn(rng, T, flag == 'N' ? (1, n) : (n, 1))
            C = randn(rng, T, m, n)
            A[1] = A[end] = T <: Complex ? complex(f, -f) : f
            B[1] = T <: Complex ? complex(1, -2) : -2
            C[2] = T <: Complex ? complex(Inf, 2) : Inf
            A[2] = -zero(T)
            scalars = T <: Complex ? (0.0, 1.0, one(T), T(0.5im)) : (0.0, 1.0, T(0.5))
            for α in (-1.0, last(scalars)), β in scalars
                Y = iszero(β) ? fill(T(NaN), size(C)) : copy(C)
                ref = IB.gemm!('N', flag, α, A, B, β, copy(Y), IB.Reference())
                IB.gemm!('N', flag, α, A, B, β, Y, IB.Fast())
                @test isequal(Y, ref)
                # The stream shapes of both architectures, on every host. A real
                # scalar stays real, as at the entry point.
                αT, βT = map(s -> s isa Real ? real(T)(s) : T(s), (α, β))
                for (W, G) in ((32, 1), (64, 1), (64, 4))
                    X = iszero(β) ? fill(T(NaN), size(C)) : copy(C)
                    GC.@preserve A B X begin
                        IB.gemm_outer!(Val(W ÷ sizeof(real(T))), Val(G), αT,
                                       IB.ColumnAddress(A), IB.ColumnAddress(B), βT,
                                       IB.ColumnAddress(X), m, n, flag == 'N', flag == 'C')
                    end
                    @test isequal(X, ref)
                end
            end
            IB.gemm!('N', flag, -one(T), A, B, one(T), C, IB.Fast())
            @test (@allocated IB.gemm!('N', flag, -one(T), A, B, one(T), C, IB.Fast())) == 0
        end
        # Padded columns at odd addresses, and rows beyond the views.
        m, n = 1027, 7
        PA, PB, PC = randn(rng, T, m + 3, 2), randn(rng, T, n + 2, 2), randn(rng, T, m + 3, n)
        A, B, C = view(PA, 2:(m + 1), 2:2), view(PB, 2:(n + 1), 2:2), view(PC, 2:(m + 1), :)
        guard = (PC[1, :], PC[(m + 2):end, :])
        ref = IB.gemm!('N', 'C', -1, A, B, 1, copy(C), IB.Reference())
        IB.gemm!('N', 'C', -1, A, B, 1, C, IB.Fast())
        @test isequal(C, ref)
        @test (PC[1, :], PC[(m + 2):end, :]) == guard
    end
    foreach(T -> check_outer(T, rng), (Float32, Float64, ComplexF32, ComplexF64))

    # The rank-one routes need no scratch: a new task, which owns no
    # workspace yet, allocates nothing for a product above the work
    # threshold. AArch64 has no such route for Float32.
    update_bytes(A, B, C) = @allocated IB.gemm!('N', 'C', -1, A, B, 1, C, IB.Fast())
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        m, n = cld(IB.TASK_WORKSPACE_WORK, 16) + 5, 16
        A, B, C = randn(rng, T, m, 1), randn(rng, T, n, 1), zeros(T, m, n)
        update_bytes(A, B, C)
        direct = Sys.ARCH === :x86_64 || (Sys.ARCH === :aarch64 && T !== Float32)
        bytes = fetch(Threads.@spawn update_bytes($A, $B, $C))
        @test !direct || bytes == 0
    end

    for T in (Float32, Float64, ComplexF32, ComplexF64)
        g = IB.default_gemm(T)
        # Every remainder of the six-column schedule, with partial rows.
        shapes = [(33, 4, 7), (65, 10, 257), (2048, 16, 32), (4096, 16, 24), (4097, 16, 32),
                  (37, 17, 13), (37, 18, 13)]
        append!(shapes, [(m, n, 5) for m in (37, 48) for n in 1:13])
        for (m, n, k) in shapes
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

    # The kernels that AArch64 selects, called directly so that every host
    # runs them: all row remainders of the ten-row tile and of the stream.
    function check_kernel(rng, m, k)
        A, B, C = randn(rng, m + 1, k), randn(rng, 17, k), randn(rng, m + 1, 16)
        A[1, 1] = floatmax(Float64)
        B[1, 1] = 2.0
        C[1, 1] = floatmax(Float64)
        Av, Bv, Cv = view(A, 1:m, :), view(B, 1:16, :), view(C, 1:m, :)
        ref = IB.gemm!('N', 'T', -1, Av, Bv, 1, copy(Cv), IB.Reference())
        guard = C[m + 1, :]
        ws = zeros(UInt8, 10 * k * sizeof(Float64) + 63)
        GC.@preserve A B C ws begin
            a = IB.ColumnPanel{Float64}(IB.first_address(Av), stride(Av, 2))
            b = IB.RowPanel{Float64}(IB.first_address(Bv), stride(Bv, 2))
            c = IB.ColumnPanel{Float64}(IB.first_address(Cv), stride(Cv, 2))
            if k == 1
                IB.gemm_tall_rank_one!(a, b, c, m)
            else
                scratch = IB.ColumnPanel{Float64}(Ptr{Float64}(first(IB.workspace_buffers(ws))),
                                                  10)
                IB.gemm_tall_update!(a, b, c, m, k, scratch)
            end
        end
        @test isequal(Cv, ref)
        @test C[m + 1, :] == guard
    end
    rng = Xoshiro(2047)
    for m in 0:41, k in (1, 2, 24, 33)
        check_kernel(rng, m, k)
    end
    for r in 0:9
        check_update(rng, 8192 + r, (24, 32, 39, 48)[1 + r % 4], isodd(r) ? 'T' : 'C', r > 4)
    end
    for m in (8192, 8193, 8194, 8195, 24576)
        check_update(rng, m, 1, 'C', isodd(m))
    end
end
