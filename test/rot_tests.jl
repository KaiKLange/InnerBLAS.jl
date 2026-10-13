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
export rotg_errors, real_rotg_bounds, complex_rotg_unscaled_bounds, complex_rotg_bounds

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

"""
    real_rotg_bounds(a, b)

Absolute bounds for the real rotation outputs, identity and residual,
computed in BigFloat from the inputs. The scaled norm and its restored value
must remain finite. The derivation is in the theory, real rotation bounds.
"""
function real_rotg_bounds(a::R, b::R) where {R<:Union{Float16,Float32,Float64}}
    A, B = big(a), big(b)
    if iszero(a) || iszero(b)
        exact = iszero(b) ? (big(1), big(0), A) : (big(0), big(1), B)
        return (; exact, outputs=(big(0), big(0), big(0)), identity=big(0), residual=big(0))
    end
    u, eta = big(eps(R)) / 2, big(nextfloat(zero(R)))
    safmin = big(floatmin(R))
    magnitude = max(abs(A), abs(B))
    sigma = R === Float16 ? magnitude : clamp(magnitude, safmin, inv(safmin))
    p, q = A / sigma, B / sigma
    h = sqrt(p^2 + q^2)
    H = sigma * h
    r = (abs(A) > abs(B) ? sign(A) : sign(B)) * H
    c, s = A / r, B / r
    # Normwise error in the two rounded input divisions.
    e0 = u * h + eta / sqrt(big(2))
    low, high = h - e0, h + e0
    # q*q followed by fma(p,p,...), including absolute underflow errors.
    e2 = (2u + u^2) * high^2 + (1 + u / 2) * eta
    @assert low > 0 && low^2 > e2
    # Rationalize the square-root difference, then round the square root.
    es = e0 + e2 / (low + sqrt(low^2 - e2)) +
         u * sqrt(high^2 + e2) + eta / 2
    er = sigma * es + u * sigma * (h + es) + eta / 2
    @assert h > es && H > er && H + er < big(floatmax(R))
    if R === Float16 || sigma == safmin
        coefficient(z, exact) =
            (u * abs(z) + eta / 2 + abs(exact) * es +
             u * ((1 + u) * abs(z) + eta / 2)) / (h - es) + eta / 2
        ec, ess = coefficient(p, c), coefficient(q, s)
    else
        ec = (abs(c) * er + u * abs(A)) / (H - er) + eta / 2
        ess = (abs(s) * er + u * abs(B)) / (H - er) + eta / 2
    end
    identity = 2abs(c) * ec + ec^2 + 2abs(s) * ess + ess^2
    residual = max(abs(A) * ec + abs(B) * ess + er,
                   abs(A) * ess + abs(B) * ec)
    return (; exact=(c, s, r), outputs=(ec, ess, er), identity, residual)
end


"""
    complex_rotg_square_root_bounds(f, g)

Input-derived output and residual bounds for the complex square-root branch,
without scaling or with one common input scale. Return `nothing` outside
this certified range. Both formulas for s and their selection boundary are
covered by the theory's complex rotation bounds.
"""
function complex_rotg_square_root_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float16,Float32,Float64}}
    sf = floatmin(R)
    rtmin, rtmax = sqrt(sf), sqrt(inv(sf) / 4)
    f1, g1 = max(abs(real(f)), abs(imag(f))), max(abs(real(g)), abs(imag(g)))
    scaled = !(rtmin < f1 < rtmax && rtmin < g1 < rtmax)
    u, eta = big(eps(R)) / 2, big(nextfloat(zero(R)))
    magnitude = big(max(f1, g1))
    sigma = !scaled ? big(1) : R === Float16 ? magnitude :
            clamp(magnitude, big(sf), inv(big(sf)))
    if scaled
        # A lower bound on fl(f1/sigma) must exclude separate input scales.
        big(f1) / sigma * (1 - u) - eta / 2 >= big(rtmin) || return nothing
    end
    F, G = big(f) / sigma, big(g) / sigma
    ef = scaled ? u * abs(F) + eta / sqrt(big(2)) : big(0)
    eg = scaled ? u * abs(G) + eta / sqrt(big(2)) : big(0)
    A, B = abs2(F), abs2(G)
    H = A + B
    sq_error(x) = (2u + u^2) * x + (1 + u / 2) * eta
    ea = 2abs(F) * ef + ef^2 + sq_error((abs(F) + ef)^2)
    eb = 2abs(G) * eg + eg^2 + sq_error((abs(G) + eg)^2)
    eh = ea + eb + u * (H + ea + eb) + eta / 2
    # The computed comparison Ahat >= fl(Hhat*safmin) must select sqrt(Ahat/Hhat).
    A - ea >= (H + eh) * big(sf) * (1 + u) + eta / 2 || return nothing
    @assert H > eh
    Q = A / H
    eq = (ea + Q * eh + u * (A + ea)) / (H - eh) + eta / 2
    @assert Q > eq
    c = sqrt(Q)
    ec = eq / (c + sqrt(Q - eq)) + u * sqrt(Q + eq) + eta / 2
    @assert c > ec
    r = F / c
    er = (ef + abs(r) * ec + u * (abs(F) + ef)) / (c - ec) + eta / sqrt(big(2))
    D = sqrt(A * H)
    z = F / D
    s = conj(G) * z
    # Normwise complex multiply: one product and one FMA per component.
    product_error(ez) = abs(G) * ez + abs(z) * eg + eg * ez +
                        sqrt(big(2)) * (2u + u^2) * (abs(G) + eg) * (abs(z) + ez) +
                        (2 + u) * eta / sqrt(big(2))
    candidates = BigFloat[]
    threshold = big(2 * rtmax)
    if A + ea > big(rtmin) && H - eh < threshold
        ep = A * eh + H * ea + ea * eh + u * (A + ea) * (H + eh) + eta / 2
        @assert A * H > ep
        ed = ep / (D + sqrt(A * H - ep)) + u * sqrt(A * H + ep) + eta / 2
        @assert D > ed
        ez = (ef + abs(z) * ed + u * (abs(F) + ef)) / (D - ed) + eta / sqrt(big(2))
        push!(candidates, product_error(ez))
    end
    if A - ea <= big(rtmin) || H + eh >= threshold
        ez = (er + abs(z) * eh + u * (abs(r) + er)) / (H - eh) + eta / sqrt(big(2))
        push!(candidates, product_error(ez))
    end
    es = maximum(candidates)
    if scaled
        er = sigma * er + u * sigma * (abs(r) + er) + eta / sqrt(big(2))
        r *= sigma
    end
    abs(r) + er < big(floatmax(R)) || return nothing
    identity = 2abs(c) * ec + ec^2 + 2abs(s) * es + es^2
    residual = max(abs(big(f)) * ec + abs(big(g)) * es + er,
                   abs(big(f)) * es + abs(big(g)) * ec)
    return (; exact=(c, s, r), outputs=(ec, es, er), identity, residual)
end

# Restrict the general helper to the unscaled range for its branch tests.
function complex_rotg_unscaled_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float32,Float64}}
    rtmin, rtmax = sqrt(floatmin(R)), sqrt(inv(floatmin(R)) / 4)
    f1, g1 = max(abs(real(f)), abs(imag(f))), max(abs(real(g)), abs(imag(g)))
    rtmin < f1 < rtmax && rtmin < g1 < rtmax || return nothing
    return complex_rotg_square_root_bounds(f, g)
end


"""
    complex_rotg_bounds(f, g)

Use exact zero-input results or derived phase-normalization bounds when one
input is zero. Otherwise use the square-root range with at most one common input scale.
Return `nothing` for finite inputs outside these proved ranges.
"""
function complex_rotg_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float16,Float32,Float64}}
    isfinite(f) && isfinite(g) || return nothing
    F, G = big(f), big(g)
    if iszero(g)
        return (; exact=(big(1), zero(G), F), outputs=(big(0), big(0), big(0)),
                identity=big(0), residual=big(0))
    end
    if !iszero(f)
        return complex_rotg_square_root_bounds(f, g)
    end
    H = abs(G)
    exact = (big(0), conj(G) / H, complex(H))
    if iszero(real(g)) || iszero(imag(g))
        return (; exact, outputs=(big(0), big(0), big(0)), identity=big(0), residual=big(0))
    end
    sf = floatmin(R)
    magnitude = max(abs(real(g)), abs(imag(g)))
    scaled = !(sqrt(sf) < magnitude < sqrt(inv(sf) / 2))
    sigma = !scaled ? big(1) : R === Float16 ? big(magnitude) :
            clamp(big(magnitude), big(sf), inv(big(sf)))
    u, eta = big(eps(R)) / 2, big(nextfloat(zero(R)))
    h = H / sigma
    ex = scaled ? u * h + eta / sqrt(big(2)) : big(0)
    # Perturbing the scaled vector changes its squared norm before rounding.
    eh = 2h * ex + ex^2 + (2u + u^2) * (h + ex)^2 + (1 + u / 2) * eta
    @assert h^2 > eh
    ed = eh / (h + sqrt(h^2 - eh)) + u * sqrt(h^2 + eh) + eta / 2
    @assert h > ed
    es = (ex + ed + u * (h + ex)) / (h - ed) + eta / sqrt(big(2))
    er = scaled ? sigma * ed + u * sigma * (h + ed) + eta / 2 : ed
    H + er < big(floatmax(R)) || return nothing
    identity = 2es + es^2
    residual = H * es + er
    return (; exact, outputs=(big(0), es, er), identity, residual)
end

end

@testitem "rotg: identities, conventions and extreme magnitudes" setup = [TestUtils,
                                                                          RotgChecks] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(114)
    worst = WorstRatios()
    # Separate-scale and small-ratio complex branches retain empirical tolerances.
    # The other branches use bounds derived from the inputs.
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
            bounds = T <: Real ? real_rotg_bounds(a, b) : complex_rotg_bounds(a, b)
            if bounds !== nothing
                u = big(eps(R)) / 2
                li = bounds.identity / u
                lr = bounds.residual / (u * (abs(big(a)) + abs(big(b))))
            else
                li, lr = 40, 40
            end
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
            @test abs(big(c)^2 + big(s)^2 - 1) <= real_rotg_bounds(a, b).identity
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

@testitem "rotg: output accuracy across scaling branches" setup = [
    TestUtils, RotgChecks,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(116)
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
    # Complex cases outside the bound's certified range retain empirical
    # tolerances, including their subnormal allowance.
    function ratio(computed, e, k, R)
        u = big(eps(R)) / 2
        η = big(nextfloat(zero(R)))
        return Float64(abs(big(computed) - e) / (k * u * abs(e) + 4η))
    end
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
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
            bounds = T <: Real ? real_rotg_bounds(a, b) : complex_rotg_bounds(a, b)
            if bounds !== nothing
                for (name, computed, expected, bound) in
                    zip((:c, :s, :r), (c, s, r), (ec, es, er), bounds.outputs)
                    @test record!(worst, (T, name), error_ratio(computed, expected, bound)) <= 1
                end
            else
                @test record!(worst, (T, :c), ratio(c, ec, 17, R)) <= 1
                @test record!(worst, (T, :s), ratio(s, es, 17, R)) <= 1
                @test record!(worst, (T, :r), ratio(r, er, 17, R)) <= 1
            end
        end
    end
    # Exact zeros, the lower scaling boundary, and the upper clamp. Float16
    # always divides scaled inputs; the wider types also exercise a/r and b/r.
    for R in (Float16, Float32, Float64)
        eta, small = nextfloat(zero(R)), floatmin(R)
        large = inv(small)
        pairs = ((eta, eta), (eta, zero(R)), (zero(R), eta), (one(R), eta),
                 (prevfloat(small), small), (small, small), (nextfloat(small), small),
                 (R(3) * large, large / 2), (-large / 2, R(3) * large))
        for (a, b) in pairs
            bounds = real_rotg_bounds(a, b)
            for (value, expected, bound) in zip(IB.rotg(a, b), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
        end
    end
    report(worst, "rotg outputs")
end

@testitem "rotg: complex unscaled bound branches" setup = [TestUtils, RotgChecks] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for R in (Float32, Float64)
        # These exponents exercise each formula for s without input scaling.
        exponents = R === Float32 ? (-40, 0, 40) : (-300, 0, 300)
        for e in exponents, phase in (1, -1), reverse in (false, true)
            t = R(2)^e
            a, b = complex(t, phase * t / 2), complex(-t / 4, t)
            reverse && ((a, b) = (b, a))
            bounds = complex_rotg_unscaled_bounds(a, b)
            @test bounds !== nothing
            for (value, expected, bound) in zip(IB.rotg(a, b), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
        end
        rtmin = sqrt(floatmin(R))
        rtmax = sqrt(inv(floatmin(R)) / 4)
        # Error intervals straddle the two formula-selection thresholds.
        for edge in (sqrt(rtmin), sqrt(rtmax)), t in (prevfloat(edge), edge, nextfloat(edge))
            a, b = complex(t), complex(t)
            bounds = complex_rotg_unscaled_bounds(a, b)
            @test bounds !== nothing
            for (value, expected, bound) in zip(IB.rotg(a, b), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
        end
        @test complex_rotg_unscaled_bounds(complex(2rtmin), complex(rtmax / 2)) === nothing
        @test complex_rotg_unscaled_bounds(complex(floatmin(R)), complex(one(R))) === nothing
        @test complex_rotg_unscaled_bounds(complex(one(R)), complex(floatmax(R))) === nothing
    end
end

@testitem "rotg: complex zero-input bounds" setup = [TestUtils, RotgChecks] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for R in (Float16, Float32, Float64)
        scales = (nextfloat(zero(R)), floatmin(R), sqrt(floatmin(R)), one(R),
                  sqrt(floatmax(R)) / 4, floatmax(R) / 4)
        for t in scales, z in (complex(t), complex(zero(R), -t), complex(t, -t),
                               complex(-t, t / 2)), reverse in (false, true)
            a, b = reverse ? (z, zero(z)) : (zero(z), z)
            bounds = complex_rotg_bounds(a, b)
            @test bounds !== nothing
            c, s, r = IB.rotg(a, b)
            for (value, expected, bound) in zip((c, s, r), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
            A, B, C, S, N = big(a), big(b), big(c), big(s), big(r)
            @test abs(C^2 + abs2(S) - 1) <= bounds.identity
            @test max(abs(C * A + S * B - N), abs(-conj(S) * A + C * B)) <= bounds.residual
        end
        z = zero(Complex{R})
        bounds = complex_rotg_bounds(z, z)
        @test IB.rotg(z, z) == (one(R), z, z)
        @test all(iszero, bounds.outputs)
    end
end

@testitem "rotg: complex common-scale bounds" setup = [TestUtils, RotgChecks] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for R in (Float16, Float32, Float64)
        scales = (nextfloat(zero(R)), floatmin(R) / 2, floatmin(R),
                  sqrt(floatmin(R)) / 2, sqrt(floatmax(R)), floatmax(R) / 8)
        for t in scales, phase in (-1, 1)
            a, b = complex(t, phase * t), complex(-t, t / 2)
            bounds = complex_rotg_bounds(a, b)
            @test bounds !== nothing
            c, s, r = IB.rotg(a, b)
            for (value, expected, bound) in zip((c, s, r), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
            A, B, C, S, N = big(a), big(b), big(c), big(s), big(r)
            @test abs(C^2 + abs2(S) - 1) <= bounds.identity
            @test max(abs(C * A + S * B - N), abs(-conj(S) * A + C * B)) <= bounds.residual
        end
        @test complex_rotg_bounds(complex(floatmin(R)), complex(floatmax(R) / 4)) === nothing
    end
end

@testitem "rotg: comparison with the library, errors and allocation" setup = [
    TestUtils, RotgChecks,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(115)
    draw(::Type{R}) where {R<:Real} = randn(rng, R)
    draw(::Type{Complex{R}}) where {R} = complex(randn(rng, R), randn(rng, R)) / sqrt(R(2))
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
        a = draw(T)
        b = draw(T)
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
