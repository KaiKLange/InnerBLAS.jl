# Tests of the packed operand of `gemm!`: the bits of the flag form with the
# algorithm of the packing for every pair of flags, scalars and sizes around
# the blocks and micro-panels, with unit-stride and other layouts of `C`; the
# quick paths; the reuse of one packed operand by many calls and by
# concurrent calls; the sizes, the errors and allocation.

@testitem "gemm! with a packed B: the bits of the flag form" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3301)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.gemm!, T, T, T).packed
        # Blocks smaller than the sizes, so that every dimension crosses
        # them, and the default blocks.
        small = typeof(d)(16, 9, 10)
        sizes = [(0, 3, 2), (3, 0, 2), (4, 5, 0), (1, 1, 1), (7, 13, 9), (13, 7, 10),
                 (31, 23, 19), (40, 41, 37)]
        for p in (small, d), (m, n, k) in sizes, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C')
            A = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C = test_randn(rng, T, m, n)
            buffer = fill(0xff, IB.packed_b_size(T, k, n, p))
            PB = IB.pack_b(tb, B, buffer, p)
            @test size(PB) == (k, n) && eltype(PB) === T
            ws = fill(0xff, IB.gemm_workspace_size(PB, m))
            full = fill(0xff, IB.gemm_workspace_size(T, m, n, k, p))
            for (α, β) in ((T(0.5), T(2)), (T(1), T(0)), (one(real(T)), T(-1)))
                expected = IB.gemm!(ta, tb, α, A, B, β, copy(C), full, p)
                @test bits_equal(IB.gemm!(ta, α, A, PB, β, copy(C), ws), expected)
                # β == 0 writes C without reading it.
                if iszero(β)
                    @test bits_equal(IB.gemm!(ta, α, A, PB, β, nan_filled(T, m, n), ws), expected)
                end
            end
            # Mutate the view itself and check the unused rows of its parent.
            for (_, Av) in matrix_variants(A), (_, Cv) in matrix_variants(C)
                expected = IB.gemm!(ta, tb, T(0.5), Av, B, T(2), copy(C), full, p)
                outside = Cv isa SubArray ? copy(parent(Cv)) : nothing
                @test IB.gemm!(ta, T(0.5), Av, PB, T(2), Cv, ws) === Cv
                @test bits_equal(collect(Cv), expected)
                if outside !== nothing
                    view(outside, parentindices(Cv)...) .= expected
                    @test bits_equal(parent(Cv), outside)
                end
            end
            # A complex α with a real type is rejected; α = 0 gives β C
            # without reading A.
            if m > 0 && n > 0
                An = fill(T(NaN), size(A))
                @test bits_equal(IB.gemm!(ta, 0, An, PB, T(2), copy(C), ws),
                                 IB.gemm!(ta, tb, 0, An, B, T(2), copy(C), full, p))
            end
        end
    end
end

@testitem "gemm! with a packed B: output views and buffer checks" tags = [:products] begin
    const IB = InnerBLAS
    bytes = IB.packed_b_size(Float64, 1, 2)
    PB = IB.pack_b('N', [2.0 3.0], zeros(UInt8, bytes))
    ws = zeros(UInt8, IB.gemm_workspace_size(PB, 2))
    A = ones(1, 1)
    P = fill(8.0, 1, 2)
    for cols in ([1, 1], StepRangeLen(1, 0, 2)), α in (0.0, 1.0)
        C = view(P, :, cols)
        @test_throws ArgumentError IB.gemm!('N', α, A, PB, 0, C, ws)
        @test all(==(8.0), P)
    end
    @test_throws ArgumentError IB.gemm!('N', 1, A, PB, 0, reshape(1.0:2.0, 1, 2), ws)
    C = view(P, :, 2:-1:1)
    @test IB.gemm!('N', 1, A, PB, 0, C, ws) === C
    @test P == [3.0 2.0]
    for (buffer, offset) in ((PB.buffer, -1), (PB.buffer, 64),
                              (view(zeros(UInt8, 2bytes), 1:2:2bytes), PB.offset))
        bad = IB.PackedB{Float64}(PB.alg, buffer, offset, 1, 2)
        @test_throws ArgumentError IB.gemm!('N', 0, A, bad, 0, P, ws)
        @test P == [3.0 2.0]
    end
    huge = big(2)^150
    for dims in ((huge, 1), (1, huge))
        @test_throws ArgumentError IB.packed_b_size(Float64, dims...)
    end
    @test IB.packed_b_size(Float64, 0, huge) == IB.packed_b_size(Float64, huge, 0) == 63
end

@testitem "gemm! with a packed B: reuse, concurrent calls, errors and allocation" tags = [:products, :allocation] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3302)
    for T in (Float64, ComplexF32)
        d = IB.default_algorithm(IB.gemm!, T, T, T).packed
        p = typeof(d)(16, 9, 10)
        k, n = 23, 17
        B = test_randn(rng, T, k, n)
        PB = IB.pack_b('N', B, zeros(UInt8, IB.packed_b_size(T, k, n, p)), p)
        # The default algorithm is the packed one of the default of gemm!.
        @test IB.pack_b('N', B, zeros(UInt8, IB.packed_b_size(T, k, n))).alg === d
        # One packed operand, many products: each the flag form with B.
        for m in (1, 8, 33)
            A = test_randn(rng, T, m, k)
            C = test_randn(rng, T, m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(PB, m))
            full = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, p))
            @test bits_equal(IB.gemm!('N', T(2), A, PB, T(1), copy(C), ws),
                             IB.gemm!('N', 'N', T(2), A, B, T(1), copy(C), full, p))
        end
        # Later changes of B do not reach the packed operand.
        A = test_randn(rng, T, 9, k)
        before = IB.gemm!('N', T(1), A, PB, T(0), zeros(T, 9, n),
                          zeros(UInt8, IB.gemm_workspace_size(PB, 9)))
        Bc = copy(B)
        B .= 0
        @test bits_equal(IB.gemm!('N', T(1), A, PB, T(0), zeros(T, 9, n),
                                  zeros(UInt8, IB.gemm_workspace_size(PB, 9))), before)
        B .= Bc
        # A copy of the bytes at another offset from a 64-byte boundary, as
        # by deepcopy or serialization, reads the blocks at the stored offset.
        ws9 = zeros(UInt8, IB.gemm_workspace_size(PB, 9))
        len = length(PB.buffer)
        for shift in (0, 8, 16, 40)
            base = zeros(UInt8, len + 128)
            s = shift + IB.aligned_offset(UInt(pointer(base)), 64)
            moved = view(base, (s + 1):(s + len))
            copyto!(moved, PB.buffer)
            PM = IB.PackedB{T}(PB.alg, moved, PB.offset, k, n)
            @test bits_equal(IB.gemm!('N', T(1), A, PM, T(0), zeros(T, 9, n), ws9), before)
        end
        @test bits_equal(IB.gemm!('N', T(1), A, deepcopy(PB), T(0), zeros(T, 9, n), ws9),
                         before)
        # A buffer that shrank after the packing raises before any write.
        short = IB.PackedB{T}(PB.alg, PB.buffer[1:(end - 64)], PB.offset, k, n)
        Cs = fill(T(7), 9, n)
        @test_throws ArgumentError IB.gemm!('N', T(1), A, short, T(0), Cs, ws9)
        @test all(==(T(7)), Cs)
        # Concurrent calls share the packed operand, each with its own C and
        # workspace.
        m = 40
        A = test_randn(rng, T, m, k)
        ws = zeros(UInt8, IB.gemm_workspace_size(PB, m))
        call(out) = IB.gemm!('N', T(1), A, PB, T(0), out.C, out.ws)
        @test concurrent_results_match(call, () -> (; C=zeros(T, m, n), ws=copy(ws)), (A,))
        # The sizes: k rows of the blocks of columns rounded up to NR, and the
        # packed block of op(A) of the call.
        NR = typeof(p).parameters[3]
        MR = typeof(p).parameters[1] * typeof(p).parameters[2]
        @test IB.packed_b_size(T, k, n, p) ==
              k * (fld(n, p.nc) * cld(p.nc, NR) + cld(rem(n, p.nc), NR)) * NR * sizeof(T) + 63
        @test IB.gemm_workspace_size(PB, m) == cld(min(p.mc, m), MR) * MR * min(p.kc, k) *
                                               sizeof(T) + 63
        @test IB.packed_b_size(T, 0, 5, p) == 63
        # Errors before any write.
        small = zeros(UInt8, IB.packed_b_size(T, k, n, p) - 1)
        @test_throws ArgumentError IB.pack_b('N', B, small, p)
        @test all(iszero, small)
        @test_throws ArgumentError IB.pack_b('X', B, zeros(UInt8, 10^5), p)
        @test_throws ArgumentError IB.packed_b_size(T, -1, 2, p)
        @test_throws ArgumentError IB.pack_b('N', Float16.(real.(B)), zeros(UInt8, 10^5))
        @test_throws ArgumentError IB.packed_b_size(Float16, 2, 2)
        # Sizes whose intermediate products overflow Int128 or Int.
        q = IB.Packed{2,1,2,1}(2, 2, 2)
        for (k, n) in ((1 << 62, 1 << 62), (typemax(Int), 1), (1, typemax(Int)))
            @test_throws ArgumentError IB.packed_b_size(T, k, n, q)
        end
        A = test_randn(rng, T, 5, k)
        C = test_randn(rng, T, 5, n)
        ws = zeros(UInt8, IB.gemm_workspace_size(PB, 5))
        for (Aw, Cw) in ((test_randn(rng, T, 5, k + 1), C), (A, test_randn(rng, T, 5, n + 1)),
                         (A, test_randn(rng, T, 6, n)))
            Cc = copy(Cw)
            @test_throws DimensionMismatch IB.gemm!('N', 1, Aw, PB, 1, Cc, ws)
            @test bits_equal(Cc, Cw)
        end
        W = real(T) === Float64 ? Float32 : Float64
        Cc = copy(C)
        @test_throws ArgumentError IB.gemm!('N', 1, W.(real.(A)), PB, 1, Cc, ws)
        @test_throws ArgumentError IB.gemm!('N', 1, A, PB, 1, Cc, ws[1:(end - 1)])
        T <: Real && @test_throws ArgumentError IB.gemm!('N', 1im, A, PB, 1, Cc, ws)
        @test bits_equal(Cc, C)
        # Allocation.
        M, V = Matrix{T}, Vector{UInt8}
        @test isempty(allocations(IB.pack_b, Char, M, V, typeof(p)))
        @test isempty(allocations(IB.pack_b, Char, typeof(view(B, 1:2:k, :)), V, typeof(p)))
        @test isempty(allocations(IB.gemm!, Char, real(T), M, typeof(PB), real(T), M, V))
        @test isempty(allocations(IB.gemm!, Char, T, M, typeof(PB), T,
                                  typeof(view(C, 1:2:5, :)), V))
    end
end
