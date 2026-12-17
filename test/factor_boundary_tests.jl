@testitem "factorization block and workspace limits" tags = [:structured] begin
    using LinearAlgebra: I
    const IB = InnerBLAS
    n = typemax(Int)
    ref = IB.Reference()
    alg = IB.Blocked(n - 1, ref, ref)
    @test IB.getrf_workspace_size(Float64, n, n, alg) == 0
    @test IB.potrf_workspace_size(Float64, n, alg) == 0
    @test_throws ArgumentError IB.hegst_workspace_size(Int, 1, 8, alg)
    @test_throws ArgumentError IB.geqrf_pullback_workspace_size(
        Float64, 10^10, 10^9, IB.blocked_geqrf(Float64))
    A = reverse(Matrix{Float64}(I, 9, 9); dims=1)
    B = copy(A)
    p, q = zeros(Int, 9), zeros(Int, 9)
    @test IB.getrf!(A, p, IB.Blocked(n, ref, ref)) == IB.getrf!(B, q, ref)
    @test A == B && p == q
end
