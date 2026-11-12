# Tests of the rank-k products with a strided `C` whose rows are not
# contiguous: the tiles of the unpacked and packed drivers store its elements
# one at a time, with the bits of the same call on a contiguous `C`, for
# `syrk!`, `herk!`, `gemmt!`, `syr2k!` and `her2k!`, both triangles, every
# flag, tile edges and scalars, with β == 0 on a NaN-filled output; allocation.

@testitem "syrk!, herk!, gemmt!: a C with strided rows has the bits of a contiguous C" tags = [:products] setup = [
    TestUtils,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(4101)
    layouts = (C -> copyto!(view(zeros(eltype(C), 2size(C, 1), size(C, 2)), 1:2:(2size(C, 1)), :),
                            C),
               C -> PermutedDimsArray(permutedims(C), (2, 1)))
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        d = IB.default_algorithm(IB.syrk!, T)
        small = typeof(d.packed)(16, 24, 12)
        for (n, k) in ((1, 1), (5, 3), (17, 9), (40, 300)), uplo in ('U', 'L'),
            alg in (d, d.unpacked, small), (α, β) in ((T(0.5), T(-0.25)), (one(T), zero(T)))

            C0 = iszero(β) ? fill(T(NaN), n, n) : test_randn(rng, T, n, n)
            ws = zeros(UInt8, IB.gemmt_workspace_size(T, n, k, alg isa IB.Unpacked ? d : alg))
            # A call with a workspace and, for an algorithm that runs without
            # one, a call without it.
            function check(f, args...)
                expected = f(args..., copy(C0), ws, alg)
                for layout in layouts
                    @test bits_equal(collect(f(args..., layout(C0), ws, alg)), expected)
                end
                alg isa IB.Packed && return nothing
                expected = f(args..., copy(C0), alg)
                for layout in layouts
                    @test bits_equal(collect(f(args..., layout(C0), alg)), expected)
                end
            end
            for trans in ('N', 'T')
                A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                check(IB.syrk!, uplo, trans, α, A, β)
                check(IB.syr2k!, uplo, trans, α, A, B, β)
            end
            if T <: Complex
                for trans in ('N', 'C')
                    A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                    B = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                    check(IB.herk!, uplo, trans, real(α), A, real(β))
                    check(IB.her2k!, uplo, trans, α, A, B, real(β))
                end
            end
            for ta in ('N', 'T'), tb in ('N', 'T')
                A = ta == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
                B = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
                check(IB.gemmt!, uplo, ta, tb, α, A, B, β)
            end
        end
    end
end

@testitem "syrk!, herk!: a C with strided rows does not allocate" tags = [:products, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for T in (Float64, ComplexF32)
        M = Matrix{T}
        Cs = typeof(view(zeros(T, 8, 4), 1:2:8, :))
        V = Vector{UInt8}
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, Cs,
                                  typeof(IB.default_algorithm(IB.syrk!, T))))
        @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, Cs, V))
        @test isempty(allocations(IB.gemmt!, Char, Char, Char, T, M, M, T, Cs, V))
    end
end
