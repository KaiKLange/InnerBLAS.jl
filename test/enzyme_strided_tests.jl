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
