function check_profile_allocations(::Type{T}, target) where {T}
    IB = InnerBLAS
    profile = IB.gemm_profile(T, target)
    M, Ws, R = Matrix{T}, Vector{UInt8}, real(T)
    product, solve = typeof(profile.bysize), typeof(profile.trsm)
    @test isempty(allocations(IB.gemm!, Char, Char, T, M, M, T, M, Ws, product))
    @test isempty(allocations(IB.syrk!, Char, Char, T, M, T, M, Ws, product))
    @test isempty(allocations(IB.herk!, Char, Char, R, M, R, M, Ws, product))
    @test isempty(allocations(IB.trsm!, Char, Char, Char, Char, T, M, M, Ws, solve))
end
