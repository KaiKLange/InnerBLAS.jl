@testitem "factorization roles: unused choices do not tune" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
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

@testitem "factorization roles: defaults resolve to themselves, Fast roles resolve" tags = [:other] setup = [TestUtils] begin
    pin_tuned_profiles!()
    const IB = InnerBLAS
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        trsm = IB.default_trsm(T)
        for (f, d) in ((IB.potrf!, IB.default_potrf(T)), (IB.getrf!, IB.default_getrf(T)),
                       (IB.potri!, IB.default_trtri(T)), (IB.potrs!, trsm), (IB.getrs!, trsm))
            @test IB.resolve_factorization(f, d, T) === d
            @test IB.resolve_tuned(d, T) === d
        end
        # trtri! ignores the update role, which becomes the reference only
        # when it could tune or resolve.
        d = IB.default_trtri(T)
        @test IB.resolve_factorization(IB.trtri!, d, T) === d
        for u in (IB.Tuned(), IB.Fast())
            r = IB.resolve_factorization(IB.trtri!, IB.Blocked(d.nb, u, d.solve, d.panel), T)
            @test r.update === IB.Reference() && r.solve === d.solve && r.panel === d.panel
            @test IB.resolve_factorization(IB.trtri!, r, T) === r
        end
        # A Fast role in any position, also within a Sided solve, resolves.
        fast = IB.Fast()
        @test !IB.has_fast_role(typeof(d)) && IB.has_fast_role(typeof(IB.Sided(fast, trsm.right)))
        s = IB.resolve_factorization(IB.potrs!, IB.Sided(fast, trsm.right), T)
        @test !IB.has_fast_role(typeof(s)) && s.right === trsm.right
        b = IB.resolve_factorization(IB.potrf!, IB.Blocked(64, fast, IB.Sided(trsm.left, fast)), T)
        @test !IB.has_fast_role(typeof(b))
        q = IB.resolve_factorization(IB.geqrf!,
                                     IB.Blocked(32, IB.Reference(), IB.Reference(),
                                                IB.Unblocked(fast, IB.Reference(), fast)), T)
        @test !IB.has_fast_role(typeof(q))
    end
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
