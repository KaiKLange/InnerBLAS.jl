@testitem "Enzyme rules: mixed vector cotangents round after accumulation" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Active, Const, Duplicated
    const IB = InnerBLAS
    function pull(f, args...; seed=Const)
        ow = ntuple(_ -> false, length(args) + 1)
        cfg = EnzymeRules.RevConfig{false,false,1,ow,false,false}()
        aug = EnzymeRules.augmented_primal(cfg, Const(f), seed isa Active ? Active : Const,
                                           args...)
        EnzymeRules.reverse(cfg, Const(f), seed, aug.tape, args...)
    end
    # 65536 overflows Float16, but the updated cotangent is exactly 32.
    narrow() = Duplicated(Float16[1], Float16[-65504])
    wide() = Duplicated([0.0], [65536.0])
    for alg in (IB.Reference(), IB.Fast(), IB.Widened{Float64}(IB.Reference()))
        x = narrow()
        pull(IB.axpy!, Const(1.0), x, wide(), Const(alg))
        @test only(x.dval) == 32
        x = Duplicated(Float16[1], Float16[-1])
        pull(IB.axpy!, Const(1.0), x, Duplicated([0.0], [1.0001]), Const(alg))
        @test only(x.dval) == Float16(0.0001)
        x = Duplicated(ComplexF32[1], ComplexF32[0])
        y = Duplicated(ComplexF32[0], ComplexF32[complex(Inf, 2)])
        pull(IB.axpy!, Const(2.0), x, y, Const(alg))
        @test only(x.dval) == complex(Inf, 4)
        pull(IB.axpy!, Const(0.0), x, y, Const(alg))
        @test only(x.dval) == complex(Inf, 4)
    end
    ref = Const(IB.Reference())
    for f in (IB.dot, IB.dotc, IB.dotu)
        x = narrow()
        pull(f, x, Const([65536.0]), ref; seed=Active(1.0))
        @test only(x.dval) == 32
    end
    x = narrow()
    pull(IB.dot, x, Const(ComplexF64[65536 + 3im]), ref; seed=Active(1.0 + 0im))
    @test only(x.dval) == 32
    x = narrow()
    pull(IB.copy!, wide(), x, ref)
    @test only(x.dval) == 32
    x = narrow()
    pull(IB.axpby!, Const(1.0), x, Const(1.0), wide(), ref)
    @test only(x.dval) == 32
    x, z = narrow(), narrow()
    pull(IB.axpy_dot!, Const(1.0), x, Duplicated([65535.0], [65535.0]), z, ref;
         seed=Active(1.0))
    @test only(x.dval) == only(z.dval) == 32
    for f in (IB.ger!, IB.geru!, IB.gerc!, IB.ger_batch!, IB.gerc_batch!)
        batched = f === IB.ger_batch! || f === IB.gerc_batch!
        dims = batched ? (1, 1) : (1,)
        x = Duplicated(ones(Float16, dims), fill(Float16(-65504), dims))
        y = Duplicated(ones(Float16, dims), fill(Float16(-65504), dims))
        A = Duplicated(zeros(1, dims...), fill(65536.0, 1, dims...))
        pull(f, Const(1.0), x, y, A, ref)
        @test only(x.dval) == only(y.dval) == 32
    end
end

@testitem "Enzyme rules: constant triangular factors preserve real scales" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    function cotangent(α, active, alg)
        A = ones(ComplexF32, 1, 1)
        B = Duplicated(copy(A), fill(ComplexF32(Inf, 2), 1, 1))
        args = (Const('L'), Const('L'), Const('N'), Const('U'), Const(α),
                active ? Duplicated(A, zero(A)) : Const(A), B, Const(alg))
        ow = ntuple(_ -> false, length(args) + 1)
        cfg = EnzymeRules.RevConfig{false,false,1,ow,false,false}()
        aug = EnzymeRules.augmented_primal(cfg, Const(IB.trmm!), Const, args...)
        EnzymeRules.reverse(cfg, Const(IB.trmm!), Const, aug.tape, args...)
        return only(B.dval)
    end
    for alg in (IB.Reference(), IB.Widened{Float64}(IB.Reference()))
        @test cotangent(2.0, false, alg) == cotangent(2.0, true, alg) == complex(Inf, 4)
        @test iszero(cotangent(0.0, false, alg))
    end
    @test iszero(cotangent(1e-100, false, IB.Reference()))
end

@testitem "Enzyme rules: batched norms project complex output seeds" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    cfg = EnzymeRules.RevConfig{false,false,1,(false,false,false,false),false,false}()
    for T in (Float64, ComplexF64)
        X = Duplicated(T[3 0; 4 0], zeros(T, 2, 2))
        r = Duplicated(zeros(ComplexF64, 2), ComplexF64[1 + 2im, 7 - 3im])
        args = (r, X, Const(IB.Reference()))
        aug = EnzymeRules.augmented_primal(cfg, Const(IB.nrm2_batch!), Const, args...)
        @test r.val == [5, 0]
        EnzymeRules.reverse(cfg, Const(IB.nrm2_batch!), Const, aug.tape, args...)
        @test X.dval ≈ [0.6 0; 0.8 0]
        @test iszero(r.dval)
    end
end

@testitem "Enzyme rules: batched replay preserves old inputs and skips unwritten storage" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, BatchDuplicated, Const
    using LinearAlgebra: LowerTriangular
    const IB = InnerBLAS
    cfg = EnzymeRules.FwdConfig{false,false,2,false,false}()
    ref = Const(IB.Reference())
    uninit() = Vector{BigFloat}(undef, 2)
    v = BatchDuplicated(uninit(), (uninit(), uninit()))
    a = BatchDuplicated(big"2.0", (big"1.0", big"3.0"))
    EnzymeRules.forward(cfg, Const(IB.fill!), Const, v, a, ref)
    @test v.val == [2, 2]
    @test v.dval == ([1, 1], [3, 3])

    # The second direction uses the original C, including when β is zero.
    C = BatchDuplicated([3.0 99; 4 5], (fill(11.0, 2, 2), fill(12.0, 2, 2)))
    β = BatchDuplicated(0.0, (0.0, 2.0))
    EnzymeRules.forward(cfg, Const(IB.syrk!), Const, Const('L'), Const('N'), Const(1.0),
                        Const([1.0; 2.0;;]), β, C, ref)
    @test C.val == [1 99; 2 4]
    @test C.dval == ([0 11; 0 0], [6 12; 8 10])

    x = BatchDuplicated([3.0], ([0.0], [0.0]))
    A = BatchDuplicated(fill(2.0, 1, 1), (fill(1.0, 1, 1), fill(2.0, 1, 1)))
    EnzymeRules.forward(cfg, Const(IB.trmv!), Const, Const('L'), Const('N'), Const('N'),
                        A, x, ref)
    @test x.val == [6]
    @test x.dval == ([3], [6])

    # With a zero scale and zero scale tangents neither operation reads
    # the triangle or the old right-hand side, including their shadows.
    undef_view() = view(Matrix{BigFloat}(undef, 2, 2), 1:1, 1:1)
    undef_matrix() = BatchDuplicated(undef_view(), (undef_view(), undef_view()))
    for f in (IB.trmm!, IB.trsm!)
        G = undef_matrix()
        scale = BatchDuplicated(big"0.0", (big"0.0", big"0.0"))
        EnzymeRules.forward(cfg, Const(f), Const, Const('L'), Const('L'), Const('N'),
                            Const('N'), scale, undef_matrix(), G, ref)
        @test iszero(G.val)
        @test all(iszero, G.dval)
    end

    # Only the second scale tangent needs the unsolved right-hand side.
    for wrapped in (false, true)
        M = fill(2.0, 1, 1)
        B = BatchDuplicated(fill(6.0, 1, 1), (zero(M), zero(M)))
        α = BatchDuplicated(1.0, (0.0, 2.0))
        args = wrapped ? (α, Const(LowerTriangular(M))) :
               (Const('L'), Const('N'), Const('N'), α, Const(M))
        EnzymeRules.forward(cfg, Const(IB.trsm!), Const, Const('L'), args..., B, ref)
        @test only(B.val) == 3
        @test map(only, B.dval) == (0, 6)
    end
end

@testitem "Enzyme rules: batched replay shares aliased reduction inputs" tags = [:enzyme, :ad, :allocation] begin
    using EnzymeCore: EnzymeRules, BatchDuplicated, Const
    const IB = InnerBLAS
    function batched_dot(x)
        cfg = EnzymeRules.FwdConfig{true,true,2,false,false}()
        return EnzymeRules.forward(cfg, Const(IB.dot), BatchDuplicated{Float64}, x, x,
                                   Const(IB.Reference()))
    end
    # Two reads per element for the primal and two per tangent direction.
    struct CountedVector <: AbstractVector{Float64}
        data::Vector{Float64}
        reads::Base.RefValue{Int}
    end
    Base.size(x::CountedVector) = size(x.data)
    function Base.getindex(x::CountedVector, i::Int)
        x.reads[] += 1
        return x.data[i]
    end
    counted() = CountedVector(ones(3), Ref(0))
    v = BatchDuplicated(counted(), (counted(), counted()))
    @test batched_dot(v).dval == (6, 6)
    @test v.val.reads[] == 6 * length(v.val)

    function storage(n)
        x = BatchDuplicated(ones(n), (ones(n), fill(-2.0, n)))
        r = batched_dot(x)
        @test r.val == n
        @test r.dval == (2n, -4n)
        return @allocated batched_dot(x)
    end
    # Allow fixed runtime overhead, but no storage proportional to n.
    small = storage(1024)
    @test storage(32768) <= small + 8192
end

@testitem "Enzyme rules: batched replay shares the original Cholesky factor" tags = [:enzyme_factorizations, :ad] begin
    using EnzymeCore: EnzymeRules, BatchDuplicated, Const
    const IB = InnerBLAS
    cfg = EnzymeRules.FwdConfig{false,false,2,false,false}()
    F = BatchDuplicated(fill(2.0, 1, 1), (fill(1.0, 1, 1), fill(-2.0, 1, 1)))
    EnzymeRules.forward(cfg, Const(IB.potri!), Const, Const('L'), F, Const(IB.Reference()))
    @test only(F.val) == 0.25
    @test map(only, F.dval) == (-0.25, 0.5)
end
