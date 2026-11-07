# The dual numbers of ForwardDiff through the reference kernels, by the
# package extension: the values against the
# value-only call, the partials against the derivative computed with
# LinearAlgebra from the values and the partials (`dA*B + A*dB`), two tags,
# one nested level, the solves of real duals, and the rejections.

@testsetup module ForwardDiffCases
using InnerBLAS, ForwardDiff, LinearAlgebra
using ForwardDiff: Dual, value, partials
export Dual, value, partials, TagA, TagB, dual_randn, vals, partial, dual_bound

struct TagA end
struct TagB end
# Vectors and matrices of duals with N partials.
dual_randn(rng, tag, ::Val{N}, dims...) where {N} =
    [Dual{tag}(randn(rng), ntuple(_ -> randn(rng), Val(N))...) for _ in CartesianIndices(dims)]
vals(A::AbstractArray) = value.(A)
vals(a::Dual) = value(a)
partial(A::AbstractArray, k) = map(a -> partials(a, k), A)
partial(a::Dual, k) = partials(a, k)
# The bound of a partial of a product: twice the depth of the value plus two,
# since each partial term is a product with one factor replaced by its
# partial, with the magnitudes `S` of the terms.
function dual_bound(S, D)
    return S .* (2D + 2) .* eps(Float64)
end
end

@testitem "ForwardDiff: values and partials through the reference kernels" tags = [:other] setup = [
    TestUtils, ForwardDiffCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1801)
    R = IB.Reference()
    for tag in (TagA, TagB), (m, n, k) in ((1, 1, 1), (3, 2, 4), (5, 7, 6), (8, 8, 20))
        N = 2
        A, x, y = dual_randn(rng, tag, Val(N), m, n), dual_randn(rng, tag, Val(N), n),
                  dual_randn(rng, tag, Val(N), m)
        # Scalars with a nonzero value and partials, and one with a zero
        # value and nonzero partials, which takes no quick path.
        for α in (Dual{tag}(0.75, 1.0, -0.5), Dual{tag}(0.0, 1.0, 2.0)),
            β in (Dual{tag}(-1.25, 0.5, 1.0), Dual{tag}(1.0, 1.0, 0.0))
            # dot: the value is the value-only dot, and each partial the
            # derivative of the sum of products.
            v, w = dual_randn(rng, tag, Val(N), n), dual_randn(rng, tag, Val(N), n)
            r = IB.dot(v, w)
            @test r isa Dual{tag,Float64,N}
            @test bits_equal(value(r), IB.dot(vals(v), vals(w), R))
            for p in 1:N
                exact = dot(partial(v, p), vals(w)) + dot(vals(v), partial(w, p))
                S = dot(abs.(partial(v, p)), abs.(vals(w))) + dot(abs.(vals(v)), abs.(partial(w, p)))
                @test abs(partials(r, p) - exact) <= dual_bound(S, n)
            end
            # axpy! and gemv!: the values against the value-only call, as
            # numbers where a zero-valued scalar makes zero signs differ.
            r = IB.axpy!(α, v, copy(w))
            ref = IB.axpy!(value(α), vals(v), vals(w), R)
            @test iszero(value(α)) ? vals(r) == ref : bits_equal(vals(r), ref)
            for p in 1:N
                exact = partial(α, p) .* vals(v) .+ value(α) .* partial(v, p) .+ partial(w, p)
                S = abs(partial(α, p)) .* abs.(vals(v)) .+ abs(value(α)) .* abs.(partial(v, p)) .+
                    abs.(partial(w, p))
                @test all(abs.(partial(r, p) .- exact) .<= dual_bound(S, 1))
            end
            for trans in ('N', 'T', 'C')
                Aop = trans == 'N' ? A : permutedims(A)
                r = IB.gemv!(trans, α, Aop, x, β, copy(y))
                ref = IB.gemv!(trans, value(α), vals(Aop), vals(x), value(β), vals(y), R)
                @test iszero(value(α)) && iszero(value(β)) ? vals(r) == ref :
                      bits_equal(vals(r), ref)
                for p in 1:N
                    Av, Ap = vals(A), partial(A, p)
                    exact = partial(α, p) .* (Av * vals(x)) .+
                            value(α) .* (Ap * vals(x) .+ Av * partial(x, p)) .+
                            partial(β, p) .* vals(y) .+ value(β) .* partial(y, p)
                    S = abs(partial(α, p)) .* (abs.(Av) * abs.(vals(x))) .+
                        abs(value(α)) .* (abs.(Ap) * abs.(vals(x)) .+ abs.(Av) * abs.(partial(x, p))) .+
                        abs(partial(β, p)) .* abs.(vals(y)) .+ abs(value(β)) .* abs.(partial(y, p))
                    @test all(abs.(partial(r, p) .- exact) .<= dual_bound(S, n + 1))
                end
            end
            # gemm!: C = α Bᵀ B + β C.
            B = dual_randn(rng, tag, Val(N), k, m)
            C = dual_randn(rng, tag, Val(N), m, m)
            r = IB.gemm!('T', 'N', α, B, B, β, copy(C))
            ref = IB.gemm!('T', 'N', value(α), vals(B), vals(B), value(β), vals(C), R)
            @test iszero(value(α)) && iszero(value(β)) ? vals(r) == ref : bits_equal(vals(r), ref)
            for p in 1:N
                Bv, Bp = vals(B), partial(B, p)
                prod = transpose(Bv) * Bv
                exact = partial(α, p) .* prod .+
                        value(α) .* (transpose(Bp) * Bv .+ transpose(Bv) * Bp) .+
                        partial(β, p) .* vals(C) .+ value(β) .* partial(C, p)
                S = abs(partial(α, p)) .* (transpose(abs.(Bv)) * abs.(Bv)) .+
                    abs(value(α)) .* (transpose(abs.(Bp)) * abs.(Bv) .+ transpose(abs.(Bv)) * abs.(Bp)) .+
                    abs(partial(β, p)) .* abs.(vals(C)) .+ abs(value(β)) .* abs.(partial(C, p))
                @test all(abs.(partial(r, p) .- exact) .<= dual_bound(S, k + 1))
            end
            # An exactly zero β does not read the output.
            z = Dual{tag}(0.0, 0.0, 0.0)
            r = IB.gemv!('N', α, A, x, z, fill(Dual{tag}(NaN, NaN, NaN), m))
            @test all(isfinite, vals(r)) && all(p -> all(isfinite, partial(r, p)), 1:N)
        end
    end
end

@testitem "ForwardDiff: nested duals, solves and rejections" tags = [:other] setup = [TestUtils, ForwardDiffCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(1802)
    R = IB.Reference()
    # The exact tests read every field, recursively.
    z = Dual{TagA}(0.0, 0.0)
    @test IB.exact_zero(z) && !IB.exact_zero(Dual{TagA}(0.0, 1.0))
    @test IB.exact_one(Dual{TagA}(1.0, 0.0)) && !IB.exact_one(Dual{TagA}(1.0, 1.0))
    nested = Dual{TagB}(z, Dual{TagA}(0.0, 1.0))
    @test !IB.exact_zero(nested) && IB.exact_zero(Dual{TagB}(z, z))
    @test IB.exact_one(Dual{TagB}(Dual{TagA}(1.0, 0.0), z))
    # One nested level: the inner partials propagate through the outer ones.
    n = 5
    inner(v, t) = Dual{TagA}(v, t)
    x = [Dual{TagB}(inner(randn(rng), randn(rng)), inner(randn(rng), randn(rng))) for _ in 1:n]
    y = [Dual{TagB}(inner(randn(rng), randn(rng)), inner(randn(rng), randn(rng))) for _ in 1:n]
    r = IB.dot(x, y)
    @test r isa Dual{TagB,Dual{TagA,Float64,1},1}
    @test bits_equal(value(value(r)), IB.dot(value.(value.(x)), value.(value.(y)), R))
    # The outer partial of the inner value: d/dB of Σ x y.
    xo, yo = partials.(x, 1), partials.(y, 1)
    exact = dot(value.(xo), value.(value.(y))) + dot(value.(value.(x)), value.(yo))
    @test abs(value(partials(r, 1)) - exact) <= 1e-12 * (dot(abs.(value.(xo)), abs.(value.(value.(y)))) +
                                                         dot(abs.(value.(value.(x))), abs.(value.(yo))))
    # A scalar of the inner tag keeps its partials in the nested compute
    # type; a scalar of another tag, or the nested scalar with inner arrays,
    # is rejected before any write.
    xi = [inner(randn(rng), randn(rng)) for _ in 1:n]
    yi = copy(xi)
    r = IB.axpy!(inner(2.0, 1.0), x, copy(y))
    @test r isa Vector{Dual{TagB,Dual{TagA,Float64,1},1}}
    @test_throws ArgumentError IB.axpy!(Dual{TagB}(2.0, 1.0), xi, yi)
    @test bits_equal(yi, xi)
    @test_throws ArgumentError IB.axpy!(x[1], xi, yi)
    @test bits_equal(yi, xi)
    # The fused arithmetic of Float16 components is the correctly rounded
    # fma of the package, inside a dual as well: the triple of the
    # arithmetic item, whose double rounding gives 30752.
    let a = Float16(244), b = Float16(126), c = reinterpret(Float16, 0x9138)
        z = zero(Float16)
        da, db, dc = Dual{TagA}(a, z), Dual{TagA}(b, z), Dual{TagA}(c, z)
        @test value(only(IB.axpy!(da, [db], [dc]))) === Float16(30736)
        @test value(IB.fma(da, db, dc)) === Float16(30736)
        @test value(IB.dot([da], [db])) === Float16(244 * 126)
        # Mixed arguments promote first.
        @test IB.fma(da, b, c) === IB.fma(da, db, dc)
        # The partials: fma(a, ∂b, fma(∂a, b, ∂c)) of the components.
        d1, d2, d3 = Dual{TagA}(1.5, 2.0), Dual{TagA}(2.5, 3.0), Dual{TagA}(0.5, 4.0)
        @test partials(IB.fma(d1, d2, d3), 1) === fma(1.5, 3.0, fma(2.0, 2.5, 4.0))
        nested = Dual{TagB}(d1, d2)
        @test value(IB.fma(nested, nested, nested)) === IB.fma(d1, d1, d1)
    end
    # A scalar whose components are narrower than those of the arrays keeps
    # its partials in the conversion; another partial count or tag loses
    # them.
    let a = Dual{TagA}(2.0f0, 1.0f0), x64 = [Dual{TagA}(3.0, 4.0)], y64 = [Dual{TagA}(5.0, 6.0)]
        @test !IB.drops_components(typeof(a), Dual{TagA,Float64,1})
        @test bits_equal(IB.axpy!(a, x64, copy(y64)),
                         IB.axpy!(convert(Dual{TagA,Float64,1}, a), x64, copy(y64)))
        @test IB.drops_components(Dual{TagA,Float64,2}, Dual{TagA,Float64,1})
        @test IB.drops_components(Dual{TagB,Float64,1}, Dual{TagA,Float64,1})
        y1 = copy(y64)
        @test_throws ArgumentError IB.axpy!(Dual{TagA}(2.0, 1.0, 1.0), x64, y1)
        @test bits_equal(y1, y64)
        # Nested: the same tag over narrower components keeps the partials.
        @test !IB.drops_components(Dual{TagB,Dual{TagA,Float32,1},1}, Dual{TagB,Dual{TagA,Float64,1},1})
        @test IB.drops_components(Dual{TagB,Dual{TagA,Float64,1},1}, Dual{TagA,Float64,1})
    end
    # A dual scalar with primal arrays is rejected before any write.
    v, w = randn(rng, 4), randn(rng, 4)
    w1 = copy(w)
    @test_throws ArgumentError IB.axpy!(Dual{TagA}(1.0, 1.0), v, w1)
    @test bits_equal(w1, w)
    @test_throws ArgumentError IB.scal!(Dual{TagA}(1.0, 1.0), w1)
    @test bits_equal(w1, w)
    # The solves of real duals: the partials of X solve A dX = dB - dA X.
    for (uplo, Tri) in (('U', UpperTriangular), ('L', LowerTriangular)), m in (1, 4, 9)
        A = Matrix(Tri(dual_randn(rng, TagA, Val(1), m, m) .+ Dual{TagA}(m, 0.0) .* I(m)))
        b = dual_randn(rng, TagA, Val(1), m)
        xs = IB.trsv!(uplo, 'N', 'N', A, copy(b))
        Av, Ap, bv, bp = vals(A), partial(A, 1), vals(b), partial(b, 1)
        @test bits_equal(vals(xs), IB.trsv!(uplo, 'N', 'N', Av, copy(bv), R))
        dX = Tri(Av) \ (bp .- Ap * vals(xs))
        @test partial(xs, 1) ≈ dX rtol = 1e-9 * cond(Av)
        B = dual_randn(rng, TagA, Val(1), m, 3)
        Xs = IB.trsm!('L', uplo, 'N', 'N', Dual{TagA}(1.0, 0.0), A, copy(B))
        @test bits_equal(vals(Xs), IB.trsm!('L', uplo, 'N', 'N', 1.0, Av, vals(B), R))
        dXs = Tri(Av) \ (partial(B, 1) .- Ap * vals(Xs))
        @test partial(Xs, 1) ≈ dXs rtol = 1e-9 * cond(Av)
    end
    # Complex duals, nrm2 and rotg stay rejected; so do the vectorized
    # algorithms. Widening a Float64 dual by Float64 is the identity policy.
    Ac = Complex.(dual_randn(rng, TagA, Val(1), 2, 2), dual_randn(rng, TagA, Val(1), 2, 2))
    bc = Complex.(dual_randn(rng, TagA, Val(1), 2), dual_randn(rng, TagA, Val(1), 2))
    @test_throws ArgumentError IB.trsv!('U', 'N', 'N', Ac, bc)
    @test_throws ArgumentError IB.nrm2(dual_randn(rng, TagA, Val(1), 3))
    @test_throws ArgumentError IB.rotg(Dual{TagA}(3.0, 1.0), Dual{TagA}(4.0, 1.0))
    d = dual_randn(rng, TagA, Val(1), 8)
    @test_throws ArgumentError IB.dot(d, d, IB.Vectorized{8,2}())
    @test IB.dot(d, d, IB.Widened{Float64}(IB.Reference())) === IB.dot(d, d)
    @test IB.default_algorithm(IB.dotc, d, d) === R
end

@testitem "ForwardDiff: factorizations, inverses and solves" tags = [:other] setup = [TestUtils, ForwardDiffCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(1803)
    R = IB.Reference()
    B5 = IB.Blocked(5, R, R)
    B5p = IB.Blocked(5, R, R, R)
    # The values are those of the call on the values with the same algorithm,
    # bit for bit, and the partials satisfy the derivative of the defining
    # identity, to a tolerance of the order and the precision, since the
    # fixtures are well conditioned.
    small(res, S, n) = maximum(abs, res; init=0.0) <= 32 * n * eps(Float64) * maximum(S; init=0.0)
    for n in [1:6; 17; 40]
        tol_ok(res, S) = small(res, S, n)
        X = randn(rng, n, n)
        M = X * X' / n + 2I
        dM = [randn(rng, n, n) for _ in 1:2]
        dM = [D + D' for D in dM]
        A = [Dual{TagA}(M[i, j], dM[1][i, j], dM[2][i, j]) for i in 1:n, j in 1:n]
        for uplo in ('L', 'U'), alg in (R, B5)
            F, info = IB.potrf!(uplo, copy(A), alg)
            Fv, infov = IB.potrf!(uplo, copy(M), alg)
            stored = [uplo == 'L' ? i >= j : i <= j for i in 1:n, j in 1:n]
            @test info == infov == 0 && bits_equal(vals(F)[stored], Fv[stored])
            tri = uplo == 'L' ? LowerTriangular : (P -> UpperTriangular(P)')
            L = Matrix(tri(vals(F)))
            for k in 1:2
                dL = Matrix(tri(partial(F, k)))
                res = dL * L' + L * dL' - dM[k]
                @test tol_ok(res, abs.(dL) * abs.(L') + abs.(L) * abs.(dL') + abs.(dM[k]))
            end
            # The inverse from the factor: dZ = -Z dM Z.
            Z, info = IB.potri!(uplo, copy(F), alg isa IB.Blocked ? B5p : R)
            Zv, _ = IB.potri!(uplo, copy(Fv), alg isa IB.Blocked ? B5p : R)
            @test info == 0 && bits_equal(vals(Z)[stored], Zv[stored])
            Zf = Matrix(Hermitian(vals(Z), Symbol(uplo)))
            for k in 1:2
                dZ = Matrix(Hermitian(partial(Z, k), Symbol(uplo)))
                @test tol_ok(dZ + Zf * dM[k] * Zf, abs.(dZ) + abs.(Zf) * abs.(dM[k]) * abs.(Zf))
            end
            # The solve: M dX = dB - dM X.
            Bd = dual_randn(rng, TagA, Val(2), n, 3)
            Xd = IB.potrs!(uplo, F, copy(Bd))
            @test bits_equal(vals(Xd), IB.potrs!(uplo, Fv, vals(Bd), R))
            for k in 1:2
                res = M * partial(Xd, k) - (partial(Bd, k) - dM[k] * vals(Xd))
                @test tol_ok(res, abs.(M) * abs.(partial(Xd, k)) + abs.(partial(Bd, k)) +
                                  abs.(dM[k]) * abs.(vals(Xd)))
            end
        end
        G = randn(rng, n, n) / n + 2I
        dG = [randn(rng, n, n) for _ in 1:2]
        Ad = [Dual{TagA}(G[i, j], dG[1][i, j], dG[2][i, j]) for i in 1:n, j in 1:n]
        for alg in (R, B5)
            F, ipiv, info = IB.getrf!(copy(Ad), zeros(Int, n), alg)
            Fv, ipivv, infov = IB.getrf!(copy(G), zeros(Int, n), alg)
            @test info == infov == 0 && ipiv == ipivv && bits_equal(vals(F), Fv)
            p = LinearAlgebra.ipiv2perm(ipiv, n)
            L, U = Matrix(UnitLowerTriangular(Fv)), Matrix(UpperTriangular(Fv))
            for k in 1:2
                dL, dU = tril(partial(F, k), -1), triu(partial(F, k))
                res = dL * U + L * dU - dG[k][p, :]
                @test tol_ok(res, abs.(dL) * abs.(U) + abs.(L) * abs.(dU) + abs.(dG[k][p, :]))
            end
            Bd = dual_randn(rng, TagA, Val(2), n, 3)
            for trans in ('N', 'T')
                Xd = IB.getrs!(trans, F, ipiv, copy(Bd))
                @test bits_equal(vals(Xd), IB.getrs!(trans, Fv, ipiv, vals(Bd), R))
                op(P) = trans == 'N' ? P : transpose(P)
                for k in 1:2
                    res = op(G) * partial(Xd, k) - (partial(Bd, k) - op(dG[k]) * vals(Xd))
                    @test tol_ok(res, abs.(op(G)) * abs.(partial(Xd, k)) + abs.(partial(Bd, k)) +
                                      abs.(op(dG[k])) * abs.(vals(Xd)))
                end
            end
        end
        # The inverse of a triangle: dX = -X dT X, with the strict triangle
        # alone for a unit diagonal.
        for uplo in ('U', 'L'), diag in ('N', 'U'), alg in (R, B5p)
            tri(P) = uplo == 'U' ? triu(P, diag == 'U' ? 1 : 0) : tril(P, diag == 'U' ? -1 : 0)
            Td = copy(Ad)
            Xd, info = IB.trtri!(uplo, diag, Td, alg)
            Xv, infov = IB.trtri!(uplo, diag, copy(G), alg)
            stored = tri(trues(n, n)) .== 1
            @test info == infov == 0 && bits_equal(vals(Xd)[stored], Xv[stored])
            Tv = tri(G) + (diag == 'U' ? I : 0I)
            Xf = tri(Xv) + (diag == 'U' ? I : 0I)
            for k in 1:2
                dX, dT = tri(partial(Xd, k)), tri(dG[k])
                @test tol_ok(dX + Xf * dT * Xf, abs.(dX) + abs.(Xf) * abs.(dT) * abs.(Xf))
            end
        end
    end
    # Duals over Float16 values: the values of the Float16 call.
    M16 = Float16.([4 1 0; 1 3 1; 0 1 2])
    A16 = [Dual{TagA}(M16[i, j], Float16(i == j)) for i in 1:3, j in 1:3]
    @test bits_equal(tril(vals(first(IB.potrf!('L', copy(A16))))), tril(first(IB.potrf!('L', copy(M16)))))
    # One nested level: the branches read the innermost value.
    An = [Dual{TagB}(Dual{TagA}(M16[i, j], 1.0), Dual{TagA}(0.5, 0.0)) for i in 1:3, j in 1:3]
    Fn, info = IB.potrf!('L', copy(An))
    @test info == 0 && bits_equal(tril(vals(vals(Fn))), tril(first(IB.potrf!('L', Float64.(M16)))))
end

@testitem "ForwardDiff: the branches of the factorizations read the value, and allocation" tags = [:other, :allocation] setup = [
    TestUtils, ForwardDiffCases,
] begin
    using LinearAlgebra
    const IB = InnerBLAS
    d(v, p) = Dual{TagA}(v, p)
    # Equal keys whose partials order them the other way: the first index,
    # as for the values, while the comparison of ForwardDiff orders the
    # second first.
    x = [d(1.0, 0.0), d(1.0, 5.0)]
    @test x[2] > x[1]
    @test IB.iamax(x) == 1 == IB.iamax(vals(x))
    A = [d(1.0, 0.0) d(2.0, 0.0); d(1.0, 5.0) d(3.0, 0.0)]
    @test IB.getrf!(copy(A), zeros(Int, 2))[2] == [1, 2] == IB.getrf!(vals(A), zeros(Int, 2))[2]
    # A pivot whose value is zero, with a positive partial, fails as the value
    # does, before its square root; a zero value on the diagonal of a
    # triangle is singular, whatever its partial.
    Z = [d(0.0, 1.0) d(0.0, 0.0); d(0.0, 0.0) d(1.0, 0.0)]
    @test d(0.0, 1.0) > 0 && !IB.exact_zero(d(0.0, 1.0))
    for uplo in ('L', 'U')
        @test IB.potrf!(uplo, copy(Z))[2] == 1 == IB.potrf!(uplo, vals(Z))[2]
        @test IB.trtri!(uplo, 'N', copy(Z))[2] == 1 == IB.trtri!(uplo, 'N', vals(Z))[2]
        @test IB.potri!(uplo, copy(Z))[2] == 1
    end
    P = [d(1.0, 0.0) d(0.0, 0.0); d(0.0, 0.0) d(0.0, 1.0)]
    @test IB.getrf!(copy(P), zeros(Int, 2))[3] == 2 == IB.getrf!(vals(P), zeros(Int, 2))[3]
    # QR, complex duals and vectorized or widened inner algorithms are
    # rejected before any write.
    G = [d(2.0, 1.0) d(1.0, 0.0); d(1.0, 0.0) d(3.0, 1.0)]
    W = copy(G)
    @test_throws ArgumentError IB.geqrf!(W, zeros(eltype(G), 2))
    @test bits_equal(W, G)
    Gc = Complex.(G, G)
    Wc = copy(Gc)
    @test_throws ArgumentError IB.potrf!('L', Wc)
    @test_throws ArgumentError IB.getrf!(Wc, zeros(Int, 2))
    @test bits_equal(Wc, Gc)
    for alg in (IB.Blocked(4, IB.Unpacked{8,1,6,1}(), IB.Reference()),
                IB.Blocked(4, IB.Widened{Float64}(IB.Reference()), IB.Reference()))
        W = copy(G)
        @test_throws ArgumentError IB.potrf!('L', W, alg)
        @test_throws ArgumentError IB.getrf!(W, zeros(Int, 2), alg)
        @test bits_equal(W, G)
    end
    # The kernels allocate nothing for duals of Float64.
    M, V = Matrix{Dual{TagA,Float64,2}}, Vector{Int}
    @test isempty(allocations(IB.potrf!, Char, M))
    @test isempty(allocations(IB.getrf!, M, V))
    @test isempty(allocations(IB.trtri!, Char, Char, M))
    @test isempty(allocations(IB.potri!, Char, M))
    @test isempty(allocations(IB.potrs!, Char, M, M))
    @test isempty(allocations(IB.getrs!, Char, M, V, M))
end
