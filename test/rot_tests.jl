# Tests of `rot!` with the Reference and the default algorithm, and of `rotg`.
# `rot!` is a product check with k = 2 (doc/design.md, section 1); `rotg` is
# checked through the identities of its outputs and its conventions
# (doc/design.md, kernel-specific checks).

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

@testitem "rot!: accuracy" tags = [:other] setup = [TestUtils, RotScalars] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(110)
    worst = WorstRatios()
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        dflt = IB.default_algorithm(IB.rot!, zeros(T, 1), zeros(T, 1))
        W, U = typeof(dflt).parameters
        for n in [collect(sizes_upto(U, W)); random_sizes(rng, 3, 100, 500)],
            (c, s) in rotations(T)
            x0 = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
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

@testitem "rot!: evaluation, layouts and exceptional values" tags = [:other] setup = [TestUtils,
                                                                      RotScalars] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(111)
    for T in (Float32, Float64, ComplexF32, ComplexF64), (c, s) in rotations(T)
        x0 = test_randn(rng, T, 37)
        y0 = test_randn(rng, T, 37)
        x, y = IB.rot!(copy(x0), copy(y0), c, s, IB.Reference())
        @test bits_equal(x, fma_axpy_written.(s, y0, scale_written.(c, x0)))
        @test bits_equal(y, fma_axpy_written.(-conj(s), x0, scale_written.(c, y0)))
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

@testitem "rot!: errors, allocation and concurrent calls" tags = [:other, :allocation] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(118)
    x = randn(rng, 4)
    @test_throws DimensionMismatch IB.rot!(x, randn(rng, 3), 0.6, 0.8)
    @test_throws ArgumentError IB.rot!(x, randn(rng, 4), 0.6im, 0.8)
    @test_throws ArgumentError IB.rot!(x, randn(rng, 4), 0.6, 0.8im)
    @test_throws ArgumentError IB.rot!(complex.(x), randn(rng, 4), 0.6, 0.8)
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
    v = view(randn(rng, 4), Base.IdentityUnitRange(2:3))
    @test_throws ArgumentError IB.rot!(v, v, 0.6, 0.8)
    @test_throws ArgumentError IB.rot!(Float32.(x), randn(rng, 4), 0.6, 0.8,
                                       IB.Vectorized{2,1}())
    # A complex c with a zero imaginary part is accepted.
    y = randn(rng, 4)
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
    x0 = randn(StableRNG(112), 300)
    y0 = randn(StableRNG(113), 300)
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
export rotg_errors, real_rotg_bounds, complex_rotg_unscaled_bounds, complex_rotg_bounds,
       library_rotg_bounds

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
    complex_rotg_nonzero_bounds(f, g)

Input-derived absolute bounds for finite nonzero complex inputs. Error
intervals cover every possible scaling and core branch. The positive
lower bounds and finite restored norm required by the theory are checked.
"""
function complex_rotg_nonzero_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float16,Float32,Float64}}
    sf = floatmin(R)
    rtmin, rtmax = sqrt(sf), sqrt(inv(sf) / 4)
    f1, g1 = max(abs(real(f)), abs(imag(f))), max(abs(real(g)), abs(imag(g)))
    scaled = !(rtmin < f1 < rtmax && rtmin < g1 < rtmax)
    u, eta = big(eps(R)) / 2, big(nextfloat(zero(R)))
    scale(x) = R === Float16 ? big(x) : clamp(big(x), big(sf), inv(big(sf)))
    sigma = scaled ? scale(max(f1, g1)) : big(1)
    paths = Bool[]
    if scaled
        q = big(f1) / sigma
        q * (1 + u) + eta / 2 >= big(rtmin) && push!(paths, false)
        q * (1 - u) - eta / 2 < big(rtmin) && push!(paths, true)
    else
        push!(paths, false)
    end
    # These operators propagate errors around exact algebraic values, not
    # around a second floating-point implementation of the kernel.
    function quotient(x, ex, y, ey, k; lower=y-ey)
        @assert lower > 0
        return (ex + abs(x / y) * ey + u * (abs(x) + ex)) / lower + k * eta / 2
    end
    function root(x, ex)
        @assert x > ex
        return ex / (sqrt(x) + sqrt(x - ex)) + u * sqrt(x + ex) + eta / 2
    end
    product(x, ex, y, ey, k=1) = abs(x) * ey + abs(y) * ex + ex * ey +
                                u * (abs(x) + ex) * (abs(y) + ey) + k * eta / 2
    sq_error(x) = (2u + u^2) * x + (1 + u / 2) * eta
    k = sqrt(big(2))
    bounds = NTuple{3,BigFloat}[]
    for separate in paths
        tau = separate ? scale(f1) : sigma
        w = tau / sigma
        ew = separate ? u * w + eta / 2 : big(0)
        F, G = big(f) / tau, big(g) / sigma
        ef = scaled ? u * abs(F) + eta / k : big(0)
        eg = scaled ? u * abs(G) + eta / k : big(0)
        A, B = abs2(F), abs2(G)
        H = A * w^2 + B
        ea = 2abs(F) * ef + ef^2 + sq_error((abs(F) + ef)^2)
        eb = 2abs(G) * eg + eg^2 + sq_error((abs(G) + eg)^2)
        if separate
            ew2 = product(w, ew, w, ew)
            eh = w^2 * ea + (A + ea) * ew2 + eb +
                 u * ((A + ea) * (w^2 + ew2) + B + eb) + eta / 2
        else
            eh = ea + eb + u * (H + ea + eb) + eta / 2
        end
        @assert H > eh
        c, D = sqrt(A / H), sqrt(A * H)
        r, z = F / c, F / D
        complex_product(ez) = abs(G) * ez + abs(z) * eg + eg * ez +
            k * (2u + u^2) * (abs(G) + eg) * (abs(z) + ez) + (2 + u) * eta / k
        core = NTuple{3,BigFloat}[]
        threshold_low = (H - eh) * big(sf) * (1 - u) - eta / 2
        threshold_high = (H + eh) * big(sf) * (1 + u) + eta / 2
        if A + ea >= threshold_low
            ec = root(A / H, quotient(A, ea, H, eh, 1))
            er = quotient(F, ef, c, ec, k)
            errors_s = BigFloat[]
            if A + ea > big(rtmin) && H - eh < big(2rtmax)
                ed = root(A * H, product(A, ea, H, eh))
                push!(errors_s, complex_product(quotient(F, ef, D, ed, k)))
            end
            if A - ea <= big(rtmin) || H + eh >= big(2rtmax)
                push!(errors_s, complex_product(quotient(r, er, H, eh, k)))
            end
            push!(core, (ec, maximum(errors_s), er))
        end
        if A - ea < threshold_high
            ed = root(A * H, product(A, ea, H, eh))
            ec = quotient(A, ea, D, ed, 1)
            es = complex_product(quotient(F, ef, D, ed, k))
            errors_r = BigFloat[]
            if c + ec >= big(sf)
                # This branch itself guarantees a positive computed divisor.
                push!(errors_r, quotient(F, ef, c, ec, k; lower=max(c-ec, big(sf))))
            end
            if c - ec < big(sf)
                q = H / D
                eq = quotient(H, eh, D, ed, 1)
                push!(errors_r, product(q, eq, abs(F), ef, k))
            end
            push!(core, (ec, es, maximum(errors_r)))
        end
        for (ec, es, er) in core
            separate && (ec = product(c, ec, w, ew))
            scaled && (er = sigma * er + u * sigma * (abs(r) + er) + eta / k)
            push!(bounds, (ec, es, er))
        end
    end
    ec, es, er = ntuple(i -> maximum(b[i] for b in bounds), 3)
    F, G = big(f), big(g)
    h = sqrt(abs2(F) + abs2(G))
    c, s, r = abs(F) / h, conj(G) * F / (abs(F) * h), F * h / abs(F)
    abs(r) + er < big(floatmax(R)) || return nothing
    identity = 2abs(c) * ec + ec^2 + 2abs(s) * es + es^2
    residual = max(abs(F) * ec + abs(G) * es + er,
                   abs(F) * es + abs(G) * ec)
    return (; exact=(c, s, r), outputs=(ec, es, er), identity, residual)
end

# Restrict the general helper to the unscaled range for its branch tests.
function complex_rotg_unscaled_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float32,Float64}}
    rtmin, rtmax = sqrt(floatmin(R)), sqrt(inv(floatmin(R)) / 4)
    f1, g1 = max(abs(real(f)), abs(imag(f))), max(abs(real(g)), abs(imag(g)))
    rtmin < f1 < rtmax && rtmin < g1 < rtmax || return nothing
    return complex_rotg_nonzero_bounds(f, g)
end


"""
    complex_rotg_bounds(f, g)

Use exact zero-input results or derived phase-normalization bounds when one
input is zero. Otherwise propagate bounds through all possible nonzero-input branches.
Return `nothing` for non-finite inputs or a restored norm outside the bound's
finite range. Positive intermediate lower bounds are asserted.
"""
function complex_rotg_bounds(f::Complex{R}, g::Complex{R}) where {R<:Union{Float16,Float32,Float64}}
    isfinite(f) && isfinite(g) || return nothing
    F, G = big(f), big(g)
    if iszero(g)
        return (; exact=(big(1), zero(G), F), outputs=(big(0), big(0), big(0)),
                identity=big(0), residual=big(0))
    end
    if !iszero(f)
        return complex_rotg_nonzero_bounds(f, g)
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


"""
    library_rotg_bounds(a, b)

Absolute output bounds for the library comparison's stated evaluation models:
the safe-scaling formulas and the modulus/phase formulas. This is a conditional
model, not a guarantee for arbitrary BLAS implementations. Inputs have nonzero
components of magnitude in [2^-20, 2^20], keeping all intermediates normal.
"""
function library_rotg_bounds(a::T, b::T) where {T<:Union{Float64,ComplexF64}}
    parts(z::Real) = (z,)
    parts(z::Complex) = (real(z), imag(z))
    @assert all(x -> 2.0^-20 <= abs(x) <= 2.0^20, (parts(a)..., parts(b)...))
    u = big(eps(Float64)) / 2
    k = sqrt(big(2))
    # Each pair stores an exact algebraic value and its absolute error bound.
    exact(x) = (big(x), big(0))
    function add(x, y)
        v, e = x[1] + y[1], x[2] + y[2]
        return (v, e + u * (abs(v) + e))
    end
    function mul(x, y; complex_product=false)
        v = x[1] * y[1]
        e = abs(x[1]) * y[2] + abs(y[1]) * x[2] + x[2] * y[2]
        # A complex component is a sum of two rounded products. Cauchy--Schwarz
        # bounds its sum of absolute terms by |x| |y|; combine two components.
        rho = complex_product ? k * (2u + u^2) : u
        return (v, e + rho * (abs(x[1]) + x[2]) * (abs(y[1]) + y[2]))
    end
    function divide(x, y)
        @assert y[1] > y[2]
        v = x[1] / y[1]
        e = (x[2] + abs(v) * y[2] + u * (abs(x[1]) + x[2])) / (y[1] - y[2])
        return (v, e)
    end
    function root(x)
        @assert x[1] > x[2]
        v = sqrt(x[1])
        e = x[2] / (v + sqrt(x[1] - x[2])) + u * sqrt(x[1] + x[2])
        return (v, e)
    end
    function norm_pair(x, y)
        direct = root(add(mul(x, x), mul(y, y)))
        # Cover direct, maximum-scaled and sum-scaled norms. The maximum
        # is Lipschitz with constant one in the componentwise maximum norm.
        scales = ((max(x[1], y[1]), max(x[2], y[2])), add(x, y))
        e = direct[2]
        for scale in scales
            p, q = divide(x, scale), divide(y, scale)
            candidate = mul(scale, root(add(mul(p, p), mul(q, q))))
            e = max(e, candidate[2])
        end
        return (direct[1], e)
    end
    modulus(z::Real) = exact(abs(z))
    modulus(z::Complex) = norm_pair(exact(abs(real(z))), exact(abs(imag(z))))
    A, B = modulus(a), modulus(b)
    H = norm_pair(A, B)
    if T <: Real
        classical = (divide(exact(a), H)[2], divide(exact(b), H)[2], H[2])
        safe = real_rotg_bounds(a, b)
    else
        phase = divide(exact(a), A)
        c = divide(A, H)
        r = mul(phase, H)
        # Both placements of division in s = phase * conj(b) / H are covered.
        s1 = divide(mul(phase, exact(conj(b)); complex_product=true), H)
        s2 = mul(phase, divide(exact(conj(b)), H); complex_product=true)
        classical = (c[2], max(s1[2], s2[2]), r[2])
        safe = complex_rotg_bounds(a, b)
    end
    @assert safe !== nothing
    return (; exact=safe.exact, outputs=max.(classical, safe.outputs))
end

end

@testitem "rotg: identities, conventions and extreme magnitudes" tags = [:other] setup = [TestUtils,
                                                                          RotgChecks] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(114)
    worst = WorstRatios()
    # Every finite case in this grid must have an input-derived bound.
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        scales = R[1, 2.0^-20, 2.0^20, floatmax(R) / 8, floatmin(R) * 8, sqrt(floatmin(R)),
                   sqrt(floatmax(R))]
        # Components of magnitude between the scale and twice it, of random
        # sign, so that no input is subnormal.
        draw(scale) = T <: Complex ? complex(part(scale), part(scale)) : part(scale)
        part(scale) = (-1, 1)[rand(rng, 1:2)] * scale * (1 + rand(rng, R))
        for _ in 1:50, sa in scales, sb in scales
            a = draw(sa)
            b = draw(sb)
            c, s, r = IB.rotg(a, b)
            @test c isa R && s isa T && r isa T
            @test isfinite(c) && isfinite(s) && isfinite(r)
            identity, residual = rotg_errors(a, b, c, s, r)
            bounds = T <: Real ? real_rotg_bounds(a, b) : complex_rotg_bounds(a, b)
            @test bounds !== nothing
            if bounds !== nothing
                u = big(eps(R)) / 2
                li = bounds.identity / u
                lr = bounds.residual / (u * (abs(big(a)) + abs(big(b))))
                @test record!(worst, (T, :identity), identity / li) <= 1
                @test record!(worst, (T, :residual), residual / lr) <= 1
            end
        end
    end
    report(worst, "rotg")
    for R in (Float32, Float64)
        # Subnormal inputs: r is subnormal, and c and s, computed from the
        # scaled inputs, still satisfy the identity; drotg gives c = s = 1
        # for a = b = η.
        η = nextfloat(zero(R))
        for _ in 1:200
            a = (-1, 1)[rand(rng, 1:2)] * η * rand(rng, 1:2^20)
            b = (-1, 1)[rand(rng, 1:2)] * η * rand(rng, 0:2^20)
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

@testitem "rotg: output accuracy across scaling branches" tags = [:other] setup = [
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
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        R = real(T)
        rtmin = sqrt(floatmin(R))
        # Pairs whose ratio of magnitudes lies below rtmin and below u, both
        # ways, near the limits of the range, and subnormal ones.
        scales = R[1, 2.0^-20, 2.0^20, floatmax(R) / 8, floatmin(R) * 8, rtmin / 4,
                   4 * rtmin, sqrt(floatmax(R)), eps(R) / 8, nextfloat(zero(R)) * 2^10]
        part(scale) = (-1, 1)[rand(rng, 1:2)] * scale * (1 + rand(rng, R))
        draw(scale) = T <: Complex ? complex(part(scale), part(scale)) : part(scale)
        for _ in 1:20, sa in [scales; zero(R)], sb in scales
            a = iszero(sa) ? zero(T) : draw(sa)
            b = draw(sb)
            c, s, r = IB.rotg(a, b)
            ec, es, er = exact(a, b)
            bounds = T <: Real ? real_rotg_bounds(a, b) : complex_rotg_bounds(a, b)
            @test bounds !== nothing
            if bounds !== nothing
                for (name, computed, expected, bound) in
                    zip((:c, :s, :r), (c, s, r), (ec, es, er), bounds.outputs)
                    @test record!(worst, (T, name), error_ratio(computed, expected, bound)) <= 1
                end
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

@testitem "rotg: complex unscaled bound branches" tags = [:other] setup = [TestUtils, RotgChecks] begin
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
        @test complex_rotg_unscaled_bounds(complex(2rtmin), complex(rtmax / 2)) !== nothing
        @test complex_rotg_unscaled_bounds(complex(floatmin(R)), complex(one(R))) === nothing
        @test complex_rotg_unscaled_bounds(complex(one(R)), complex(floatmax(R))) === nothing
    end
end

@testitem "rotg: complex zero-input bounds" tags = [:other] setup = [TestUtils, RotgChecks] begin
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

@testitem "rotg: complex common-scale bounds" tags = [:other] setup = [TestUtils, RotgChecks] begin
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
        @test complex_rotg_bounds(complex(floatmin(R)), complex(floatmax(R) / 4)) !== nothing
    end
end

@testitem "rotg: complex components above the upper scale" tags = [:other] setup = [TestUtils, RotgChecks] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for R in (Float16, Float32, Float64)
        # Components above safmax = 1/safmin take the upper clamp of the
        # scale u; these pairs keep r finite.
        _, safmax, _ = IB.rotg_constants(R)
        t = R(1.5) * safmax
        z = zero(Complex{R})
        pairs = ((z, complex(t, -t / 2)), (z, complex(zero(R), -t)),
                 (complex(t, t / 4), complex(-t / 8, t / 2)),
                 (complex(one(R), one(R)), complex(t)), (complex(t), complex(one(R))),
                 (complex(-t / 2, t), complex(t / 4, zero(R))))
        for (a, b) in pairs
            @test max(abs(real(a)), abs(imag(a)), abs(real(b)), abs(imag(b))) > safmax
            bounds = complex_rotg_bounds(a, b)
            @test bounds !== nothing
            bounds === nothing && continue
            c, s, r = IB.rotg(a, b)
            @test isfinite(r)
            for (value, expected, bound) in zip((c, s, r), bounds.exact, bounds.outputs)
                @test error_ratio(value, expected, bound) <= 1
            end
            A, B, C, S, N = big(a), big(b), big(c), big(s), big(r)
            @test abs(C^2 + abs2(S) - 1) <= bounds.identity
            @test max(abs(C * A + S * B - N), abs(-conj(S) * A + C * B)) <= bounds.residual
        end
        # Finite inputs whose norm overflows: c and s are finite and form a
        # rotation, and each component of r is infinite with the sign of the
        # corresponding component of f, or of |g| when f is zero.
        M = floatmax(R)
        for (a, b) in ((complex(M, M), complex(M, M)), (complex(M, -M), complex(-M, M / 2)),
                       (complex(-M), complex(zero(R), M)), (z, complex(M, M)))
            c, s, r = IB.rotg(a, b)
            @test isfinite(c) && isfinite(s)
            C, S = Float64(c), ComplexF64(s)
            @test abs(C^2 + abs2(S) - 1) <= 4eps(R)
            if iszero(a)
                @test c == 0 && r === complex(R(Inf))
                @test abs(S - ComplexF64(conj(big(b)) / abs(big(b)))) <= 4eps(R)
            else
                for (rp, ap) in ((real(r), real(a)), (imag(r), imag(a)))
                    @test iszero(ap) ? iszero(rp) : rp === copysign(R(Inf), ap)
                end
                # -conj(s) a + c b = 0, relative to the larger input.
                @test abs(C * big(b) - conj(S) * big(a)) <= 8eps(R) * big(M)
            end
        end
    end
end

@testitem "rotg: finite and overflowing radii at the upper boundary" tags = [:other] begin
    const IB = InnerBLAS
    a, b = Float16(47424), Float16(45184)
    for t in (b, nextfloat(b)), sign in (-1, 1)
        expected = Float16(sqrt(big(a)^2 + big(t)^2))
        @test isfinite(expected) == (t == b)
        @test last(IB.rotg(sign * a, t)) === sign * expected
        @test last(IB.rotg(zero(ComplexF16), complex(a, t))) === complex(expected)
    end
    for (f, g) in ((ComplexF16(30112, 109.9375), ComplexF16(-58144, -1470)),
                   (complex(7.461128733559417e305), complex(1.7976776514962634e308)))
        R = real(typeof(f))
        for phase in (one(f), -one(f), complex(zero(R), -one(R)))
            x = phase * f
            norm = sqrt(abs2(big(x)) + abs2(big(g)))
            @test norm < big(floatmax(R))
            expected = big(x) * (norm / abs(big(x)))
            r = last(IB.rotg(x, g))
            @test isfinite(r)
            @test abs(big(r) - expected) <= 4eps(R) * norm
        end
    end
end

@testitem "rotg: separate-scale and small-ratio bounds" tags = [:other] setup = [TestUtils, RotgChecks] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(117)
    function check(a, b)
        bounds = complex_rotg_bounds(a, b)
        @test bounds !== nothing
        bounds === nothing && return
        c, s, r = IB.rotg(a, b)
        for (value, expected, bound) in zip((c, s, r), bounds.exact, bounds.outputs)
            @test error_ratio(value, expected, bound) <= 1
        end
        A, B, C, S, N = big(a), big(b), big(c), big(s), big(r)
        @test abs(C^2 + abs2(S) - 1) <= bounds.identity
        @test max(abs(C * A + S * B - N), abs(-conj(S) * A + C * B)) <= bounds.residual
    end
    for R in (Float16, Float32, Float64)
        sf = floatmin(R)
        rtmin, rtmax = sqrt(sf), sqrt(inv(sf) / 4)
        for edge in (rtmin, inv(sf) * rtmin), t in (prevfloat(edge), edge, nextfloat(edge))
            g = edge == rtmin ? one(R) : inv(sf)
            check(complex(t), complex(g))
        end
        check(complex(2rtmin), complex(rtmax / 2))
        check(complex(sf), complex(floatmax(R) / 8))
        # Dyadic mantissas and stable integer draws keep the exponent sweep
        # independent of Random's real and complex floating-point samplers.
        lo, hi = exponent(nextfloat(zero(R))) + 1, exponent(floatmax(R)) - 3
        part() = (-1, 1)[rand(rng, 1:2)] * ldexp(R(rand(rng, 512:1023)) / R(1024), rand(rng, lo:hi))
        for _ in 1:1000
            check(complex(part(), part()), complex(part(), part()))
        end
    end
end

@testitem "rotg: comparison with the library, errors and allocation" tags = [:other, :allocation] setup = [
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
        bounds = T <: Real ? real_rotg_bounds(a, b) : complex_rotg_bounds(a, b)
        library = library_rotg_bounds(a, b)
        for (got, lib, ref, ei, eb) in zip((c, s, r), (cb, sb, rb),
                                          bounds.exact, bounds.outputs, library.outputs)
            # Check the library model independently before using the triangle
            # inequality for the comparison between implementations.
            @test abs(big(got) - ref) <= ei
            @test abs(big(lib) - ref) <= eb
            @test abs(big(got) - big(lib)) <= ei + eb
        end
    end
    @test_throws ArgumentError IB.rotg(1.0, 2.0, IB.Vectorized{2,1}())
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        @test isempty(allocations(IB.rotg, T, T))
    end
end
