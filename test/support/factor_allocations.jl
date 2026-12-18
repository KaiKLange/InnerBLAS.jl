# The contract table checks the explicit default with workspace: Float64 in
# the default suite, the other BLAS types in the sweep. These signatures
# exercise the other entries, including a row view.
function check_factor_allocations(f, T)
    V = typeof(view(zeros(T, 4, 4), 1:2:3, :))
    args(M) = f === InnerBLAS.getrf! ? (M, Vector{Int}) : (Char, M)
    dense = args(Matrix{T})
    ws = Vector{UInt8}
    default = InnerBLAS.default_algorithm(f, T)
    @test isempty(allocations(f, dense..., typeof(default)))
    @test isempty(allocations(f, dense..., ws))
    @test isempty(allocations(f, dense..., InnerBLAS.Reference))
    @test isempty(allocations(f, args(V)..., ws))
    if f !== InnerBLAS.potri!
        profile = InnerBLAS.gemm_profile(T, :avx512)
        alg = InnerBLAS.Blocked(InnerBLAS.DEFAULT_FACTORIZATION_NB, profile.bysize, profile.trsm)
        @test isempty(allocations(f, dense..., ws, typeof(alg)))
    end
end
