@testsetup module StridedDerivativeCases
using Enzyme, LinearAlgebra, Random, Test
export check_strided

# The parent's unused entries expose writes outside the view, including writes
# into another column or batch member. Seed the output alone for reverse mode.
function padded(A)
    p = fill(eltype(A)(-71), (2 .* size(A) .+ 1)...)
    return copyto!(view(p, (2:2:2n for n in size(A))...), A)
end

function intact(v)
    p = copy(parent(v))
    p[parentindices(v)...] .= -71
    return all(==(-71), p)
end

function check_strided(rng, f, annotate, oracle, inputs; output=length(inputs))
    direction = map(x -> randn(rng, eltype(x), size(x)), inputs)
    seed = randn(rng, eltype(inputs[output]), size(inputs[output]))
    h = 2.0^-17
    offset(s) = map((a, d) -> a + (s*h)*d, inputs, direction)
    expected = oracle(inputs...)
    tangent = (oracle(offset(1)...) - oracle(offset(-1)...)) / (2h)
    # Ignore the return alias (or factorization status). The output view is
    # the only seed, so an independently computed dot product checks reverse mode.
    function mutate!(args...)
        f(args...)
        return nothing
    end
    for mode in (Forward, Reverse)
        a = map(padded, inputs)
        d = map(eachindex(inputs)) do i
            padded(mode === Forward ? direction[i] : i == output ? seed : zero(inputs[i]))
        end
        args = annotate(map(Duplicated, a, Tuple(d))...)
        autodiff(mode, Const(mutate!), Const, args...)
        for i in eachindex(inputs)
            if i == output
                @test a[i] ≈ expected
            else
                @test isequal(a[i], inputs[i])
                mode === Forward && @test isequal(d[i], direction[i])
            end
            @test intact(a[i]) && intact(d[i])
        end
        if mode === Forward
            @test d[output] ≈ tangent rtol=2e-8 atol=2e-9
        else
            @test real(dot(seed, tangent)) ≈ sum(i -> real(dot(d[i], direction[i])),
                                                   eachindex(d)) rtol=2e-8 atol=2e-9
        end
    end
end
end

@testitem "Enzyme strided factors and inverses" tags = [:enzyme_factorizations, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6327)
    A = randn(rng, 3, 3)
    H = A * A' + 3I
    L = Matrix(cholesky(Symmetric(H)).L)
    stored(Y, A) = tril(Y) + triu(A, 1)
    lower(a) = (Const('L'), a)
    check_strided(rng, IB.potrf!, lower, a -> stored(cholesky(Symmetric(a, :L)).L, a), (H,))
    check_strided(rng, IB.trtri!, a -> (Const('L'), Const('N'), a),
                  a -> stored(inv(LowerTriangular(a)), a), (L,))
    check_strided(rng, IB.potri!, lower, a -> stored(inv(LowerTriangular(a)*LowerTriangular(a)'), a), (L,))
    check_strided(rng, IB.potrs!, (a, b) -> (Const('L'), a, b),
                  (a, b) -> LowerTriangular(a)' \ (LowerTriangular(a) \ b),
                  (L, randn(rng, 3, 2)))
end

@testitem "Enzyme strided symmetric and batched products" tags = [:enzyme, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6331)
    A = randn(rng, 3, 3)
    X, Y = randn(rng, 3, 2), randn(rng, 3, 2)
    args(a, x, y) = (Const(0.5), a, x, Const(-0.25), y)
    check_strided(rng, IB.symm!, (a, x, y) -> (Const('L'), Const('U'), args(a, x, y)...),
                  (a, x, y) -> 0.5 * Symmetric(a, :U) * x - 0.25y, (A, X, Y))
    check_strided(rng, IB.gemv_batch!, (a, x, y) -> (Const('T'), args(a, x, y)...),
                  (a, x, y) -> 0.5 * a' * x - 0.25y, (A, X, Y))
    check_strided(rng, IB.nrm2_batch!, (r, x) -> (r, x),
                  (r, x) -> [norm(v) for v in eachcol(x)], (randn(rng, 2), X); output=1)
    L = cat(A + 5I, transpose(A) + 5I; dims=3)
    check_strided(rng, IB.trsv_batch!, (l, x) -> (Const('L'), Const('N'), Const('N'), l, x),
                  (l, x) -> hcat([LowerTriangular(l[:, :, j]) \ x[:, j] for j in axes(x, 2)]...), (L, X))
end

@testitem "Enzyme strided batched rank-one updates" tags = [:enzyme, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6337)
    for (f, T) in ((IB.ger_batch!, Float64), (IB.gerc_batch!, ComplexF64))
        inputs = (randn(rng, T, 3, 2), randn(rng, T, 4, 2), randn(rng, T, 3, 4, 2))
        oracle(x, y, a) = cat([a[:, :, j] + 0.5 * x[:, j] * y[:, j]' for j in axes(x, 2)]...; dims=3)
        check_strided(rng, f, (x, y, a) -> (Const(0.5), x, y, a), oracle, inputs)
    end
end

@testitem "Enzyme strided Hermitian rank update with real-valued complex scalars" tags = [:enzyme, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6339)
    A, C = randn(rng, ComplexF64, 3, 2), randn(rng, ComplexF64, 3, 3)
    function oracle(a, c)
        updated = 0.5 * a * a' - 0.25c
        return triu(updated, 1) + Diagonal(real.(diag(updated))) + tril(c, -1)
    end
    annotations(a, c) = (Const('U'), Const('N'), Const(0.5 + 0im), a, Const(-0.25 + 0im), c)
    check_strided(rng, IB.herk!, annotations, oracle, (A, C))
end

@testitem "Enzyme Hermitian scalar directions and zero output scale" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Active, Const, Duplicated
    const IB = InnerBLAS
    f = Const(IB.herk!)
    flags = (Const('U'), Const('N'))
    A = reshape(ComplexF32[1, im], 2, 1)
    C = ComplexF32[1 2im; 3 4]
    G = ComplexF32[1 1+im; -1 2]
    fwd = EnzymeRules.FwdConfig{true,true,1,false,false}()
    # A real-only scalar direction must be real before conversion to Float32.
    dC = copy(G)
    b = Duplicated(1.0 + 0im, complex(1.0, 2.0^-180))
    @test_throws ArgumentError EnzymeRules.forward(fwd, f, Duplicated, flags...,
        Const(1), Const(A), b, Duplicated(copy(C), dC))
    @test dC == G

    args = (flags..., Active(1.0 + 0im), Const(A), Active(0.0 + 0im), Duplicated(copy(C), copy(G)))
    rev = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1 + length(args)),false,false}()
    aug = EnzymeRules.augmented_primal(rev, f, Const, args...)
    grads = EnzymeRules.reverse(rev, f, Const, aug.tape, args...)
    # In each scalar pairing, the upper off-diagonal contributes once and
    # the diagonal contributes its real part. The lower seed passes through.
    @test grads[3] === 2.0 + 0im
    @test grads[5] === 11.0 + 0im
    @test last(args).dval == ComplexF32[0 0; -1 0]
end

@testitem "Enzyme Hermitian product scalar projections and inactive output" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Active, Const, Duplicated
    const IB = InnerBLAS
    A = ComplexF32[2 im; -im 3]
    M = ComplexF32[1 im; 2 3]
    C = ComplexF32[1 im; 5 1]
    G = ComplexF32[2 1; -7 4]
    alg = IB.Reference()
    cfg = EnzymeRules.FwdConfig{true,true,1,false,false}()
    for (f, flags, arrays, ws, real_alpha) in (
        (IB.her2k!, ('U','N'), (A,M), (), false),
        (IB.herkw!, ('U','N'), (A,Float32[2,3]), (IB.syrkw_workspace_size(ComplexF32,2,2,alg),), true),
        (IB.hecong!, ('U','N','U'), (A,M), (IB.sycong_workspace_size(ComplexF32,'N',2,2,alg),), true),
        (IB.he2cong!, ('U','N','U'), (A,M,M), (IB.sy2cong_workspace_size(ComplexF32,'N',2,2,alg),), false),
        (IB.pocong!, ('U','U'), (A,M), (IB.pocong_workspace_size(ComplexF32,2,2,alg),), true))
        tail = (map(n -> Const(zeros(UInt8, n)), ws)..., Const(alg))
        args(a,b,c) = (map(Const,flags)..., a, map(Const,arrays)..., b, c, tail...)
        out = Duplicated(copy(C), copy(G))
        invalid = args(Const(1), Duplicated(0.0+0im, complex(0.0, 2.0^-180)), out)
        @test_throws ArgumentError EnzymeRules.forward(cfg, Const(f), typeof(out), invalid...)
        @test out.val == C && out.dval == G
        out.dval[1,1] = NaN
        EnzymeRules.forward(cfg, Const(f), typeof(out), args(Const(1), Const(2.0^-180), out)...)
        @test out.dval == ComplexF32[0 0; -7 0]
        for seed in (G, ComplexF32[Inf 1; -7 NaN])
            out = Duplicated(copy(C), copy(seed))
            active = args(Active(1.0+0im), Active(0.0+0im), out)
            rev = EnzymeRules.RevConfig{false,false,1,ntuple(_ -> false, 1+length(active)),false,false}()
            tape = EnzymeRules.augmented_primal(rev, Const(f), Const, active...).tape
            grads = EnzymeRules.reverse(rev, Const(f), Const, tape, active...)
            if seed === G
                real_alpha && @test isreal(grads[length(flags)+1])
                @test grads[length(flags)+length(arrays)+2] === 6.0+0im
            end
            @test out.dval == ComplexF32[0 0; -7 0]
        end
    end
end

@testitem "Enzyme strided GEMV with a constant matrix and two shadow directions" tags = [:enzyme, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, StableRNGs
    rng = StableRNG(5347)
    pad = StridedDerivativeCases.padded
    A, x, y = pad(randn(rng, 5, 3)), pad(randn(rng, 3)), pad(randn(rng, 5))
    dx = ntuple(_ -> pad(randn(rng, 3)), 2)
    dy = ntuple(_ -> pad(randn(rng, 5)), 2)
    ref = A*x - 0.5y
    directions = map((v,w) -> A*v - 0.5w, dx, dy)
    product!(a,v,w) = (InnerBLAS.gemv!('N', 1.0, a, v, -0.5, w); nothing)
    autodiff(Forward, Const(product!), Const, Const(A), BatchDuplicated(x, dx), BatchDuplicated(y, dy))
    @test y ≈ ref
    @test all(map(≈, dy, directions))
    @test all(StridedDerivativeCases.intact, (A,x,y,dx...,dy...))

    # Reverse mode accumulates into the old x shadows and scales each output seed.
    seeds = map(copy, dy)
    xbar = map((v,g) -> v + A'*g, dx, seeds)
    autodiff(Reverse, Const(product!), Const, Const(A), BatchDuplicated(x, dx), BatchDuplicated(y, dy))
    @test all(map(≈, dx, xbar))
    @test all(map((v,g) -> v ≈ -0.5g, dy, seeds))
    @test all(StridedDerivativeCases.intact, (A,x,y,dx...,dy...))
end

@testitem "widened forward rules round the completed shadow" tags = [:enzyme, :ad] begin
    using EnzymeCore: EnzymeRules, Const, Duplicated
    const IB = InnerBLAS
    cfg = EnzymeRules.FwdConfig{true,true,1,false,false}()
    # The first tangent contribution exceeds the Float32 significand by one bit.
    a = Float32(2^24)
    p = Const(IB.Widened{Float64}(IB.Reference()))
    out = Duplicated(Float32[0], Float32[1])
    EnzymeRules.forward(cfg, Const(IB.axpy!), typeof(out), Duplicated(1f0,-1f0),
                        Duplicated([a],[a]), out, p)
    @test out.dval == Float32[1]
    M = fill(a, 1, 1)
    B = fill(1f0, 1, 1)
    for (f, flags) in ((IB.symm!, ('L','U')), (IB.gemmt!, ('U','N','N')),
                       (IB.gemv_batch!, ('N',)))
        C = Duplicated(zeros(Float32,1,1),ones(Float32,1,1))
        EnzymeRules.forward(cfg, Const(f), typeof(C), map(Const,flags)...,
                            Duplicated(1f0,-1f0), Duplicated(M,copy(M)), Const(B),
                            Const(1f0), C, p)
        @test only(C.dval) == 1f0
    end
end

@testitem "Enzyme strided SYMM with a constant triangle and two shadow directions" tags = [:enzyme, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    rng = StableRNG(20261201)
    pad = StridedDerivativeCases.padded
    A, B, C = pad(randn(rng, 3, 3)), pad(randn(rng, 4, 3)), pad(randn(rng, 4, 3))
    S = Matrix(Symmetric(A, :L))
    initial = map(copy, (A, B, C))
    dB, dC = ntuple(_ -> pad(randn(rng, 4, 3)), 2), ntuple(_ -> pad(randn(rng, 4, 3)), 2)
    directions = map((v,w) -> 0.75v*S - 0.25w, dB, dC)
    product!(a,b,c) = (InnerBLAS.symm!('R', 'L', 0.75, a, b, -0.25, c); nothing)
    autodiff(Forward, Const(product!), Const, Const(A), BatchDuplicated(B, dB), BatchDuplicated(C, dC))
    @test C ≈ 0.75B*S - 0.25initial[3]
    @test all(map(≈, dC, directions))
    copyto!(C, initial[3])
    seeds = map(copy, dC)
    bars = map((v,g) -> v + 0.75g*S', dB, seeds)
    autodiff(Reverse, Const(product!), Const, Const(A), BatchDuplicated(B, dB), BatchDuplicated(C, dC))
    @test all(map(≈, dB, bars))
    @test all(map((v,g) -> v ≈ -0.25g, dC, seeds))
    @test A == initial[1] && B == initial[2]
    @test all(StridedDerivativeCases.intact, (A,B,C,dB...,dC...))
end

@testitem "Enzyme strided POTRS with a constant factor and two shadow directions" tags = [:enzyme_factorizations, :ad] setup = [StridedDerivativeCases] begin
    using Enzyme, LinearAlgebra, StableRNGs
    rng = StableRNG(20261202)
    pad = StridedDerivativeCases.padded
    U = triu(randn(rng, 4, 4)) + 4I
    H = U'*U
    A, B = pad(Matrix(U)), pad(randn(rng, 4, 2))
    initial = copy(B)
    dB = ntuple(_ -> pad(randn(rng, 4, 2)), 2)
    directions = map(v -> H \ v, dB)
    solve!(a,b) = (InnerBLAS.potrs!('U', a, b); nothing)
    autodiff(Forward, Const(solve!), Const, Const(A), BatchDuplicated(B, dB))
    @test B ≈ H \ initial
    @test all(map(≈, dB, directions))
    copyto!(B, initial)
    bars = map(g -> H' \ g, dB)
    autodiff(Reverse, Const(solve!), Const, Const(A), BatchDuplicated(B, dB))
    @test all(map(≈, dB, bars))
    @test A == U
    @test all(StridedDerivativeCases.intact, (A,B,dB...))
end
