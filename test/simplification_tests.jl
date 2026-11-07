@testitem "factorization roles: unused choices do not tune" tags = [:other] begin
    const IB = InnerBLAS
    ref = IB.Reference()
    for unused in (IB.Tuned(), IB.Fast(IB.Tuned()), IB.Vectorized{2,1}())
        inverse = IB.Blocked(2, unused, ref, ref)
        @test IB.trtri_workspace_size(Float64, 0, inverse) == 0
        @test IB.trtri_workspace_size(Float64, inverse) == 0
        A = [2.0 0.0; 0.25 4.0]
        @test isequal(IB.trtri!('L', 'N', copy(A), inverse),
                      IB.trtri!('L', 'N', copy(A), IB.Blocked(2, ref, ref)))
        for f in (IB.getrf!, IB.hegst!, IB.sygst!)
            alg = IB.Blocked(2, ref, ref, unused)
            @test typeof(IB.resolve_factorization(f, alg, Float64)) == typeof(IB.Blocked(2, ref, ref))
        end
    end
    wide = IB.Widened{Float64}(ref)
    @test_throws ArgumentError IB.trtri_workspace_size(Float64, 0, IB.Blocked(2, wide, ref))
    @test_throws ArgumentError IB.getrf_workspace_size(Float64, 0, 0, IB.Blocked(2, ref, ref, wide))
end

@testitem "AD helpers: dense scalar products and allocation" tags = [:enzyme, :ad, :allocation] begin
    using EnzymeCore
    const E = Base.get_extension(InnerBLAS, :InnerBLASEnzymeCoreExt)
    function check_inner(::Type{T}) where {T}
        P = reshape(T[(i % 7 - 3) / 8 for i in 1:256], 16, 16)
        T <: Complex && (P .+= T(0.125im))
        Q = reverse(P; dims=1)
        copied(P, Q) = InnerBLAS.dotc(vec(collect(P)), vec(collect(Q)))
        for (A, B) in ((P, Q), (P, P), (view(P, 1:2:16, :), view(Q, 1:2:16, :)),
                       (transpose(P), adjoint(Q)))
            @test isequal(E.inner(A, B), copied(A, B))
        end
        E.inner(P, Q); copied(P, Q)
        @test (@allocated E.inner(P, Q)) < (@allocated copied(P, Q))
    end
    foreach(check_inner, (Float32, Float64, ComplexF32, ComplexF64))
end
