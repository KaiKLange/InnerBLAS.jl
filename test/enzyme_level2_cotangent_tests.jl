# The reverse rules of trmv!, symv!, hemv!, syr!, her!, syr2! and her2! compute
# the cotangents of a default call on arrays of one BLAS type with the default
# level 2 kernels. A call with an explicit algorithm takes the matrix
# pullbacks on one column; both give the same cotangents up to rounding.

@testitem "Enzyme rules: level 2 cotangents by the default kernels match the matrix pullbacks" tags = [:enzyme, :ad] setup = [TestUtils] begin
    using Enzyme
    using EnzymeCore: EnzymeRules
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20261111)
    config(n) = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, n + 1),false,false}()
    # The shadows after the reverse rule of `f(args...)` with the arguments
    # `active` duplicated and the cotangent `seed` of the output.
    function shadows(f, args, active, out, seed, shadow0, extra)
        a = map(x -> x isa AbstractArray ? copy(x) : x, args)
        sh = map(i -> i in active ? copy(shadow0[i]) : nothing, 1:length(a))
        ann = (ntuple(i -> i in active ? Duplicated(a[i], sh[i]) : Const(a[i]), length(a))...,
               map(Const, extra)...)
        c = config(length(ann))
        RT = Const{typeof(a[out])}
        aug = EnzymeRules.augmented_primal(c, Const(f), RT, ann...)
        copyto!(sh[out], seed)
        EnzymeRules.reverse(c, Const(f), RT, aug.tape, ann...)
        return sh
    end
    function check(f, args, active, out)
        T = eltype(args[out])
        seed = randn(rng, T, size(args[out]))
        shadow0 = map(x -> x isa AbstractArray ? randn(rng, eltype(x), size(x)) : nothing, args)
        direct = shadows(f, args, active, out, seed, shadow0, ())
        matrix = shadows(f, args, active, out, seed, shadow0, (IB.Reference(),))
        n = length(seed)
        for i in active
            @test norm(direct[i] - matrix[i]) <= 64n * eps(real(T)) * max(norm(matrix[i]), 1)
        end
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64), n in (0, 1, 2, 5, 17), u in ('U', 'L')
        A, x, y = randn(rng, T, n, n), randn(rng, T, n), randn(rng, T, n)
        α = T <: Complex ? T(0.7, -0.4) : T(0.7)
        β = T <: Complex ? T(0.3, 0.2) : T(0.3)
        for t in ('N', 'T', 'C'), d in ('N', 'U'), active in ((5,), (4, 5))
            check(IB.trmv!, (u, t, d, A, x), active, 5)
        end
        for active in ((6,), (4, 6), (3, 6), (3, 4, 6))
            check(IB.symv!, (u, α, A, x, β, y), active, 6)
            check(IB.hemv!, (u, α, A, x, β, y), active, 6)
        end
        for active in ((5,), (3, 5), (4, 5), (3, 4, 5))
            check(IB.syr2!, (u, α, x, y, A), active, 5)
            check(IB.her2!, (u, α, x, y, A), active, 5)
        end
        for active in ((4,), (3, 4))
            check(IB.syr!, (u, α, x, A), active, 4)
            check(IB.her!, (u, real(α), x, A), active, 4)
        end
    end
    # The default kernels run for a default call, the matrix pullbacks otherwise.
    Ext = Base.get_extension(IB, :InnerBLASEnzymeCoreExt)
    v, w = ones(3), ones(Float32, 3)
    @test Ext.direct_cotangents(Float64, (), v, v)
    @test !Ext.direct_cotangents(Float64, (Const(IB.Reference()),), v, v)
    @test !Ext.direct_cotangents(Float64, (), v, w)
    @test !Ext.direct_cotangents(BigFloat, (), big.(v))
end
