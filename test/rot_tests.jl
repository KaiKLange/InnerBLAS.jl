# Tests of `rot!` with the Reference and the default algorithm, and of `rotg`.
# `rot!` is a product check with k = 2 (plan, section 3.1); `rotg` is checked
# through the identities of its outputs and its conventions (plan, kernel-
# specific checks).

@testsetup module RotScalars
# The rotations: real and complex `s` for complex types, `c` of both signs.
rotations(::Type{T}) where {T<:Real} = ((T(0.6), T(0.8)), (T(-0.28), T(0.96)))
function rotations(::Type{T}) where {T<:Complex}
    R = real(T)
    return ((R(0.6), R(0.8)), (R(-0.28), R(0.96)), (R(0.6), T(0.48 - 0.64im)),
            (R(0.8), T(-0.36 + 0.48im)))
end
export rotations
end

@testitem "rot!: accuracy" setup = [TestUtils, RotScalars] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(110)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        dflt = IB.default_algorithm(IB.rot!, zeros(T, 1), zeros(T, 1))
        W, U = typeof(dflt).parameters
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 500)],
            (c, s) in rotations(T)
            x0 = randn(rng, T, n)
            y0 = randn(rng, T, n)
            cr, sr = to_reference(c), to_reference(s)
            xr, yr = to_reference(x0), to_reference(y0)
            ex, ey = IB.rot!(copy(xr), copy(yr), cr, sr)
            Sx = abs(cr) .* abs.(xr) .+ abs(sr) .* abs.(yr)
            Sy = abs(cr) .* abs.(yr) .+ abs(sr) .* abs.(xr)
            K = complex_factor(T, c, s)
            for alg in (IB.Reference(), dflt)
                x, y = IB.rot!(copy(x0), copy(y0), c, s, alg)
                D = IB.rounding_depth(IB.rot!, alg, T, n)
                μ = IB.underflow_weight(IB.rot!, alg, T, c, s, n)
                @test record!(worst, (T, typeof(s)),
                              error_ratio(x, ex, product_bound(Sx, D, K, μ, T))) <= 1
                @test record!(worst, (T, typeof(s)),
                              error_ratio(y, ey, product_bound(Sy, D, K, μ, T))) <= 1
            end
            # The library computes each output as a sum of two products, k = 2.
            xb, yb = copy(x0), copy(y0)
            BLAS.rot!(n, xb, 1, yb, 1, real(T)(c), s)
            x, y = IB.rot!(copy(x0), copy(y0), c, s)
            D = IB.rounding_depth(IB.rot!, dflt, T, n)
            @test record!(worst, (T, typeof(s), :BLAS),
                          error_ratio(x, to_reference(xb), library_bound(Sx, D, 2, T))) <= 1
            @test record!(worst, (T, typeof(s), :BLAS),
                          error_ratio(y, to_reference(yb), library_bound(Sy, D, 2, T))) <= 1
        end
    end
    report(worst, "rot!")
end

@testitem "rot!: evaluation, layouts and exceptional values" setup = [TestUtils,
                                                                      RotScalars] begin
    using Random
    const IB = InnerBLAS
    rng = Xoshiro(111)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (c, s) in rotations(T)
        x0 = randn(rng, T, 37)
        y0 = randn(rng, T, 37)
        x, y = IB.rot!(copy(x0), copy(y0), c, s, IB.Reference())
        @test bits_equal(x, IB.fma_axpy.(s, y0, IB.scale.(c, x0)))
        @test bits_equal(y, IB.fma_axpy.(-conj(s), x0, IB.scale.(c, y0)))
        for alg in (IB.Reference(), IB.default_algorithm(IB.rot!, x0, y0))
            for ((_, xv), (_, yv)) in zip(vector_variants(x0), reverse(vector_variants(y0)))
                IB.rot!(xv, yv, c, s, alg)
                @test bits_equal(collect(xv), x; nan_bits=false)
                @test bits_equal(collect(yv), y; nan_bits=false)
            end
        end
        # No quick path: c = 1 and s = 0 still propagate NaN and Inf.
        xe = copy(x0)
        ye = copy(y0)
        ye[3] = nan_value(T)
        xe[5] = T(Inf)
        for alg in (IB.Reference(), IB.Vectorized{4,1}())
            xn, yn = IB.rot!(copy(xe), copy(ye), one(real(T)), zero(real(T)), alg)
            @test isnan(real(xn[3])) && isinf(real(xn[5]))
            @test isnan(real(yn[5]))
        end
        # Inf and NaN entries propagate as in the reference kernel in higher
        # precision and as in the plain expressions.
        for alg in (IB.Reference(), IB.Vectorized{4,2}())
            for xs in [[x0[1:7]]; exceptional_copies(x0[1:7])],
                ys in [[y0[1:7]]; exceptional_copies(y0[1:7])]
                xc, yc = IB.rot!(copy(xs), copy(ys), c, s, alg)
                xr, yr = to_reference(xs), to_reference(ys)
                cr, sr = to_reference(c), to_reference(s)
                exr, eyr = IB.rot!(copy(xr), copy(yr), cr, sr)
                @test classes_match(xc, exr) && classes_match(yc, eyr)
                @test classes_match(xc, cr .* xr .+ sr .* yr)
                @test classes_match(yc, cr .* yr .- conj(sr) .* xr)
            end
        end
    end
    # Mixed element types take the generic path.
    x = Float32[1, 2]
    y = [3.0, 4.0]
    IB.rot!(x, y, 0.6, 0.8)
    @test x ≈ Float32.([0.6 * 1 + 0.8 * 3, 0.6 * 2 + 0.8 * 4])
    @test y ≈ [0.6 * 3 - 0.8 * 1, 0.6 * 4 - 0.8 * 2]
end

@testitem "rot!: errors, allocation and concurrent calls" setup = [TestUtils] begin
    using Random
    const IB = InnerBLAS
    x = randn(4)
    @test_throws DimensionMismatch IB.rot!(x, randn(3), 0.6, 0.8)
    @test_throws ArgumentError IB.rot!(x, randn(4), 0.6im, 0.8)
    @test_throws ArgumentError IB.rot!(x, randn(4), 0.6, 0.8im)
    @test_throws ArgumentError IB.rot!(complex.(x), randn(4), 0.6, 0.8)
    @test_throws ArgumentError IB.rot!(x, complex.(x), 0.6, 0.8)
    # The error names the real argument.
    for (u, v, name) in ((x, complex.(x), "x"), (complex.(x), x, "y"))
        err = try
            IB.rot!(u, v, 0.6, 0.8)
        catch e
            e
        end
        @test occursin("but $name has the real element type", err.msg)
    end
    v = view(randn(4), Base.IdentityUnitRange(2:3))
    @test_throws ArgumentError IB.rot!(v, v, 0.6, 0.8)
    @test_throws ArgumentError IB.rot!(Float32.(x), randn(4), 0.6, 0.8,
                                       IB.Vectorized{2,1}())
    # A complex c with a zero imaginary part is accepted.
    y = randn(4)
    @test IB.rot!(copy(x), copy(y), 0.6 + 0im, 0.8) == IB.rot!(copy(x), copy(y), 0.6, 0.8)
    @test IB.rot!(Float64[], Float64[], 0.6, 0.8) == (Float64[], Float64[])
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        V = Vector{T}
        S = typeof(view(zeros(T, 4), 1:2:3))
        R = real(T)
        @test isempty(allocations(IB.rot!, V, V, R, R))
        @test isempty(allocations(IB.rot!, V, V, R, T))
        @test isempty(allocations(IB.rot!, S, V, R, T))
        @test isempty(allocations(IB.rot!, V, V, R, R, IB.Reference))
    end
    x0 = randn(Xoshiro(112), 300)
    y0 = randn(Xoshiro(113), 300)
    function call(out)
        copyto!(out[1], x0)
        copyto!(out[2], y0)
        IB.rot!(out[1], out[2], 0.6, -0.8)
        return vcat(out[1], out[2])
    end
    @test concurrent_results_match(call, () -> (zeros(300), zeros(300)), (x0, y0))
    alg = IB.Vectorized{8,2}()
    @test IB.rounding_depth(IB.rot!, alg, Float64, 0) == 0
    @test IB.rounding_depth(IB.rot!, alg, Float64, 3) == 2
    @test IB.rounding_depth(IB.rot!, alg, ComplexF64, 3) == 3
    @test IB.underflow_weight(IB.rot!, alg, Float32, 0.6, 0.8, 5) == 2
    @test IB.underflow_weight(IB.rot!, alg, ComplexF32, 0.6, 0.8, 5) >= 2 * sqrt(big(2))
    @test IB.underflow_weight(IB.rot!, alg, ComplexF32, 0.6, 0.8im, 5) >= 3 * sqrt(big(2))
    @test IB.default_algorithm(IB.rot!, zeros(4), zeros(4)) === IB.Vectorized{8,2}()
    @test IB.default_algorithm(IB.rot!, zeros(ComplexF64, 4), zeros(ComplexF64, 4)) ===
          IB.Vectorized{4,2}()
    @test IB.default_algorithm(IB.rot!, zeros(4), zeros(Float32, 4)) === IB.Reference()
end

@testsetup module RotgChecks
using InnerBLAS
export rotg_errors

"""
    rotg_errors(a, b, c, s, r) -> (identity, residual)

For inputs `a`, `b` and outputs `c`, `s`, `r` of `rotg`, in higher precision:
`|c² + |s|² - 1| / u` and `max(|c a + s b - r|, |-conj(s) a + c b|) / (u (|a| + |b|))`,
where `u` is the unit roundoff of the inputs' real type.
"""
function rotg_errors(a, b, c, s, r)
    u = big(eps(real(typeof(a)))) / 2
    a, b, c, s, r = big(a), big(b), big(c), big(s), big(r)
    identity = abs(c^2 + abs2(s) - 1) / u
    residual = max(abs(c * a + s * b - r), abs(-conj(s) * a + c * b)) /
               (u * (abs(a) + abs(b)))
    return (Float64(identity), Float64(residual))
end
end

@testitem "rotg: identities, conventions and extreme magnitudes" setup = [TestUtils,
                                                                          RotgChecks] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(114)
    worst = WorstRatios()
    # Bounds in units of u: the real outputs each have at most 5 roundings
    # relative to the exact values and the complex outputs at most about 16,
    # so the identity holds within 2 D + 1 units and the residual within a
    # few more.
    limit(T) = T <: Complex ? (40, 40) : (12, 12)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        scales = R[1, 2.0^-20, 2.0^20, floatmax(R) / 8, floatmin(R) * 8, sqrt(floatmin(R)),
                   sqrt(floatmax(R))]
        # Components of magnitude between the scale and twice it, of random
        # sign, so that no input is subnormal.
        draw(scale) = T <: Complex ? complex(part(scale), part(scale)) : part(scale)
        part(scale) = rand(rng, (-1, 1)) * scale * (1 + rand(rng, R))
        for _ in 1:50, sa in scales, sb in scales
            a = draw(sa)
            b = draw(sb)
            c, s, r = IB.rotg(a, b)
            @test c isa R && s isa T && r isa T
            @test isfinite(c) && isfinite(s) && isfinite(r)
            identity, residual = rotg_errors(a, b, c, s, r)
            li, lr = limit(T)
            @test record!(worst, (T, :identity), identity / li) <= 1
            @test record!(worst, (T, :residual), residual / lr) <= 1
        end
    end
    report(worst, "rotg")
    for R in (Float32, Float64)
        # Subnormal inputs: r is subnormal, and c and s, computed from the
        # scaled inputs, still satisfy the identity; drotg gives c = s = 1
        # for a = b = η.
        η = nextfloat(zero(R))
        for _ in 1:200
            a = rand(rng, (-1, 1)) * η * rand(rng, 1:2^20)
            b = rand(rng, (-1, 1)) * η * rand(rng, 0:2^20)
            c, s, r = IB.rotg(a, b)
            @test abs(big(c)^2 + big(s)^2 - 1) <= 12 * eps(R) / 2
        end
        c, s, r = IB.rotg(η, η)
        @test c === s && abs(c - sqrt(big(0.5))) <= 2 * eps(R) && r === η
        # Normal inputs give the bits of the form of drotg, c = a/r, s = b/r.
        for _ in 1:200
            a, b = randn(rng, R), randn(rng, R) * R(2)^rand(rng, -20:20)
            c, s, r = IB.rotg(a, b)
            @test (c, s) === (a / r, b / r)
        end
        # Real conventions.
        @test IB.rotg(R(3), R(4)) === (R(0.6), R(0.8), R(5))
        @test IB.rotg(R(-3), R(4)) === (R(-0.6), R(0.8), R(5))
        @test IB.rotg(R(4), R(-3)) === (R(0.8), R(-0.6), R(5))
        @test IB.rotg(R(-4), R(3)) === (R(0.8), R(-0.6), R(-5))
        @test IB.rotg(R(2), R(-2))[3] < 0
        @test IB.rotg(R(2), zero(R)) === (one(R), zero(R), R(2))
        @test IB.rotg(zero(R), R(-2)) === (zero(R), one(R), R(-2))
        @test IB.rotg(zero(R), zero(R)) === (one(R), zero(R), zero(R))
        # Complex conventions: r = |b| for a = 0, and c > 0 with r = a/c.
        C = Complex{R}
        @test IB.rotg(zero(C), C(3, -4)) === (zero(R), C(0.6, 0.8), C(5))
        @test IB.rotg(zero(C), C(0, -2)) === (zero(R), C(0, 1), C(2))
        @test IB.rotg(C(2, 1), zero(C)) === (one(R), zero(C), C(2, 1))
        c, s, r = IB.rotg(C(-3, 0), C(4, 0))
        @test c > 0 && real(r) < 0
        # NaN.
        @test all(isnan, IB.rotg(R(NaN), one(R)))
        @test all(isnan, IB.rotg(one(R), R(NaN)))
        @test isequal(IB.rotg(R(NaN), zero(R)), (one(R), zero(R), R(NaN)))
        @test all(isnan, IB.rotg(C(NaN, 1), C(1, 2))[2:3])
    end
    # Promotion to a floating-point type.
    @test IB.rotg(3, 4) === (0.6, 0.8, 5.0)
    @test IB.rotg(3.0f0, 4) === (0.6f0, 0.8f0, 5.0f0)
    @test IB.rotg(3, 4im) isa Tuple{Float64,ComplexF64,ComplexF64}
    @test IB.rotg(big(3.0), big(4.0)) == (big(3) / 5, big(4) / 5, 5)
end

@testitem "rotg: each output within a relative bound of its exact value" setup = [
    TestUtils,
] begin
    using Random
    const IB = InnerBLAS
    assert_fp_environment()
    rng = Xoshiro(116)
    worst = WorstRatios()
    # The exact outputs in BigFloat: the forms of drotg for real inputs, with
    # r carrying the sign of the input of larger magnitude, and of zrotg for
    # complex inputs, with c = |f|/h, s = conj(g) f/(|f| h) and r = f h/|f|
    # for h = sqrt(|f|² + |g|²).
    function exact(a::Real, b::Real)
        a, b = big(a), big(b)
        iszero(b) && return (big(1), big(0), a)
        iszero(a) && return (big(0), big(1), b)
        r = (abs(a) > abs(b) ? sign(a) : sign(b)) * hypot(a, b)
        return (a / r, b / r, r)
    end
    function exact(f::Complex, g::Complex)
        f, g = big(f), big(g)
        iszero(g) && return (big(1), zero(g), f)
        iszero(f) && return (big(0), conj(g) / abs(g), complex(abs(g)))
        h = sqrt(abs2(f) + abs2(g))
        return (abs(f) / h, conj(g) * f / (abs(f) * h), f * h / abs(f))
    end
    # A relative error of each output, the modulus for a complex one, with an
    # allowance of a few units of the smallest subnormal for the outputs that
    # underflow. The real outputs have at most about 5 roundings and the
    # complex ones at most about 16.
    function ratio(computed, e, k, R)
        u = big(eps(R)) / 2
        η = big(nextfloat(zero(R)))
        return Float64(abs(big(computed) - e) / (k * u * abs(e) + 4η))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        k = T <: Complex ? 17 : 6
        rtmin = sqrt(floatmin(R))
        # Pairs whose ratio of magnitudes lies below rtmin and below u, both
        # ways, near the limits of the range, and subnormal ones.
        scales = R[1, 2.0^-20, 2.0^20, floatmax(R) / 8, floatmin(R) * 8, rtmin / 4,
                   4 * rtmin, sqrt(floatmax(R)), eps(R) / 8, nextfloat(zero(R)) * 2^10]
        part(scale) = rand(rng, (-1, 1)) * scale * (1 + rand(rng, R))
        draw(scale) = T <: Complex ? complex(part(scale), part(scale)) : part(scale)
        for _ in 1:20, sa in [scales; zero(R)], sb in scales
            a = iszero(sa) ? zero(T) : draw(sa)
            b = draw(sb)
            c, s, r = IB.rotg(a, b)
            ec, es, er = exact(a, b)
            @test record!(worst, (T, :c), ratio(c, ec, k, R)) <= 1
            @test record!(worst, (T, :s), ratio(s, es, k, R)) <= 1
            @test record!(worst, (T, :r), ratio(r, er, k, R)) <= 1
        end
    end
    report(worst, "rotg outputs")
end

@testitem "rotg: comparison with the library, errors and allocation" setup = [
    TestUtils, RotgChecks,
] begin
    using LinearAlgebra, Random
    const IB = InnerBLAS
    rng = Xoshiro(115)
    blas_rotg(a::Float64, b::Float64) = begin
        ra, rb, c, s = Ref(a), Ref(b), Ref(0.0), Ref(0.0)
        ccall((BLAS.@blasfunc(drotg_), BLAS.libblastrampoline), Cvoid,
              (Ref{Float64}, Ref{Float64}, Ref{Float64}, Ref{Float64}), ra, rb, c, s)
        (c[], s[], ra[])
    end
    blas_rotg(a::ComplexF64, b::ComplexF64) = begin
        ra, rb, c, s = Ref(a), Ref(b), Ref(0.0), Ref(0.0im)
        ccall((BLAS.@blasfunc(zrotg_), BLAS.libblastrampoline), Cvoid,
              (Ref{ComplexF64}, Ref{ComplexF64}, Ref{Float64}, Ref{ComplexF64}),
              ra, rb, c, s)
        (c[], s[], ra[])
    end
    for T in (Float64, ComplexF64), _ in 1:500
        a = randn(rng, T)
        b = randn(rng, T)
        c, s, r = IB.rotg(a, b)
        cb, sb, rb = blas_rotg(a, b)
        # Both are rotations with the same conventions, each within a few u.
        tol = 64 * eps(Float64)
        @test abs(c - cb) <= tol && abs(s - sb) <= tol && abs(r - rb) <= tol * abs(r)
    end
    @test_throws ArgumentError IB.rotg(1.0, 2.0, IB.Vectorized{2,1}())
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test isempty(allocations(IB.rotg, T, T))
    end
end
