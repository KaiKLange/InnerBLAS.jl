# The internal algorithm Peeled takes a head only when it fits the first
# vector. With vectors narrower than 64 bytes a longer head takes the loops
# without one, so every element enters.

@testitem "Peeled: vectors narrower than a cache line count every element" tags = [:other] begin
    const IB = InnerBLAS
    for T in (Float64, Float32, ComplexF64), (W, U) in ((2, 1), (4, 2), (8, 4)), off in 1:9
        n = 4500
        x = view(ones(T, n + 16), off:(off + n - 1))
        @test IB.asum(x, IB.Peeled{W,U}()) == n
        @test IB.dotc(x, x, IB.Peeled{W,U}()) == n
        @test IB.nrm2(x, IB.Peeled{W,U}())^2 ≈ n
    end
end
