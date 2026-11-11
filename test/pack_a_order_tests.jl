# An untransposed `A` of at least `PACK_A_COLUMN_BYTES` is packed one column
# after the other, a smaller one by micro-panels. A block of a large `A` and
# its copy in a small matrix give the same packed bytes.

@testitem "pack_a!: a large A packed by columns gives the bytes of the same block of a small A" tags = [:products] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(11)
    for T in (Float64, Float32, ComplexF64, ComplexF32), MR in (4, 8, 16)
        m = 1100
        k = cld(IB.PACK_A_COLUMN_BYTES, m * sizeof(T))
        A = rand(rng, T, m, k)
        @test IB.pack_a_by_columns(A)
        for (ic, pc, mb, kb) in ((1, 1, 3MR, 5), (7, k - 40, 5MR + 3, 41), (m - 2MR, 3, 2MR + 1, 1),
                                 (m - 191, 9, 192, 256), (2, 2, MR - 1, 7))
            block = A[ic:(ic + mb - 1), pc:(pc + kb - 1)]
            @test !IB.pack_a_by_columns(block)
            len = cld(mb, MR) * MR * kb
            large, small = fill(T(NaN), len), fill(T(NaN), len)
            GC.@preserve large small begin
                IB.pack_a!(Val(MR), IB.NoTrans(), A, pointer(large), ic, pc, mb, kb)
                IB.pack_a!(Val(MR), IB.NoTrans(), block, pointer(small), 1, 1, mb, kb)
            end
            @test reinterpret(UInt8, large) == reinterpret(UInt8, small)
            @test !any(isnan, large)
        end
    end
end
