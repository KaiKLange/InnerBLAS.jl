# Tests of `gemm!` with a strided `C` whose rows are not contiguous: the
# register tiles of the unpacked, packed and packed-operand drivers store its
# elements one at a time, with the bits of the same call on a contiguous `C`,
# for every pair of flags, tile edges, scalars and layouts of `C`, with
# β == 0 on a NaN-filled output; allocation.

@testitem "gemm!: a C with strided rows has the bits of a contiguous C" tags = [:products] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(3801)
    # The layouts of C: every second row, rows in reverse order at a stride of
    # 3 and every second column, and rows stored contiguously.
    layouts = (C -> copyto!(view(zeros(eltype(C), 2size(C, 1), size(C, 2)), 1:2:(2size(C, 1)), :),
                            C),
               C -> copyto!(view(zeros(eltype(C), 3size(C, 1), 2size(C, 2)), (3size(C, 1)):-3:1,
                                 1:2:(2size(C, 2))), C),
               C -> PermutedDimsArray(permutedims(C), (2, 1)))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.gemm!, T)
        small = typeof(d.packed)(16, 24, 12)
        flags = T <: Complex ? ('N', 'T', 'C') : ('N', 'T')
        for (m, n, k) in ((1, 1, 1), (5, 3, 2), (17, 13, 9), (33, 7, 40), (9, 30, 300)), fa in flags,
            fb in flags

            A = fa == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B = fb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = test_randn(rng, T, m, n)
            for (α, β) in ((T(0.5), T(-0.25)), (one(T), zero(T))), alg in (d, d.unpacked, small)
                ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg isa IB.Unpacked ? d : alg))
                start = iszero(β) ? fill(T(NaN), m, n) : C0
                expected_ws = IB.gemm!(fa, fb, α, A, B, β, copy(start), ws, alg)
                for layout in layouts
                    @test bits_equal(collect(IB.gemm!(fa, fb, α, A, B, β, layout(start), ws,
                                                      alg)), expected_ws)
                    # Packed requires a workspace.
                    alg isa IB.Packed && continue
                    expected = IB.gemm!(fa, fb, α, A, B, β, copy(start), alg)
                    @test bits_equal(collect(IB.gemm!(fa, fb, α, A, B, β, layout(start), alg)),
                                     expected)
                end
                # A packed operand B.
                if !(alg isa IB.Unpacked)
                    p = alg isa IB.BySize ? alg.packed : alg
                    PB = IB.pack_b(fb, B, zeros(UInt8, IB.packed_b_size(T, k, n, p)), p)
                    wsb = zeros(UInt8, IB.gemm_workspace_size(PB, m))
                    expected_b = IB.gemm!(fa, α, A, PB, β, copy(start), wsb)
                    for layout in layouts
                        @test bits_equal(collect(IB.gemm!(fa, α, A, PB, β, layout(start), wsb)),
                                         expected_b)
                    end
                end
            end
        end
    end
end

@testitem "gemm!: a C with strided rows does not allocate" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        Cs = typeof(view(zeros(T, 8, 4), 1:2:8, :))
        V = Vector{UInt8}
        d = IB.default_algorithm(IB.gemm!, T)
        # The call without an algorithm can take the workspace of the task.
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, Cs, typeof(d)))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, Cs, V))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, Cs, V, typeof(d.packed)))
        @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, Cs, typeof(d.unpacked)))
    end
end
