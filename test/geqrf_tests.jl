# Tests of `geqrf!`: the stated order against an
# elementwise oracle, the bits of the composition with reference inner
# kernels, with and without a workspace and for every layout; the zero
# tails; the columnwise residual bound with the exact product of the
# computed reflectors, LAPACK and `qr`; the quick paths, errors, allocation,
# concurrent calls and the depths.

@testsetup module GeqrfCases
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
export qr_oracle!, qr_residuals, geqrf_ws, qr_blocked_oracle!, blocked_algorithms,
       qr_unblocked_oracle!, qr_certificate, qr_column_bounds, qr_update_bounds

# The oracle of the stated order, written as LAPACK's geqr2 applies it: the
# reflector of larfg from the norm of the tail, then larf with the
# products in a vector and the update element by element, with the
# leading one of the reflector as a separate term.
function qr_oracle!(A::AbstractMatrix{T}, tau::AbstractVector{T}) where {T}
    m, n = size(A)
    R = real(T)
    for j in 1:min(m, n)
        alpha = A[j, j]
        xnorm = m > j ? IB.nrm2(A[(j + 1):m, j], IB.Reference()) : zero(R)
        if iszero(xnorm) && iszero(imag(alpha))
            tau[j] = zero(T)
            continue
        end
        beta = -copysign(T <: Complex ? hypot(real(alpha), imag(alpha), xnorm) :
                         hypot(alpha, xnorm), real(alpha))
        t = T <: Complex ? T((beta - real(alpha)) / beta, -imag(alpha) / beta) :
            (beta - alpha) / beta
        s = IB.divide(one(T), alpha - beta)
        for i in (j + 1):m
            A[i, j] = IB.scale(s, A[i, j])
        end
        A[j, j] = T(beta)
        tau[j] = t
        v = A[(j + 1):m, j]
        w = [conj(A[j, c]) for c in (j + 1):n]
        for (q, c) in enumerate((j + 1):n)
            if m > j
                acc = zero(T)
                for i in (j + 1):m
                    acc = IB.fma_dot(acc, conj(A[i, c]), v[i - j])
                end
                w[q] = IB.fma_axpy(one(R), acc, w[q])
            end
        end
        for (q, c) in enumerate((j + 1):n)
            A[j, c] = IB.fma_axpy(-conj(t), conj(w[q]), A[j, c])
            for i in (j + 1):m
                A[i, c] = IB.fma_axpy(-conj(t), IB.scale(conj(w[q]), v[i - j]), A[i, c])
            end
        end
    end
    return nothing
end

# The columnwise residual of the factors: the 2-norm of each column of
# `Q R - A`, with `Q R` the stored column of `R` taken through the computed
# reflectors in the precision of `R`, and the 2-norm of the input column.
function qr_residuals(::Type{R}, A, F, tau) where {R}
    m, n = size(A)
    k = min(m, n)
    err = zeros(real(R), n)
    scale = zeros(real(R), n)
    for j in 1:n
        x = zeros(R, m)
        for p in 1:min(j, k)
            x[p] = R(F[p, j])
        end
        for p in min(j, k):-1:1
            t = R(tau[p])
            iszero(t) && continue
            s = x[p]
            for i in (p + 1):m
                s += conj(R(F[i, p])) * x[i]
            end
            s *= t
            x[p] -= s
            for i in (p + 1):m
                x[i] -= R(F[i, p]) * s
            end
        end
        a = [R(A[i, j]) for i in 1:m]
        err[j] = sqrt(sum(abs2, x .- a))
        scale[j] = sqrt(sum(abs2, a))
    end
    return err, scale
end
# Exact a posteriori certificate. Rational arithmetic removes checker rounding,
# including on subnormal inputs. Keep dimensions small: denominators grow with k.
function qr_certificate(A, F, tau)
    all(isfinite, A) && all(isfinite, F) && all(isfinite, tau) ||
        throw(ArgumentError("a QR certificate requires finite inputs and factors"))
    S = eltype(F) <: Complex ? Complex{Rational{BigInt}} : Rational{BigInt}
    m, n = size(A)
    k = min(m, n)
    X = S.(A)
    Q = Matrix{S}(I, m, m)
    B = copy(X)
    P = one(Rational{BigInt})
    for j in 1:k
        v = zeros(S, m)
        v[j] = 1
        v[(j + 1):m] .= S.(F[(j + 1):m, j])
        t = S(tau[j])
        h = sum(abs2, v)
        delta = abs(abs2(t) * h - 2real(t)) * h
        P *= 1 + delta
        H = Matrix{S}(I, m, m) - t * (v * v')
        Q = Q * H
        B = H' * B
    end
    R = zeros(S, m, n)
    for j in 1:n, i in 1:min(j, k)
        R[i, j] = S(F[i, j])
    end
    d = P - 1
    forward2 = vec(sum(abs2, B - R; dims=1))
    column2 = vec(sum(abs2, X; dims=1))
    residual2 = vec(sum(abs2, Q * R - X; dims=1))
    # (sqrt(P) e + d a)^2 <= 2P e^2 + 2d^2 a^2.
    bound2 = 2P .* forward2 .+ 2d^2 .* column2
    orthogonality2 = sum(abs2, Q' * Q - Matrix{S}(I, m, m))
    return (; residual2, bound2, forward2, column2, defect=d,
            orthogonality2, orthogonality_bound2=d^2)
end

# Exact constants for the medium-range QR bounds in the theory. The row
# count includes the head and may omit zero tail entries for a single update.
function qr_column_bounds(::Type{T}, rows) where {T}
    u = Rational{BigInt}(eps(real(T))) / 2
    gamma(k) = k*u / (1-k*u)
    depth = cld(rows-1, 2) + 1
    diagonal = if T <: Complex
        gamma(rows+3)
    elseif T === Float64
        (1+140u) / (1-depth*u) - 1
    else
        gamma(depth+3)
    end
    reconstruction = (T <: Real ? 6 : 14) * u
    h = (reconstruction+diagonal) / (1-diagonal)
    return (; diagonal, reconstruction, defect=(21//10)*(2h+h^2))
end

function qr_update_bounds(::Type{T}, rows) where {T}
    u = Rational{BigInt}(eps(real(T))) / 2
    eta = Rational{BigInt}(nextfloat(zero(real(T))))
    depth = T <: Real ? rows : 2rows
    gamma = depth*u / (1-depth*u)
    return T <: Real ? (7gamma+17u, 13rows*eta) : (10gamma+48u, 40rows*eta)
end

geqrf_ws(::Type{T}, m, n, alg) where {T} = zeros(UInt8, IB.geqrf_workspace_size(T, m, n, alg))

# The composition of the unblocked form written with the public kernels on
# views, as the docstring states it: nrm2, scal!, gemv!('C') and gerc! with
# the inner algorithms of `alg`, the products in a vector of their own.
function qr_unblocked_oracle!(A::AbstractMatrix{T}, tau, alg) where {T}
    m, n = size(A)
    R = real(T)
    for j in 1:min(m, n)
        tail = view(A, (j + 1):m, j)
        xnorm = m > j ? IB.nrm2(tail, alg.norm) : zero(R)
        beta, t, s = IB.householder(A[j, j], xnorm)
        tau[j] = t
        iszero(t) && continue
        m > j && IB.scal!(s, tail, alg.update)
        A[j, j] = beta
        j < n || continue
        w = [conj(A[j, c]) for c in (j + 1):n]
        right = view(A, (j + 1):m, (j + 1):n)
        m > j && IB.gemv!('C', one(R), right, tail, one(R), w, alg.product)
        for c in (j + 1):n
            A[j, c] = IB.fma_axpy(-conj(t), conj(w[c - j]), A[j, c])
        end
        m > j && IB.gerc!(-conj(t), tail, w, right, alg.update)
    end
    return A, tau
end

# The composition of the blocked form written with the public kernels on
# copies, as the docstring states it: the panel with the algorithm `panel`,
# the triangular factor of the block by gemv!('C') and trmv!, and the
# application by trmm! and gemm! with the algorithms `solve` and `update`;
# once at most `crossover` reflectors remain, the panel on the trailing
# matrix.
function qr_blocked_oracle!(A::AbstractMatrix{T}, tau, nb, update, solve, panel,
                            crossover=0) where {T}
    m, n = size(A)
    k = min(m, n)
    R = real(T)
    conjugate = T <: Complex ? 'C' : 'T'
    product = panel isa IB.Unblocked ? panel.product : IB.Reference()
    j0 = 1
    while j0 <= k && k - j0 + 1 > crossover
        j1 = min(j0 + nb - 1, k)
        kb = j1 - j0 + 1
        P = A[j0:m, j0:j1]
        ptau = zeros(T, kb)
        IB.geqrf!(P, ptau, geqrf_ws(T, m - j0 + 1, kb, panel), panel)
        A[j0:m, j0:j1] = P
        tau[j0:j1] = ptau
        if j1 < n
            V = A[j0:m, j0:j1]
            Tm = zeros(T, kb, kb)
            for i in 1:kb
                t = ptau[i]
                iszero(t) && continue
                Tm[i, i] = t
                for q in 1:(i - 1)
                    Tm[q, i] = IB.scale(-t, conj(V[i, q]))
                end
                i > 1 || continue
                y = Tm[1:(i - 1), i]
                if size(V, 1) > i
                    IB.gemv!('C', -t, V[(i + 1):end, 1:(i - 1)], V[(i + 1):end, i], one(R), y,
                             product)
                end
                IB.trmv!('U', 'N', 'N', Tm[1:(i - 1), 1:(i - 1)], y, solve)
                Tm[1:(i - 1), i] = y
            end
            V1, V2 = V[1:kb, :], V[(kb + 1):end, :]
            C1, C2 = A[j0:j1, (j1 + 1):n], A[(j1 + 1):m, (j1 + 1):n]
            W = Matrix{T}(conj.(permutedims(C1)))
            IB.trmm!('R', 'L', 'N', 'U', one(R), V1, W, solve)
            if m > j1
                ws1 = zeros(UInt8, IB.gemm_workspace_size(T, n - j1, kb, m - j1, update))
                IB.gemm!(conjugate, 'N', one(R), C2, V2, one(R), W, ws1, update)
                IB.trmm!('R', 'U', 'N', 'N', one(R), Tm, W, solve)
                ws2 = zeros(UInt8, IB.gemm_workspace_size(T, m - j1, n - j1, kb, update))
                IB.gemm!('N', conjugate, -one(R), V2, W, one(R), C2, ws2, update)
                A[(j1 + 1):m, (j1 + 1):n] = C2
            else
                IB.trmm!('R', 'U', 'N', 'N', one(R), Tm, W, solve)
            end
            IB.trmm!('R', 'L', conjugate, 'U', one(R), V1, W, solve)
            for j in 1:(n - j1), q in 1:kb
                C1[q, j] = C1[q, j] - conj(W[j, q])
            end
            A[j0:j1, (j1 + 1):n] = C1
        end
        j0 = j1 + 1
    end
    if j0 <= k
        P = A[j0:m, j0:n]
        ptau = zeros(T, k - j0 + 1)
        IB.geqrf!(P, ptau, geqrf_ws(T, m - j0 + 1, n - j0 + 1, panel), panel)
        A[j0:m, j0:n] = P
        tau[j0:k] = ptau
    end
    return nothing
end
# The inner algorithms of the blocked form: reference kernels, those of
# `blocked_geqrf`, the unpacked product with the default panel, and the
# packed product with the vectorized panel.
function blocked_algorithms(::Type{T}) where {T}
    b = IB.blocked_geqrf(T)
    p = IB.default_algorithm(IB.geqrf!, zeros(T, 0, 0), zeros(T, 0))
    return ((IB.Reference(), IB.Reference(), IB.Reference()), (b.update, b.solve, b.panel),
            (b.update.unpacked, b.solve, p), (b.update.packed, b.solve, b.panel))
end
end

@testitem "geqrf!: the stated order and the bits of the composition" tags = [:structured] setup = [
    TestUtils, GeqrfCases,
] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2601)
    shapes = [(n, n) for n in [0:9; random_sizes(rng, 2, 20, 70)]]
    append!(shapes, [(0, 3), (3, 0), (1, 5), (5, 1), (7, 13), (13, 7), (40, 23), (23, 40)])
    # Sweeps of reflectors that end before the last column, and columns of
    # the default that take narrower groups below the sweep from 2049 bytes
    # per column (QR_SWEEP_BYTES / 8).
    append!(shapes, [(30, 25), (300, 21), (600, 13), (1100, 9)])
    for T in (Float32, Float64, ComplexF32, ComplexF64), (m, n) in shapes
        A = test_randn(rng, T, m, n)
        k = min(m, n)
        expected, scalars = copy(A), zeros(T, k)
        qr_oracle!(expected, scalars)
        r, tau = IB.geqrf!(copy(A), zeros(T, k), IB.Reference())
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        # The composition with reference inner kernels, with and without a
        # workspace, which it does not use.
        composed = IB.Unblocked(IB.Reference(), IB.Reference(), IB.Reference())
        r, tau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, composed), composed)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        r, tau = IB.geqrf!(copy(A), zeros(T, k), composed)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        # The default is the vectorized composition, whose bits are those of
        # nrm2, scal!, gemv!('C') and gerc! with its inner algorithms called
        # on views, with and without a workspace, for every layout of A and
        # tau and a workspace at any offset.
        default = IB.default_algorithm(IB.geqrf!, A, zeros(T, k))
        @test default === IB.vectorized_geqrf(T)
        expected, scalars = qr_unblocked_oracle!(copy(A), zeros(T, k), default)
        r, tau = IB.geqrf!(copy(A), zeros(T, k), default)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        ws = zeros(UInt8, 64)
        r, tau = IB.geqrf!(copy(A), zeros(T, k), ws, default)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        for (_, tv) in vector_variants(zeros(T, k)), (_, Av) in matrix_variants(A)
            r, tau = IB.geqrf!(Av, tv, ws, default)
            @test bits_equal(collect(r), expected) && bits_equal(collect(tau), scalars)
        end
        r, tau = IB.geqrf!(copy(A), zeros(T, k), view(ws, 3:length(ws)), default)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        # The explicit blocked form: the bits of the composition written with
        # the public kernels, for every layout of A.
        b = IB.blocked_geqrf(T)
        wsb = geqrf_ws(T, m, n, b)
        bexp, bscal = copy(A), zeros(T, k)
        qr_blocked_oracle!(bexp, bscal, b.nb, b.update, b.solve, b.panel, b.crossover)
        for (_, Av) in matrix_variants(A)
            r, tau = IB.geqrf!(Av, zeros(T, k), wsb, b)
            @test bits_equal(collect(r), bexp) && bits_equal(tau, bscal)
        end
        # The vectorized composition: its own bits, the same for every
        # layout, and the reference without a workspace.
        fast = IB.vectorized_geqrf(T)
        @test fast.norm === IB.default_algorithm(IB.nrm2, zeros(T, k))
        wsf = geqrf_ws(T, m, n, fast)
        expected, scalars = IB.geqrf!(copy(A), zeros(T, k), wsf, fast)
        for (_, Av) in matrix_variants(A)
            r, tau = IB.geqrf!(Av, zeros(T, k), wsf, fast)
            @test bits_equal(collect(r), expected) && bits_equal(tau, scalars)
        end
        r, tau = IB.geqrf!(copy(A), zeros(T, k), fast)
        @test bits_equal(r, expected) && bits_equal(tau, scalars)
        # The blocked form: the bits of the composition written with the
        # public kernels for every block width and inner algorithm, and
        # the bits of the panel alone when one block covers the columns.
        for nb in unique((1, 3, 8, max(k, 1))), (update, solve, panel) in blocked_algorithms(T),
            crossover in (0, 5)

            alg = IB.Blocked(nb, update, solve, panel; crossover)
            expected, scalars = copy(A), zeros(T, k)
            qr_blocked_oracle!(expected, scalars, nb, update, solve, panel, crossover)
            r, tau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, alg), alg)
            @test bits_equal(r, expected) && bits_equal(tau, scalars)
            # One block over all the columns is the panel alone for n <= m;
            # with more columns than rows, as in the shapes (1, 5) with
            # nb = 8, the columns beyond the rows take the application of
            # the block, which the oracle above checks.
            if crossover >= k || (nb >= n && n <= m)
                p, ptau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, panel), panel)
                @test bits_equal(r, p) && bits_equal(tau, ptau)
            end
        end
    end
end

@testitem "geqrf!: zero tails and real diagonals" tags = [:structured] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2602)
    for T in (Float64, ComplexF32)
        # A column whose tail is zero with a real diagonal gives tau = 0
        # and leaves the column; a complex diagonal is made real by a
        # reflector with a nonempty or an empty tail.
        A = test_randn(rng, T, 5, 4)
        A[3:5, 2] .= zero(T)
        A[2, 2] = T(1.5)
        # The second column after the first reflector has a nonzero tail in
        # general; build the case on an identity-like first column instead.
        B = test_randn(rng, T, 5, 4)
        B[2:5, 1] .= zero(T)
        B[1, 1] = T(2)
        for alg in (IB.Reference(), IB.default_algorithm(IB.geqrf!, B, zeros(T, 4)))
            r, tau = IB.geqrf!(copy(B), zeros(T, 4), geqrf_ws(T, 5, 4, alg), alg)
            @test iszero(tau[1]) && r[1, :] == B[1, :] && r[1, 1] == T(2)
        end
        if T <: Complex
            C = test_randn(rng, T, 5, 4)
            C[2:5, 1] .= zero(T)
            C[1, 1] = T(2, 1)
            r, tau = IB.geqrf!(copy(C), zeros(T, 4))
            @test !iszero(tau[1]) && iszero(imag(r[1, 1])) && real(r[1, 1]) == -abs(C[1, 1])
            # An empty tail with a complex diagonal: the last column of a
            # square matrix.
            D = test_randn(rng, T, 3, 3)
            r, tau = IB.geqrf!(copy(D), zeros(T, 3))
            @test iszero(imag(r[3, 3]))
        end
    end
end

@testitem "geqrf!: infinite and overflowing columns" tags = [:structured] setup = [TestUtils, GeqrfCases] begin
    const IB = InnerBLAS
    # An infinite element or an overflow of alpha - beta makes the scalar of
    # the reflector zero, and one alpha - beta can make it one; the
    # composition with reference inner algorithms multiplies every element
    # of the tail, as the reference does, and gives its bits.
    composed = IB.Unblocked(IB.Reference(), IB.Reference(), IB.Reference())
    # The sign and payload of a NaN are unspecified.
    same(a, b) = bits_equal(a, b; nan_bits=false)
    for T in (Float64, ComplexF64), A in ([1 1; Inf 2; 3 1], [1e308 1; -1e308 2; 3 1],
                                          [0.375 1; 0.5 2])
        A = T.(A)
        expected, scalars = IB.geqrf!(copy(A), zeros(T, 2), IB.Reference())
        r, tau = IB.geqrf!(copy(A), zeros(T, 2), composed)
        @test same(r, expected) && same(tau, scalars)
        # One block covers the columns, so Blocked gives the bits of its panel.
        B = IB.Blocked(2, IB.Reference(), IB.Reference(), composed)
        r, tau = IB.geqrf!(copy(A), zeros(T, 2), geqrf_ws(T, size(A)..., B), B)
        @test same(r, expected) && same(tau, scalars)
    end
end

@testitem "geqrf!: finite norm with overflowing reflector subtraction" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    ref = IB.Reference()
    panel = IB.Unblocked(ref, ref, ref)
    for T in (Float16, Float32, Float64, ComplexF16, ComplexF32, ComplexF64)
        R = real(T)
        # The columns (3,4) and (4+3i,12i) have exact norms 5 and 13.
        complex_case = T <: Complex
        scale = ldexp(one(R), exponent(floatmax(R)) - (complex_case ? 3 : 2))
        magnitude = (complex_case ? 13 : 5) * scale
        for sign in (-1, 1)
            alpha = complex_case ? T(4sign, 3) : T(3sign)
            tail = complex_case ? T(0, 12) : T(4)
            A = reshape(T[alpha * scale, tail * scale], 2, 1)
            beta = -sign * magnitude
            @test isfinite(magnitude) && all(isfinite, A)
            @test abs(big(real(A[1])) - big(beta)) > big(floatmax(R))
            for alg in (ref, panel, IB.Blocked(2, ref, ref, panel))
                ws = geqrf_ws(T, 2, 1, alg)
                F, tau = IB.geqrf!(copy(A), zeros(T, 1), ws, alg)
                @test F[1] == beta
                @test isinf(real(only(tau))) && iszero(F[2])
                @test_throws ArgumentError qr_certificate(A, F, tau)

                # Positive scaling leaves H unchanged. Restore only R, then
                # reconstruct the original large column in exact rational arithmetic.
                F, tau = IB.geqrf!(A ./ R(2), zeros(T, 1), ws, alg)
                F[1] *= R(2)
                @test F[1] == beta
                c = qr_certificate(A, F, tau)
                tol = 8 * Rational{BigInt}(eps(R))
                @test only(c.residual2) <= tol^2 * only(c.column2)
                @test c.orthogonality2 <= tol^2
            end
        end
    end
end

@testitem "geqrf!: a priori bounds for one real column" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    for T in (Float16, Float32, Float64)
        u = Rational{BigInt}(eps(T)) / 2
        # Exercise both ends of the proven range, adjacent significands, and
        # mixed signs. Exact rational reconstruction keeps checker error out.
        for e in -2:2, alpha in (T(0.5), nextfloat(T(1)), T(-2)),
            x in (T(-0.5), prevfloat(T(1)), T(2))
            A = reshape(T[ldexp(alpha, e), ldexp(x, e)], 2, 1)
            F, tau = IB.geqrf!(copy(A), zeros(T, 1), IB.Reference())
            c = qr_certificate(A, F, tau)
            @test only(c.residual2) <= (6u)^2 * only(c.column2)
            @test c.orthogonality2 <= qr_column_bounds(T, 2).defect^2
        end
        lengths = T === Float64 ? (1:64) : (2, 3, 7, 32, 63, 64)
        ref = IB.Reference()
        panels = IB.is_blas_type(T) ?
                 (ref, IB.vectorized_geqrf(T), IB.Unblocked(IB.Nrm2Sequential{4,3}(), ref, ref)) :
                 (ref,)
        for q in lengths, e in (-2, 2), sparse in (false, true), alg in panels
            entries = (T(-0.5), nextfloat(T(1)), prevfloat(T(-1)), T(2))
            x = [sparse && i != q ? zero(T) : ldexp(entries[mod1(i, 4)], e) for i in 1:q]
            A = reshape([ldexp(T(-1.5), e); x], :, 1)
            F, tau = IB.geqrf!(copy(A), zeros(T, 1), alg)
            # Apply the stored reflector to R in exact arithmetic. Its Gram
            # defect has rank one, so a dense rational matrix is unnecessary.
            S = Rational{BigInt}
            beta, t = S(F[1]), S(only(tau))
            v = [one(S); S.(F[2:end])]
            residual = (-beta * t) .* v .- S.(vec(A))
            residual[1] += beta
            column2 = sum(abs2, S.(A))
            bounds = qr_column_bounds(T, q+1)
            g = bounds.diagonal
            @test (1 - g)^2 * column2 <= beta^2 <= (1 + g)^2 * column2
            @test sum(abs2, residual) <= (6u)^2 * column2
            vv = sum(abs2, v)
            @test abs(t^2 * vv - 2t) * vv <= bounds.defect
        end
    end
end

@testitem "geqrf!: a priori bounds for one complex column" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    S = Complex{Rational{BigInt}}
    for R in (Float16, Float32, Float64)
        T = Complex{R}
        u = Rational{BigInt}(eps(R)) / 2
        # With zero tail a nonreal diagonal still needs a phase reflector.
        for q in (0, 4), alpha in (T(0), T(-2), T(0, 1), T(-1, 2))
            A = reshape([alpha; zeros(T, q)], :, 1)
            F, tau = IB.geqrf!(copy(A), zeros(T, 1), IB.Reference())
            c = qr_certificate(A, F, tau)
            if isreal(alpha)
                @test iszero(only(c.residual2)) && iszero(c.orthogonality2)
            else
                bounds = qr_column_bounds(T, q+1)
                @test only(c.residual2) <= (14u)^2 * only(c.column2)
                @test c.orthogonality2 <= bounds.defect^2
            end
        end
        ref = IB.Reference()
        panels = IB.is_blas_type(T) ?
                 (ref, IB.vectorized_geqrf(T), IB.Unblocked(IB.Nrm2Sequential{4,3}(), ref, ref)) :
                 (ref,)
        for q in 1:64, sparse in (false, true), e in (-2, 2), alg in panels
            components = (T(-0.5, 2), T(0, -1), T(nextfloat(one(R)), prevfloat(one(R))), T(1, 0))
            diagonals = (T(-2, 0.5), T(0.5, -2), T(0, 1), T(0), T(-1, 0))
            alpha = diagonals[mod1(q, length(diagonals))]
            x = [sparse && i != q ? zero(T) : components[mod1(i, 4)] for i in 1:q]
            A = reshape([alpha; x] .* ldexp(one(R), e), :, 1)
            F, tau = IB.geqrf!(copy(A), zeros(T, 1), alg)
            v = [one(S); S.(F[2:end])]
            beta, t = S(F[1]), S(only(tau))
            # Q*R uses tau; applying Q' to a column uses its conjugate.
            residual = (-beta * t) .* v .- S.(vec(A))
            residual[1] += beta
            column2 = sum(abs2, S.(A))
            bounds = qr_column_bounds(T, q+1)
            g = bounds.diagonal
            @test isreal(beta) && (1-g)^2 * column2 <= abs2(beta) <= (1+g)^2 * column2
            @test sum(abs2, residual) <= (14u)^2 * column2
            vv = sum(abs2, v)
            defect = abs(abs2(t) * vv - 2real(t)) * vv
            @test defect <= bounds.defect
            if q <= 4
                # Cross-check the rank-one formula by forming the full Gram matrix.
                cert = qr_certificate(A, F, tau)
                @test cert.orthogonality2 == defect^2
                @test only(cert.residual2) == sum(abs2, residual)
            end
        end
    end
end

@testitem "geqrf!: a priori bounds for trailing reflector updates" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    # Compare sqrt(error2) <= a*sqrt(column2) + b without rounding a root.
    function within(error2, column2, a, b)
        cross = error2 - a^2 * column2 - b^2
        return cross <= 0 || cross^2 <= 4a^2 * column2 * b^2
    end
    ref = IB.Reference()
    for R in (Float16, Float32, Float64), T in (R, Complex{R})
        real_case = T === R
        S = real_case ? Rational{BigInt} : Complex{Rational{BigInt}}
        eta = nextfloat(zero(R))
        for m in (real_case ? (2, 8, 17, 65) : (1, 2, 8, 17, 65))
            E, B = qr_update_bounds(T, m)
            a = [isodd(i) ? prevfloat(R(2)) : R(-0.5) for i in 1:m]
            x = real_case ? a : complex.(a, reverse(a))
            # Repeated columns exercise cancellation; tiny columns isolate
            # the absolute allowance. Nine trailing columns reach group remainders.
            Y = hcat(x, -x, fill(T(eta), m), zeros(T, m),
                     [isodd(i) ? -eta : R(8) for i in 1:m],
                     [R(mod(i*j, 11) - 5) / 4 for i in 1:m, j in 1:4])
            real_case || (Y[:, 5:end] .*= im)
            A = hcat(x, Y)
            scalar = IB.Unblocked(ref, ref, ref)
            panels = IB.is_blas_type(T) ? (scalar, IB.vectorized_geqrf(T)) : (scalar,)
            bounds = qr_column_bounds(T, m)
            D, construction = bounds.defect, bounds.reconstruction
            for alg in panels, stride in (1, 2), gap in (m == 65 ? (1, 17) : (1,))
                # Separate active rows across norm blocks and SIMD groups. Rows
                # outside the support may be arbitrarily large in a trailing column.
                height = 1 + gap*(m - 1)
                rows = 1:gap:height
                storage = zeros(T, stride*height, size(A, 2))
                F = view(storage, 1:stride:stride*height, :)
                F[:, 2:end] .= floatmax(R)
                F[rows, :] .= A
                tau = zeros(T, 1)
                IB.geqrf!(view(F, :, 1:1), tau, alg)
                t = only(tau)
                v = [one(S); S.(F[rows[2:end], 1])]
                # Observe the whole first update before later reflectors reuse its storage.
                IB.reflect_columns!(IB.reflect_product(alg.product), alg.update, IB.layout(F),
                                    F, 1, height, 2, size(F, 2), -conj(t))
                if gap > 1
                    unused = setdiff(1:height, rows)
                    @test all(iszero, F[unused, 1])
                    @test all(==(floatmax(R)), F[unused, 2:end])
                    beta = S(F[1, 1])
                    residual = (-beta * S(t)) .* v - S.(x)
                    residual[1] += beta
                    @test sum(abs2, residual) <= construction^2 * sum(abs2, S.(x))
                    vv = sum(abs2, v)
                    @test abs(abs2(S(t))*vv - 2real(S(t))) * vv <= D
                end
                for j in axes(Y, 2)
                    y = S.(Y[:, j])
                    exact = y - (conj(S(t)) * sum(conj.(v) .* y)) .* v
                    @test within(sum(abs2, S.(F[rows, j+1]) - exact), sum(abs2, y), E, B)
                end
            end
            # Only one reflector acts on a real two-row or a complex one-row matrix.
            m == (real_case ? 2 : 1) || continue
            for alg in (ref, panels...)
                F, tau = IB.geqrf!(copy(A), zeros(T, m), alg)
                c = qr_certificate(A, F, tau)
                @test c.orthogonality2 <= D^2
                @test c.residual2[1] <= construction^2 * c.column2[1]
                for j in 2:size(A, 2)
                    @test within(c.forward2[j], c.column2[j], E, B)
                    @test within(c.residual2[j], c.column2[j], (1+D)*E+D, (1+D)*B)
                end
            end
        end
    end
end

@testitem "geqrf!: input bounds for successive reflectors" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    R = Rational{BigInt}
    # The pivot norms are rational in these examples. The oracle starts
    # from the input alone and checks every range before producing a budget.
    function input_bounds(A, T)
        m, n = size(A)
        real_case = T <: Real
        S = real_case ? R : Complex{R}
        u = R(eps(real(T))) / 2
        Y = S.(A)
        errors = zeros(R, n)
        P = one(R)
        variation = one(R)
        for j in 1:min(n, real_case ? m-1 : m)
            a = Y[j:end, j]
            e = errors[j]
            if isreal(first(a)) && all(iszero, @view(a[2:end]))
                # Cancellation in exact QR can also produce a zero tail.
                # Only an exact input column certifies the identity branch.
                iszero(e) || return nothing
                continue
            end
            l2 = sum(abs2, a)
            L = isqrt(numerator(l2)) // isqrt(denominator(l2))
            @assert L^2 == l2
            iszero(real(first(a))) && return nothing
            eligible = any(-2:2) do exponent
                s = R(2)^exponent
                all(a) do x
                    all(real_case ? (x,) : reim(x)) do part
                        (iszero(part) && iszero(e)) || s/2+e <= abs(part) <= 2s-e
                    end
                end
            end
            eligible && e < L || return nothing
            p = length(a)
            bounds = qr_column_bounds(T, p)
            g, D = bounds.diagonal, bounds.defect
            gd = g+u*(1+g)
            V = real_case ? (1+u)^2/((1-u)*(1-g))-1 : (11u+gd)/(1-gd)
            coeff = g/(1-g)+(2u+u^2)*(1+1/(1-g))
            J = (21//10)*coeff+6V+21*e/(L-e)
            E, B = qr_update_bounds(T, p)
            P *= 1+D
            variation *= 1+J
            errors[j] = e+g*(L+e)
            beta = -sign(real(a[1]))*L
            v = [one(S); a[2:end] ./ (a[1]-beta)]
            t = 1-a[1]/beta
            Y[j, j] = beta
            Y[j+1:end, j] .= 0
            for c in j+1:n
                y = view(Y, j:m, c)
                iszero(errors[c]) && all(iszero, y) && continue
                U = isqrt(ceil(BigInt, sum(abs2, y))) + 1
                (U+errors[c])^2 <= 64p || return nothing
                errors[c] += (J+E)*(U+errors[c])+B
                y .-= (conj(t)*sum(conj.(v) .* y)) .* v
            end
        end
        return (; R=Y, errors, P, K=variation-1)
    end
    # The first two active pivots in the wide case are -(1,2,2) and
    # (9/4,3). The tall case takes three nonidentity reflectors.
    wide = [-16 -58 8 0; -32 4 -12 0; -32 16 16 0] .// 16
    tall = [16 -52 11; 32 -8 -90; 32 16 -28; 0 48 16] .// 16
    # A nonreal coefficient in the first reflector and a nonreal final
    # diagonal in the wide case distinguish H from its adjoint.
    cwide = [-8-8im -23-15im 4+2im; -8-8im 7+15im -2+4im] ./ 8
    ctall = [8+8im -20-9im; 8+8im 4+9im; 0 15+15im] ./ 8
    # Extend the same first reflector by zeros. Identical active entries
    # give the next columns exact norms 6 and 15 across several SIMD vectors.
    long = zeros(17, 2)
    long[1:3, 1] .= (1, 2, 2)
    long[:, 2] .= 1.5
    long[1:3, 2] .= (-2.5, -0.5, -0.5)
    clong = zeros(ComplexF64, 33, 2)
    clong[1:3, :] .= ctall
    clong[4:end, 2] .= (15+15im)/8
    # Insert a zero pivot between two active pivots, and keep the final
    # all-zero column of the real matrix as a separate trailing update.
    rankdef = zeros(eltype(wide), 4, 5)
    rankdef[[1,3,4], [1,3,4,5]] = wide
    crankdef = zeros(eltype(cwide), 3, 4)
    crankdef[[1,3], [1,3,4]] = cwide
    @test isnothing(input_bounds(hcat(wide[:,1], wide[:,1]), Float64))
    # All reflectors are identities. Even large finite entries are exact.
    triangular = [32768 -7 5; 0 0 -3; 0 0 -16384]
    ctriangular = triangular + im * [0 1 3; 0 0 -2; 0 0 0]
    for precision in (Float16, Float32, Float64),
        input in (wide, tall, cwide, ctall, long, clong, rankdef, crankdef, triangular, ctriangular)
        T = eltype(input) <: Real ? precision : Complex{precision}
        S = T <: Real ? R : Complex{R}
        A = T.(input)
        budget = input_bounds(A, T)
        if precision === Float16 && (input === tall || input === long || input === clong)
            # The next pivot's margin is narrower than the propagated bound.
            @test isnothing(budget)
            continue
        end
        @test !isnothing(budget)
        isnothing(budget) && continue
        if input === rankdef || input === crankdef
            @test iszero(budget.errors[2])
        elseif input === triangular || input === ctriangular
            @test all(iszero, budget.errors) && budget.P == 1 && iszero(budget.K)
        end
        m, n = size(A)
        panels = precision === Float16 ? (IB.Reference(),) : (IB.Reference(), IB.vectorized_geqrf(T))
        for alg in panels
            F, tau = IB.geqrf!(copy(A), zeros(T, min(m, n)), alg)
            c = qr_certificate(A, F, tau)
            @test c.orthogonality2 <= (budget.P-1)^2
            for j in 1:n
                r = [i <= j ? S(F[i,j]) : zero(S) for i in 1:m]
                @test sum(abs2, r-budget.R[:,j]) <= budget.errors[j]^2
                # Square the residual bound exactly, keeping its single
                # irrational cross term on the other side before squaring.
                b = budget.P * budget.errors[j]
                excess = c.residual2[j] - b^2 - budget.K^2*c.column2[j]
                @test excess <= 0 || excess^2 <= 4b^2 * budget.K^2 * c.column2[j]
            end
        end
    end
end

@testitem "geqrf!: accuracy" tags = [:structured] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(2603)
    worst = WorstRatios()
    shapes = [(n, n) for n in [1:6; random_sizes(rng, 3, 20, 150)]]
    append!(shapes, [(90, 40), (40, 90)])
    # Float16 shapes whose depth times the unit roundoff stays below one.
    half_shapes = [[(n, n) for n in 1:6]; [(12, 12), (20, 8), (8, 20)]]
    for T in (Float32, Float64, ComplexF32, ComplexF64, Float16, ComplexF16),
        (m, n) in (IB.is_blas_type(T) ? shapes : half_shapes)

        A = test_randn(rng, T, m, n)
        k = min(m, n)
        R = reference_type(T)
        default = IB.default_algorithm(IB.geqrf!, A, zeros(T, k))
        b = IB.blocked_geqrf(T)
        algs = IB.is_blas_type(T) ?
               (IB.Reference(), default, IB.vectorized_geqrf(T), b,
                IB.Unblocked(IB.Nrm2Sequential{4,2}(), IB.Vectorized{2,3}(), IB.Reference()),
                IB.Blocked(5, b.update.unpacked, b.solve, IB.vectorized_geqrf(T)),
                IB.Blocked(7, b.update.packed, b.solve, default)) :
               (IB.Reference(), IB.Unblocked(IB.Reference(), IB.Reference(), IB.Reference()),
                IB.Blocked(5, IB.Reference(), IB.Reference(), IB.Reference()))
        for alg in algs
            F, tau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, alg), alg)
            err, scale = qr_residuals(R, A, F, tau)
            D = IB.rounding_depth(IB.geqrf!, alg, T, m, n)
            μ = IB.underflow_weight(IB.geqrf!, alg, T, m, n)
            bound = product_bound(scale, D, complex_factor(T, 1, 0), μ, T)
            @test record!(worst, (T, alg), Float64(maximum(err ./ bound))) <= 1
            # LAPACK, in Float32 for Float16 data, computes the same
            # reflectors up to rounding: the factors agree to a tolerance of
            # the size and the precision, since the matrices are well
            # conditioned.
            Al = lapack_copy(A)
            L, ltau = LinearAlgebra.LAPACK.geqrf!(Al, zeros(eltype(Al), k))
            tolerance = 64 * m * eps(real(T)) * maximum(abs, F)
            @test maximum(abs.(F .- L)) <= tolerance
            @test maximum(abs.(tau .- ltau)) <= 64 * m * eps(real(T))
            # The factorization of LinearAlgebra: its R from the same LAPACK.
            Q = qr(lapack_copy(A))
            Rl = Matrix(Q.R)
            @test maximum(abs.(triu(F)[1:k, :] .- Rl[1:k, :])) <= tolerance
        end
    end
    report(worst, "geqrf!")
end

@testitem "geqrf!: quick paths, workspace and errors" tags = [:structured] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2604)
    for T in (Float64, ComplexF32)
        # An empty matrix returns itself; a 1 × 1 matrix takes a reflector
        # only for a complex diagonal.
        E, P = zeros(T, 0, 3), zeros(T, 0)
        @test IB.geqrf!(E, P) === (E, P)
        one_by_one = fill(T(4), 1, 1)
        @test IB.geqrf!(one_by_one, zeros(T, 1)) == (one_by_one, [zero(T)]) && one_by_one[1] == 4
        m, n = 30, 50
        A = test_randn(rng, T, m, n)
        tau = zeros(T, m)
        fast = IB.vectorized_geqrf(T)
        @test IB.default_algorithm(IB.geqrf!, A, tau) === fast
        @test fast.norm === IB.default_algorithm(IB.nrm2, A[:, 1])
        @test fast.product === IB.default_algorithm(IB.gemv!, A, tau, tau)
        @test fast.update === IB.default_algorithm(IB.gerc!, tau, tau, A)
        @test IB.vectorized_geqrf(Float16) === IB.Reference()
        blocked = IB.blocked_geqrf(T)
        @test blocked isa IB.Blocked && blocked.nb == IB.DEFAULT_QR_NB == 32
        @test blocked.crossover == IB.DEFAULT_QR_CROSSOVER == 64
        @test blocked.update === IB.default_algorithm(IB.gemm!, A, A, A)
        @test blocked.solve === IB.default_algorithm(IB.trmv!, A, tau)
        @test blocked.panel === fast && IB.blocked_geqrf(Float16) === IB.Reference()
        # The workspace: the queries, a short one rejected before any write.
        # The unblocked form uses none.
        @test IB.geqrf_workspace_size(T, m, n) == IB.geqrf_workspace_size(T, m, n, fast) == 0
        # Blocks of 16 columns without a crossover: the buffers of the first
        # block; with the crossover of blocked_geqrf, which exceeds m, the
        # panel's query on the whole matrix.
        nb = 16
        nocross = IB.Blocked(nb, blocked.update, blocked.solve, blocked.panel)
        bbytes = IB.geqrf_workspace_size(T, m, n, nocross)
        @test bbytes >= IB.geqrf_workspace_size(T, m, nb, fast) + nb * nb * sizeof(T) +
                        (n - nb) * nb * sizeof(T)
        @test IB.geqrf_workspace_size(T, m, n, blocked) == IB.geqrf_workspace_size(T, m, n, fast)
        # A crossover is taken by geqrf! alone.
        E3 = Matrix{T}(I, 3, 3)
        @test_throws ArgumentError IB.Blocked(nb, blocked.update, blocked.solve; crossover=-1)
        for (f, b) in ((IB.potrf!, IB.default_algorithm(IB.potrf!, E3)),
                       (IB.getrf!, IB.default_algorithm(IB.getrf!, E3, zeros(Int, 3))))
            crossed = IB.Blocked(b.nb, b.update, b.solve, b.panel; crossover=4)
            err = try
                f === IB.potrf! ? f('L', copy(E3), crossed) : f(copy(E3), zeros(Int, 3), crossed)
            catch e
                e
            end
            @test err isa ArgumentError && occursin("crossover", err.msg)
        end
        @test IB.geqrf_workspace_size(T, m, n, IB.Reference()) == 0
        @test IB.geqrf_workspace_size(T, 0, 0, blocked) == 0
        @test IB.geqrf_workspace_size(T, 3, 1) == 0 && IB.geqrf_workspace_size(T, 0, 0) == 0
        @test_throws ArgumentError IB.geqrf_workspace_size(T, -1, 2)
        # Sizes beyond the range of Int raise the error of the query; the
        # products of the blocked query do not wrap to a small size.
        R = IB.Reference()
        for (m, n, nb) in ((2^31, 2^31, 2^31), (1, 2^61, 1), (2^40, 2^40, typemax(Int)),
                           (2^62, 2^62, 2^62))
            err = try
                IB.geqrf_workspace_size(T, m, n, IB.Blocked(nb, R, R))
            catch e
                e
            end
            @test err isa ArgumentError && occursin("geqrf_workspace_size", err.msg)
        end
        B = copy(A)
        @test_throws ArgumentError IB.geqrf!(B, tau, blocked)
        @test all(iszero, tau) && bits_equal(B, A)
        @test_throws ArgumentError IB.geqrf!(B, tau, zeros(UInt8, bbytes - 1), nocross)
        @test bits_equal(B, A)
        # Errors before any write.
        @test_throws DimensionMismatch IB.geqrf!(B, zeros(T, m - 1))
        @test_throws DimensionMismatch IB.geqrf!(B, zeros(T, n))
        @test_throws ArgumentError IB.geqrf!(B, zeros(Float32 === real(T) ? Float64 : Float32, m))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Vectorized{4,2}())
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Blocked(8, blocked.update, blocked.solve,
                                                                 IB.Vectorized{4,2}()))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Blocked(8, IB.Streaming{4,2}(0),
                                                                 blocked.solve))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Blocked(8, blocked.update,
                                                                 IB.Packed{8,1,6,1}(8, 8, 8)))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Widened{Float64}(IB.Reference()))
        # The inner algorithms compute in the element type: a widened norm,
        # product or update, in the panel or the blocks, is rejected.
        R = IB.Reference()
        for alg in (IB.Unblocked(IB.Widened{Float64}(IB.Reference()), R, R), IB.Unblocked(R, IB.Widened{Float64}(IB.Reference()), R), IB.Unblocked(R, R, IB.Widened{Float64}(IB.Reference())),
                    IB.Blocked(8, IB.Widened{Float64}(IB.Reference()), R, R), IB.Blocked(8, R, IB.Widened{Float64}(IB.Reference()), R),
                    IB.Blocked(8, R, R, IB.Unblocked(R, IB.Widened{Float64}(IB.Reference()), R)))
            @test_throws ArgumentError IB.geqrf!(B, tau, alg)
        end
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Unblocked(IB.Packed{8,1,6,1}(8, 8, 8),
                                                                  fast.product, fast.update))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Unblocked(fast.norm,
                                                                  IB.Widened{Float64}(IB.Reference()),
                                                                  fast.update))
        @test_throws ArgumentError IB.geqrf!(B, tau, IB.Unblocked(fast.norm, fast.product,
                                                                  IB.Nrm2Sequential{4,2}()))
        @test bits_equal(B, A)
        for E in (Int, BigFloat)
            W = Matrix{E}(E <: Integer ? [i == j ? 4 : 1 for i in 1:5, j in 1:5] :
                          real.(A[1:5, 1:5]))
            before = copy(W)
            @test_throws ArgumentError IB.geqrf!(W, zeros(E, 5))
            @test W == before
        end
    end
end

@testitem "geqrf!: allocation, concurrent calls and depth" tags = [:structured, :allocation] setup = [TestUtils, GeqrfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2605)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        M, V, Ws = Matrix{T}, Vector{T}, Vector{UInt8}
        default = IB.default_algorithm(IB.geqrf!, zeros(T, 0, 0), zeros(T, 0))
        @test isempty(allocations(IB.geqrf!, M, V,
                                  typeof(IB.default_algorithm(IB.geqrf!, T))))
        @test isempty(allocations(IB.geqrf!, M, V, Ws))
        @test isempty(allocations(IB.geqrf!, M, V, IB.Reference))
        @test isempty(allocations(IB.geqrf!, M, V, Ws, typeof(default)))
        @test isempty(allocations(IB.geqrf!, M, V, Ws, typeof(IB.vectorized_geqrf(T))))
        @test isempty(allocations(IB.geqrf!, M, V, Ws, typeof(IB.blocked_geqrf(T))))
        @test isempty(allocations(IB.geqrf!, typeof(view(zeros(T, 4, 4), 1:2:3, :)), V, Ws))
        m, n = 100, 80
        A = test_randn(rng, T, m, n)
        ws = zeros(UInt8, IB.geqrf_workspace_size(T, m, n))
        # Each task factors its own copy with its own scalars and workspace.
        call(out) = first(IB.geqrf!(copyto!(out.A, A), out.tau, out.ws))
        @test concurrent_results_match(call, () -> (; A=copy(A), tau=zeros(T, n), ws=copy(ws)),
                                       (A,))
        # The depth: the stated bound per reflector and column.
        for (p, q) in ((0, 3), (3, 0), (1, 1), (5, 9), (9, 5), (64, 70))
            k = min(p, q)
            expected = k == 0 ? 0 : (T <: Complex ? 8 : 4) * k * (p + 4)
            @test IB.rounding_depth(IB.geqrf!, IB.Reference(), T, p, q) == expected
            @test IB.rounding_depth(IB.geqrf!, default, T, p, q) == expected
            @test IB.rounding_depth(IB.geqrf!, IB.vectorized_geqrf(T), T, p, q) == expected
            @test IB.underflow_weight(IB.geqrf!, default, T, p, q) == expected
        end
        @test_throws ArgumentError IB.rounding_depth(IB.geqrf!, IB.Reference(), T, -1, 2)
    end
    @test IB.default_algorithm(IB.geqrf!, zeros(Float16, 2, 2), zeros(Float16, 2)) ===
          IB.Reference()
    @test IB.default_algorithm(IB.geqrf!, zeros(BigFloat, 2, 2), zeros(BigFloat, 2)) ===
          IB.Reference()
    @test IB.default_algorithm(IB.geqrf!, zeros(Float64, 2, 2), zeros(Float32, 2)) ===
          IB.Reference()
end

@testitem "geqrf!: exact residual and orthogonality certificates" tags = [:structured] setup = [TestUtils, GeqrfCases] begin
    const IB = InnerBLAS
    assert_fp_environment()
    for T in (Float16, Float32, Float64, ComplexF16, ComplexF32, ComplexF64)
        for (m, n) in ((0, 0), (0, 3), (3, 0), (1, 3), (3, 1), (5, 3), (3, 5), (6, 6))
            # Dyadic, reproducible, nontrivial real and imaginary components.
            A = [T((mod(3i + 5j, 17) - 8) / 8) for i in 1:m, j in 1:n]
            if T <: Complex
                A .+= [T(im * (mod(7i + 2j, 13) - 6) / 8) for i in 1:m, j in 1:n]
            end
            k = min(m, n)
            b = IB.blocked_geqrf(T)
            algs = IB.is_blas_type(T) ?
                   (IB.Reference(), IB.vectorized_geqrf(T),
                    IB.Unblocked(IB.Nrm2Sequential{4,2}(), IB.Vectorized{2,3}(), IB.Reference()),
                    IB.Blocked(2, b.update.unpacked, b.solve, IB.vectorized_geqrf(T); crossover=0),
                    IB.Blocked(2, b.update.packed, b.solve, IB.vectorized_geqrf(T); crossover=1),
                    IB.Fast(), IB.Fast(; qr_crossover=0)) :
                   (IB.Reference(), IB.Unblocked(IB.Reference(), IB.Reference(), IB.Reference()),
                    IB.Blocked(2, IB.Reference(), IB.Reference(), IB.Reference(); crossover=0))
            for alg in algs
                F, tau = IB.geqrf!(copy(A), zeros(T, k), geqrf_ws(T, m, n, alg), alg)
                c = qr_certificate(A, F, tau)
                @test all(c.residual2 .<= c.bound2)
                @test c.orthogonality2 <= c.orthogonality_bound2
                # Regression budgets are separate from the exact certificates.
                # They require small errors; the certificate alone holds even
                # for inaccurate finite factors and must not be the only check.
                budget = 64 * max(m, 1) * max(k, 1) * Rational{BigInt}(unit_roundoff(T))
                @test c.defect <= budget
                @test all(c.forward2 .<= budget^2 .* c.column2)
            end
        end
        A = zeros(T, 3, 2)
        F, tau = IB.geqrf!(copy(A), zeros(T, 2), IB.Reference())
        c = qr_certificate(A, F, tau)
        @test iszero(c.defect) && all(iszero, c.residual2)
        @test iszero(c.orthogonality2)
        # Subnormal output stores, with an ordinary reflector scale.
        eta = nextfloat(zero(real(T)))
        A = T[1 eta 0; 1 -eta eta]
        F, tau = IB.geqrf!(copy(A), zeros(T, 2), IB.Reference())
        c = qr_certificate(A, F, tau)
        @test all(c.residual2 .<= c.bound2)
        @test c.orthogonality2 <= c.orthogonality_bound2
        # A tiny column can overflow the reciprocal in reflector construction.
        A = reshape(T[0, eta], 2, 1)
        F, tau = IB.geqrf!(copy(A), zeros(T, 1), IB.Reference())
        @test !all(isfinite, F)
        @test_throws ArgumentError qr_certificate(A, F, tau)
    end
    # Reject defects independently: R corruption does not affect orthogonality;
    # reflector corruption can preserve a small residual for a zero matrix.
    A = [1.0 0; 1 1]
    F, tau = IB.geqrf!(copy(A), zeros(2), IB.Reference())
    F[1, 1] += 1
    @test maximum(qr_certificate(A, F, tau).forward2) > 1//10
    c = qr_certificate(zeros(2, 2), zeros(2, 2), [3.0, 0])
    @test all(iszero, c.residual2)
    @test c.orthogonality2 == c.orthogonality_bound2 == 9 && c.defect == 3
end

@testitem "Codegen: geqrf! column reflections avoid gathers" tags = [:codegen, :other] begin
    using InteractiveUtils
    const IB = InnerBLAS
    # Reflector rows and real scalar tails use unordered atomic loads to
    # prevent LLVM from combining separate columns into hardware gathers.
    # Complex tails use ordinary loads. Inspect every unit-stride BLAS-type
    # specialization retained by the calls below or the package image.
    gathers(tt) = count(l -> occursin(r"\bvp?gather", l),
                        split(sprint(io -> code_native(io, tt; debuginfo=:none)), '\n'))
    types = (Float32, Float64, ComplexF32, ComplexF64)
    for T in types, n in (3, 9, 20, 70)
        IB.geqrf!(rand(T, n, n), zeros(T, n))
    end
    checked = Set{DataType}()
    for f in (IB.reflect_width_columns!, IB.reflect_columns!), m in methods(f),
        mi in Base.specializations(m)

        mi isa Core.MethodInstance || continue
        tt = mi.specTypes
        Base.isdispatchtuple(tt) || continue
        ps = tt.parameters
        lay = ps[findfirst(p -> p <: IB.Layout, ps)]
        A = ps[findfirst(p -> p <: AbstractMatrix, ps)]
        lay === IB.UnitStride && eltype(A) in types || continue
        push!(checked, eltype(A))
        @test (tt, gathers(tt)) == (tt, 0)
    end
    @test checked == Set(types)
end

@testitem "geqrf!: long columns in all three norm ranges" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    for R in (Float32, Float64), T in (R, Complex{R})
        S = T <: Real ? Rational{BigInt} : Complex{Rational{BigInt}}
        central, outer = R === Float32 ? (40, 80) : (400, 600)
        for (q, e) in ((65, -central), (127, central), (513, -outer), (1024, outer)),
            alg in (IB.Reference(), IB.vectorized_geqrf(T))
            parts = (R(-0.5), prevfloat(R(1)), R(1.5), R(2))
            component(i) = ldexp(parts[mod1(i, 4)], e)
            A = reshape([T <: Real ? component(i) : complex(component(i), component(i+1))
                         for i in 1:(q+1)], :, 1)
            F, taus = IB.geqrf!(copy(A), zeros(T, 1), alg)
            beta, tau = S(F[1]), S(only(taus))
            v = [one(S); S.(F[2:end])]
            # Q*R and the rank-one Gram defect need only linear storage.
            a = S.(vec(A))
            error = (-beta*tau) .* v - a
            error[1] += beta
            vv = sum(abs2, v)
            bounds = qr_column_bounds(T, q+1)
            g = bounds.diagonal
            @test isreal(beta) && (1-g)^2 * sum(abs2, a) <= abs2(beta) <= (1+g)^2 * sum(abs2, a)
            @test sum(abs2, error) <= bounds.reconstruction^2 * sum(abs2, a)
            @test abs(abs2(tau)*vv - 2real(tau))*vv <= bounds.defect
        end
    end
end

@testitem "geqrf!: compact block error against the exact reflector product" tags = [:structured] begin
    using LinearAlgebra, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(6343)
    # Pairs bound one real component and its absolute error. This evaluates
    # the recurrence in the QR analysis without rounding the bound downward.
    function bound(T, m, k, v, t, c)
        R = real(T)
        u = Rational{BigInt}(eps(R))/2
        eta = Rational{BigInt}(nextfloat(zero(R)))
        function accumulate(n, x, y, z=(0, 0))
            n == 0 && return z
            l = (T <: Real ? 1 : 2)*n
            gamma = (l+2)*u / (1-(l+2)*u)
            a = z[1] + l*x[1]*y[1]
            b = z[2] + l*(x[1]*y[2] + x[2]*y[1] + x[2]*y[2])
            e = b + gamma*(a+b) + (2l+2)*(1+gamma)*eta
            @assert a+e < floatmax(R)
            return (a, e)
        end
        factor = t
        for i in 2:k
            h = accumulate(1, t, accumulate(m-i, v, v), accumulate(1, t, v))
            factor = max.(factor, accumulate(i-1, factor, h))
        end
        W = accumulate(m-k, c, v, accumulate(k, c, v))
        return last(accumulate(k, v, accumulate(k, W, factor), c))
    end
    for T in (Float32, ComplexF64), m in (3, 7)
        k = 3
        S = T <: Real ? Rational{BigInt} : Complex{Rational{BigInt}}
        ref = IB.Reference()
        panel, tau = IB.geqrf!(randn(rng, T, m, k), zeros(T, k), ref)
        tau[2] = 0  # An identity reflector inside a nontrivial block.
        C = randn(rng, T, m, 2)
        V = tril(S.(panel), -1) + Matrix{S}(I, m, k)
        exact = S.(C)
        for i in 1:k
            v = V[:, i]
            exact -= conj(S(tau[i]))*v*(v'*exact)
        end
        component(X) = max(maximum(abs, real.(X)), maximum(abs, imag.(X)))
        d = IB.blocked_geqrf(T)
        # kc = 2 forces several stores in a three-term update.
        packed = IB.Packed{2, 1, 2, 1}(4, 2, 4)
        for alg in (IB.Blocked(k, ref, ref, ref), IB.Blocked(k, packed, d.solve, d.panel))
            A = hcat(panel, C)
            factor = zeros(T, k, k)
            ws = zeros(UInt8, IB.gemm_workspace_size(T, alg.update))
            IB.reflector_factor!(factor, panel, tau, k, m, alg)
            IB.apply_block!(A, 1, k, m, k+2, factor, zeros(T, 2, k), ws, alg)
            for j in axes(C, 2)
                e = bound(T, m, k, (component(V), 0), (component(S.(tau)), 0), (component(S.(C[:, j])), 0))
                @test component(S.(A[:, k+j]) - exact[:, j]) <= e
            end
        end
    end
end

@testitem "geqrf!: reconstruction with an uncertain final pivot sign" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    for T in (Float32, Float64)
        # The first exact reflector sends (3, 4, 1) to (-5, 0, 1).
        # Perturbing either entry changes the sign of the next head.
        for y in (prevfloat(T(4)), T(4), nextfloat(T(4)))
            A = T[3 3 1; 4 y 0; 0 1 1]
            u = Rational{BigInt}(eps(T))/2
            first = qr_column_bounds(T, 3)
            g, D1 = first.diagonal, first.defect
            V = (1+u)^2/((1-u)*(1-g))-1
            J1 = (21//10)*(g/(1-g)+(2u+u^2)*(1+1/(1-g))) + 6V
            E1, B1 = qr_update_bounds(T, 3)
            # Both trailing columns have norm below six at the first step.
            e = 6*(J1+E1)+B1
            @test e < 1//4
            D2 = qr_column_bounds(T, 2).defect
            E2, B2 = qr_update_bounds(T, 2)
            # The active parts after the exact first step have norm below two.
            W = 2+e
            L = (6u*W, (1+D2)*(E2*W+B2)+D2*W)
            for alg in (IB.Reference(), IB.vectorized_geqrf(T))
                F, tau = IB.geqrf!(copy(A), zeros(T, 3), alg)
                cert = qr_certificate(A, F, tau)
                @test cert.orthogonality2 <= ((1+D1)*(1+D2)-1)^2
                for j in 2:3
                    @test cert.residual2[j] <= ((1+D1)*(e+L[j-1])+6J1)^2
                end
            end
        end
    end
end

@testitem "geqrf!: finite complex factors can lose a whole tail" tags = [:structured] setup = [GeqrfCases] begin
    const IB = InnerBLAS
    for R in (Float16, Float32, Float64)
        T = Complex{R}
        s = ldexp(one(R), exponent(floatmax(R)))
        A = reshape(T[complex(zero(R), R(1.5)*s), s], 2, 1)
        F, tau = IB.geqrf!(copy(A), zeros(T, 1), IB.Reference())
        @test all(isfinite, F) && all(isfinite, tau)
        @test iszero(F[2])
        c = qr_certificate(A, F, tau)
        @test only(c.residual2) >= Rational{BigInt}(s)^2
        @test c.orthogonality2 > 1//16
    end
end
