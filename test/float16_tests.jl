# Float16 and ComplexF16 through the reference kernels. The default
# algorithm of every kernel is `Reference` for these
# types. The checks are those of the other element types: the error against
# the exact result in Float64 with the kernel's depth and underflow weight,
# the library on Float32 copies of the operands with a bound for the two
# precisions (CLAUDE.md, 'Tests'), `β == 0` with a NaN-filled output, every
# layout, and every flag.

@testsetup module HalfCases
export TYPES, SIZES, wide, fused_triple

const TYPES = (Float16, ComplexF16)
# Every size up to 48, three times a vector of 16 Float32 lanes, the width
# that a widening policy takes for Float16 (doc/design.md, section 3).
const SIZES = 0:48

# The Float32 copy of an operand or scalar that the library takes.
wide(::Type{Float16}) = Float32
wide(::Type{ComplexF16}) = ComplexF32
wide(x::AbstractArray{T}) where {T} = wide(T).(x)
wide(a::Number) = wide(typeof(a))(a)

# A product whose fused rounding differs from a Float32 multiply-add rounded
# to Float16: fma(a, b, c) = 30736 exactly rounded, and 30752 through
# Float32 (`arithmetic: promoted Float16 and fused subnormals`).
const fused_triple = (Float16(244), Float16(126), reinterpret(Float16, 0x9138), Float16(30736),
                      Float16(30752))
end

@testitem "Float16: reference level 1" tags = [:other] setup = [TestUtils, HalfCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1601)
    worst = WorstRatios()
    for T in TYPES
        R = reference_type(T)
        scalars = T <: Complex ? (T(0.75), T(-1.25, 0.5)) : (T(0.75), T(-1.25))
        rotations = T <: Complex ? ((real(T)(0.6), T(0.8)), (real(T)(0.6), T(0.48, -0.64))) :
                    ((real(T)(0.6), T(0.8)),)
        for n in [collect(SIZES); random_sizes(rng, 3, 50, 200)]
            x0 = test_randn(rng, T, n)
            y0 = test_randn(rng, T, n)
            xr, yr = to_reference(x0), to_reference(y0)
            # The contiguous layout at every size, every layout at a few.
            layouts = n in (0, 1, 7, 48) ? vector_variants(x0) : vector_variants(x0)[1:1]
            for (lx, x) in layouts, (ly, y) in (n in (0, 1, 7, 48) ? vector_variants(y0) :
                                                vector_variants(y0)[1:1])
                key = (T, lx, ly)
                # dot: exact, and the library on Float32 copies.
                S = abs_dot(x, y)
                for f in (IB.dot, IB.dotc, IB.dotu)
                    r = f(x, y)
                    exact = f(xr, yr)
                    D = IB.rounding_depth(f, IB.Reference(), T, n)
                    μ = IB.underflow_weight(f, IB.Reference(), T, n)
                    bound = product_bound(S, D, complex_factor(T, 1, 0), μ, T)
                    @test record!(worst, (nameof(f), key...), error_ratio(r, exact, bound)) <= 1
                    library = f === IB.dotu && T <: Complex ? BLAS.dotu(wide(x), wide(y)) :
                              dot(wide(x), wide(y))
                    @test record!(worst, (nameof(f), key..., :BLAS),
                                  error_ratio(r, R(library), mixed_library_bound(S, D, n, T, wide(T)))) <= 1
                end
                # axpy!, axpby! and scal!; β == 0 overwrites a NaN-filled y.
                for α in scalars
                    y1 = IB.axpy!(α, x, copy(y))
                    exact = to_reference(α) .* xr .+ yr
                    S = abs(to_reference(α)) .* abs.(xr) .+ abs.(yr)
                    D = IB.rounding_depth(IB.axpy!, IB.Reference(), T, n)
                    μ = IB.underflow_weight(IB.axpy!, IB.Reference(), T, α, n)
                    bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
                    @test record!(worst, (:axpy, key...), error_ratio(y1, exact, bound)) <= 1
                    library = BLAS.axpy!(wide(α), wide(x), wide(y))
                    @test record!(worst, (:axpy, key..., :BLAS),
                                  error_ratio(y1, to_reference(library),
                                              mixed_library_bound(S, D, 1, T, wide(T)))) <= 1
                    for β in (zero(T), scalars[end])
                        yin = iszero(β) ? nan_filled(T, n) : copy(y)
                        y2 = IB.axpby!(α, x, β, yin)
                        exact = to_reference(α) .* xr .+ (iszero(β) ? 0 : to_reference(β) .* yr)
                        S = abs(to_reference(α)) .* abs.(xr) .+
                            (iszero(β) ? 0 : abs(to_reference(β)) .* abs.(yr))
                        D = IB.rounding_depth(IB.axpby!, IB.Reference(), T, n)
                        μ = IB.underflow_weight(IB.axpby!, IB.Reference(), T, α, β, n)
                        bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
                        @test record!(worst, (:axpby, key...), error_ratio(y2, exact, bound)) <= 1
                    end
                    y3 = IB.scal!(α, copy(y))
                    exact = to_reference(α) .* yr
                    D = IB.rounding_depth(IB.scal!, IB.Reference(), T, n)
                    μ = IB.underflow_weight(IB.scal!, IB.Reference(), T, α, n)
                    bound = product_bound(abs.(exact), D, complex_factor(T, α, 0), μ, T)
                    @test record!(worst, (:scal, key...), error_ratio(y3, exact, bound)) <= 1
                end
                # rot!: each output is a sum of two products.
                for (c, s) in rotations
                    x1, y1 = IB.rot!(copy(x), copy(y), c, s)
                    cr, sr = to_reference(c), to_reference(s)
                    ex, ey = IB.rot!(copy(xr), copy(yr), cr, sr)
                    Sx = abs(cr) .* abs.(xr) .+ abs(sr) .* abs.(yr)
                    Sy = abs(cr) .* abs.(yr) .+ abs(sr) .* abs.(xr)
                    D = IB.rounding_depth(IB.rot!, IB.Reference(), T, n)
                    μ = IB.underflow_weight(IB.rot!, IB.Reference(), T, c, s, n)
                    K = complex_factor(T, c, s)
                    @test record!(worst, (:rot, key...),
                                  error_ratio(x1, ex, product_bound(Sx, D, K, μ, T))) <= 1
                    @test record!(worst, (:rot, key...),
                                  error_ratio(y1, ey, product_bound(Sy, D, K, μ, T))) <= 1
                    xb, yb = wide(x), wide(y)
                    BLAS.rot!(n, xb, 1, yb, 1, wide(c), wide(s))
                    @test record!(worst, (:rot, key..., :BLAS),
                                  error_ratio(x1, to_reference(xb),
                                              mixed_library_bound(Sx, D, 2, T, wide(T)))) <= 1
                end
                # asum and nrm2 against the exact values; iamax against the
                # first maximum of the Float16 keys.
                a = IB.asum(x)
                exact = sum(abs ∘ real, xr; init=zero(real(R))) +
                        (T <: Complex ? sum(abs ∘ imag, xr; init=zero(real(R))) : 0)
                D = IB.rounding_depth(IB.asum, IB.Reference(), T, n)
                μ = IB.underflow_weight(IB.asum, IB.Reference(), T, n)
                @test record!(worst, (:asum, key...),
                              error_ratio(a, exact, product_bound(exact, D, 1, μ, T))) <= 1
                r = IB.nrm2(x)
                exact = IB.nrm2(xr)
                D = IB.rounding_depth(IB.nrm2, IB.Reference(), T, n)
                μ = IB.underflow_weight(IB.nrm2, IB.Reference(), T, n)
                @test record!(worst, (:nrm2, key...),
                              error_ratio(r, exact, product_bound(exact, D, 1, μ, T))) <= 1
                @test r isa real(T)
                keys16 = [T <: Complex ? abs(real(v)) + abs(imag(v)) : abs(v) for v in x]
                @test IB.iamax(x) == (n == 0 ? 0 : findfirst(==(maximum(keys16)), keys16))
                # copy!, swap! and fill! move the bits.
                @test bits_equal(IB.copy!(copy(y), x), collect(x))
                xs, ys = IB.swap!(copy(x), copy(y))
                @test bits_equal(xs, collect(y)) && bits_equal(ys, collect(x))
                @test bits_equal(IB.fill!(copy(y), scalars[end]), fill(scalars[end], n))
            end
        end
    end
    report(worst, "Float16 level 1")
end

@testitem "Float16: reference level 2" tags = [:other] setup = [TestUtils, HalfCases, TriangularCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1602)
    worst = WorstRatios()
    for T in TYPES
        R = reference_type(T)
        K2 = T <: Complex ? real(R)(2) : one(real(R))
        scalars = T <: Complex ? (T(0.75), T(-1.25, 0.5)) : (T(0.75), T(-1.25))
        shapes = [[(m, 3) for m in 0:20]; [(3, n) for n in 0:20]; [(0, 0)];
                  collect(zip(random_sizes(rng, 3, 4, 200), random_sizes(rng, 3, 4, 200)))]
        for (m, n) in shapes, trans in ('N', 'T', 'C')
            A0 = trans == 'N' ? test_randn(rng, T, m, n) : test_randn(rng, T, n, m)
            x0 = test_randn(rng, T, n)
            y0 = test_randn(rng, T, m)
            # Every layout at a few shapes, the contiguous one at the others.
            few = (m, n) in ((0, 0), (1, 3), (3, 7), (20, 3), (3, 20))
            for (la, A) in (few ? matrix_variants(A0) : matrix_variants(A0)[1:1]),
                (lx, x) in (few ? vector_variants(x0) : vector_variants(x0)[1:1]),
                α in scalars, β in (zero(T), scalars[end])

                y = iszero(β) ? nan_filled(T, m) : copy(y0)
                y1 = IB.gemv!(trans, α, A, x, β, y)
                yref = iszero(β) ? zeros(R, m) : to_reference(y0)
                exact = IB.gemv!(trans, to_reference(α), to_reference(A), to_reference(x),
                                 to_reference(β), yref)
                S = abs(to_reference(α)) .* abs_matvec(op_matrix(trans, A), x)
                iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(y0)))
                D = IB.rounding_depth(IB.gemv!, IB.Reference(), T, m, n)
                μ = IB.underflow_weight(IB.gemv!, IB.Reference(), T, α, m, n)
                bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
                @test record!(worst, (:gemv, T, trans, la, lx), error_ratio(y1, exact, bound)) <= 1
                if m > 0 && n > 0
                    library = BLAS.gemv!(trans, wide(α), wide(A), wide(x), wide(β),
                                         iszero(β) ? zeros(wide(T), m) : wide(y0))
                    @test record!(worst, (:gemv, T, trans, la, lx, :BLAS),
                                  error_ratio(y1, to_reference(library),
                                              mixed_library_bound(S, D, n, T, wide(T)))) <= 1
                end
            end
            trans == 'N' || continue
            # ger!, geru! and gerc!: every layout at the few shapes.
            for (la, A) in (few ? matrix_variants(A0) : matrix_variants(A0)[1:1]),
                (lx, x) in (few ? vector_variants(y0) : vector_variants(y0)[1:1]),
                α in scalars, (f, conj) in ((IB.ger!, false), (IB.geru!, false), (IB.gerc!, true))

                A1 = f(α, x, x0, copy(A))
                exact = f(to_reference(α), to_reference(x), to_reference(x0), to_reference(A))
                S = abs(to_reference(α)) .* abs.(to_reference(x)) .*
                    transpose(abs.(to_reference(x0))) .+ abs.(to_reference(A))
                D = IB.rounding_depth(f, IB.Reference(), T, m, n)
                μ = IB.underflow_weight(f, IB.Reference(), T, α, m, n)
                bound = product_bound(S, D, complex_factor(T, α, 1), μ, T)
                @test record!(worst, (nameof(f), T, la, lx), error_ratio(A1, exact, bound)) <= 1
                if m > 0 && n > 0
                    library = conj || T <: Real ? BLAS.ger!(wide(α), wide(x), wide(x0), wide(A)) :
                              BLAS.geru!(wide(α), wide(x), wide(x0), wide(A))
                    @test record!(worst, (nameof(f), T, la, lx, :BLAS),
                                  error_ratio(A1, to_reference(library),
                                              mixed_library_bound(S, D, 1, T, wide(T)))) <= 1
                end
            end
        end
        # trsv! and trmv!: every flag, with the residual of the solve.
        for uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
            n in [0, 1, 2, 7, 20, 33, 100, 200]

            A, x0 = triangular_operands(rng, T, uplo, diag, n)
            Mop = op_dense(to_reference, A, uplo, trans, diag)
            xr = to_reference(x0)
            for (lx, x) in (n in (0, 1, 7, 20) ? vector_variants(x0) : vector_variants(x0)[1:1])
                y = IB.trsv!(uplo, trans, diag, A, copy(x))
                yr = to_reference(y)
                S = abs.(Mop) * abs.(yr) + abs.(xr)
                D = IB.rounding_depth(IB.trsv!, IB.Reference(), T, n)
                μ = IB.underflow_weight(IB.trsv!, IB.Reference(), T, n) +
                    (n == 0 ? 0 : maximum(i -> abs(Mop[i, i]), 1:n))
                bound = product_bound(S, D, K2, μ, T)
                @test record!(worst, (:trsv, T, uplo, trans, diag, lx),
                              residual_ratio(xr - Mop * yr, bound)) <= 1
                z = IB.trmv!(uplo, trans, diag, A, copy(x))
                exact = Mop * xr
                Sz = abs.(Mop) * abs.(xr)
                Dz = IB.rounding_depth(IB.trmv!, IB.Reference(), T, n)
                μz = IB.underflow_weight(IB.trmv!, IB.Reference(), T, n)
                @test record!(worst, (:trmv, T, uplo, trans, diag, lx),
                              error_ratio(z, exact, product_bound(Sz, Dz, K2, μz, T))) <= 1
                n == 0 && continue
                # The library on Float32 copies: NaN in the unused triangle
                # is not read by the library either.
                Aw = wide(A)
                L = BLAS.trsv!(uplo, trans, diag, Aw, wide(x))
                Lr = to_reference(L)
                library_residual = K2 * gamma_bound(library_solve_depth(wide(T), n), wide(T)) .*
                                   (abs.(Mop) * abs.(Lr) + abs.(xr))
                @test record!(worst, (:trsv, T, uplo, trans, diag, lx, :BLAS_residual),
                              residual_ratio(xr - Mop * Lr, library_residual)) <= 1
                tol = abs.(inv(Mop)) * (K2 * gamma_bound(D, T) .* S .+ library_residual)
                @test record!(worst, (:trsv, T, uplo, trans, diag, lx, :BLAS),
                              error_ratio(y, Lr, tol)) <= 1
                Z = BLAS.trmv!(uplo, trans, diag, Aw, wide(x))
                @test record!(worst, (:trmv, T, uplo, trans, diag, lx, :BLAS),
                              error_ratio(z, to_reference(Z), mixed_library_bound(Sz, Dz, n, T, wide(T)))) <= 1
            end
        end
    end
    report(worst, "Float16 level 2")
end

@testitem "Float16: reference level 3" tags = [:other] setup = [TestUtils, HalfCases, TrsmCases] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    assert_fp_environment()
    rng = StableRNG(1603)
    worst = WorstRatios()
    for T in TYPES
        R = reference_type(T)
        K2 = T <: Complex ? real(R)(2) : one(real(R))
        scalars = T <: Complex ? (T(0.75), T(-1.25, 0.5)) : (T(0.75), T(-1.25))
        # gemm!: every pair of flags, every rows and columns count up to 12
        # with the other dimensions fixed, and inner dimensions up to 200.
        shapes = [[(m, 5, 4) for m in 0:12]; [(5, n, 4) for n in 0:12]; [(5, 4, k) for k in 0:12];
                  [(7, 6, 200), (3, 3, 150)]]
        for (m, n, k) in shapes, ta in ('N', 'T', 'C'), tb in ('N', 'T', 'C'), α in scalars,
            β in (zero(T), scalars[end])

            A0 = ta == 'N' ? test_randn(rng, T, m, k) : test_randn(rng, T, k, m)
            B0 = tb == 'N' ? test_randn(rng, T, k, n) : test_randn(rng, T, n, k)
            C0 = iszero(β) ? nan_filled(T, m, n) : test_randn(rng, T, m, n)
            few = (m, n, k) in ((0, 5, 4), (3, 5, 4), (5, 3, 4), (5, 4, 7))
            for (la, A) in (few ? matrix_variants(A0) : matrix_variants(A0)[1:1]),
                (lb, B) in (few ? matrix_variants(B0) : matrix_variants(B0)[1:1])

                C = IB.gemm!(ta, tb, α, A, B, β, copy(C0))
                Cref = iszero(β) ? zeros(R, m, n) : to_reference(C0)
                exact = IB.gemm!(ta, tb, to_reference(α), to_reference(A), to_reference(B),
                                 to_reference(β), Cref)
                opA, opB = op_matrix(ta, A), op_matrix(tb, B)
                S = abs(to_reference(α)) .* (abs.(to_reference(collect(opA))) *
                                             abs.(to_reference(collect(opB))))
                iszero(β) || (S .+= abs(to_reference(β)) .* abs.(to_reference(C0)))
                D = IB.rounding_depth(IB.gemm!, IB.Reference(), T, m, n, k)
                μ = IB.underflow_weight(IB.gemm!, IB.Reference(), T, α, m, n, k)
                bound = product_bound(S, D, complex_factor(T, α, β), μ, T)
                @test record!(worst, (:gemm, T, ta, tb, la, lb), error_ratio(C, exact, bound)) <= 1
                if m > 0 && n > 0 && k > 0
                    library = BLAS.gemm!(ta, tb, wide(α), wide(A), wide(B), wide(β),
                                         iszero(β) ? zeros(wide(T), m, n) : wide(C0))
                    @test record!(worst, (:gemm, T, ta, tb, la, lb, :BLAS),
                                  error_ratio(C, to_reference(library),
                                              mixed_library_bound(S, D, k, T, wide(T)))) <= 1
                end
            end
        end
        # syrk! and herk!: both triangles, both flags, k up to 200.
        for herm in (false, true), (n, k) in ((0, 3), (1, 1), (7, 5), (16, 9), (25, 40), (6, 200)),
            uplo in ('U', 'L'), trans in (T <: Complex && herm ? ('N', 'C') : ('N', 'T')),
            β in (zero(T), scalars[end])

            f = herm ? IB.herk! : IB.syrk!
            α = herm ? real(scalars[1]) : scalars[1]
            βf = herm ? real(β) : β
            A = trans == 'N' ? test_randn(rng, T, n, k) : test_randn(rng, T, k, n)
            C0 = test_randn(rng, T, n, n)
            herm && T <: Complex && foreach(i -> (C0[i, i] = real(C0[i, i])), 1:n)
            C = f(uplo, trans, α, A, βf, iszero(β) ? nan_filled(T, n, n) : copy(C0))
            Ar = to_reference(A)
            opA = trans == 'N' ? Ar : (herm ? adjoint(Ar) : transpose(Ar))
            P = herm ? opA * adjoint(opA) : opA * transpose(opA)
            exact = to_reference(α) .* P .+ (iszero(β) ? 0 : to_reference(βf) .* to_reference(C0))
            absA = abs.(opA)
            S = abs(to_reference(α)) .* (absA * transpose(absA))
            iszero(β) || (S .+= abs(to_reference(βf)) .* abs.(to_reference(C0)))
            D = IB.rounding_depth(f, IB.Reference(), T, n, k)
            μ = IB.underflow_weight(f, IB.Reference(), T, α, n, k)
            bound = product_bound(S, D, complex_factor(T, α, βf), μ, T)
            rows(j) = uplo == 'U' ? (1:j) : (j:n)
            for j in 1:n, i in rows(j)
                @test record!(worst, (nameof(f), T, trans),
                              error_ratio(C[i, j], exact[i, j], bound[i, j])) <= 1
            end
            if n > 0 && k > 0
                L = iszero(β) ? zeros(wide(T), n, n) : wide(C0)
                herm && T <: Complex ? BLAS.herk!(uplo, trans, Float32(α), wide(A), Float32(βf), L) :
                BLAS.syrk!(uplo, trans, wide(α), wide(A), wide(βf), L)
                lb = mixed_library_bound(S, D, k, T, wide(T))
                for j in 1:n, i in rows(j)
                    @test record!(worst, (nameof(f), T, trans, :BLAS),
                                  error_ratio(C[i, j], to_reference(L[i, j]), lb[i, j])) <= 1
                end
            end
        end
        # trsm!: every flag, with the residual of the solve.
        for side in ('L', 'R'), uplo in ('U', 'L'), trans in ('N', 'T', 'C'), diag in ('U', 'N'),
            (k, other) in ((0, 3), (1, 1), (2, 5), (5, 2), (9, 7), (17, 3), (40, 2), (100, 2))

            m, n = side == 'L' ? (k, other) : (other, k)
            A, B = trsm_operands(rng, T, side, uplo, diag, m, n)
            Mop = op_triangle(to_reference, A, uplo, trans, diag)
            α = scalars[1]
            X = IB.trsm!(side, uplo, trans, diag, α, A, copy(B))
            (m == 0 || n == 0) && continue
            Xr, αB = to_reference(X), to_reference(α) .* to_reference(B)
            Res, S = side == 'L' ? (αB - Mop * Xr, abs.(Mop) * abs.(Xr) + abs.(αB)) :
                     (αB - Xr * Mop, abs.(Xr) * abs.(Mop) + abs.(αB))
            D = IB.rounding_depth(IB.trsm!, IB.Reference(), T, k)
            μ = IB.underflow_weight(IB.trsm!, IB.Reference(), T, α, k) +
                maximum(i -> abs(Mop[i, i]), 1:k)
            bound = product_bound(S, D, K2, μ, T)
            @test record!(worst, (:trsm, T, side, uplo, trans, diag), residual_ratio(Res, bound)) <= 1
            L = BLAS.trsm!(side, uplo, trans, diag, wide(α), wide(A), wide(B))
            Lr = to_reference(L)
            SL = side == 'L' ? abs.(Mop) * abs.(Lr) + abs.(αB) : abs.(Lr) * abs.(Mop) + abs.(αB)
            library_residual = K2 * gamma_bound(library_solve_depth(wide(T), k), wide(T)) .* (SL)
            RL = side == 'L' ? αB - Mop * Lr : αB - Lr * Mop
            @test record!(worst, (:trsm, T, side, :BLAS_residual),
                          residual_ratio(RL, library_residual)) <= 1
            both = K2 * gamma_bound(D, T) .* S .+ library_residual
            Minv = abs.(inv(Mop))
            tol = side == 'L' ? Minv * both : both * Minv
            @test record!(worst, (:trsm, T, side, :BLAS), error_ratio(X, Lr, tol)) <= 1
        end
    end
    report(worst, "Float16 level 3")
end

@testitem "Float16: the fused rounding on every reference path" tags = [:other] setup = [TestUtils, HalfCases] begin
    using LinearAlgebra
    const IB = InnerBLAS
    # One product per kernel at the overflow threshold of a Float16
    # multiply-add, where a Float32 multiply-add rounded to Float16 differs
    # from the fused result: the outputs hold the fused value, so every
    # path computes with `InnerBLAS.fma`.
    a, b, c, fused, unfused = fused_triple
    @test IB.fma(a, b, c) === fused && Float16(fma(Float32(a), Float32(b), Float32(c))) === unfused
    for T in TYPES
        A, B, C, F = T(a), T(b), T(c), T(fused)
        one_, zero_ = one(T), zero(T)
        # dot: the first term sets the accumulator to c.
        for f in (IB.dot, IB.dotc, IB.dotu)
            @test f([C, A], [one_, B]) === F
        end
        # axpy!, axpby! and the s y term of rot!, fma(s, y, c x).
        @test only(IB.axpy!(A, [B], [C])) === F
        @test only(IB.axpby!(A, [B], one_, [C])) === F
        @test only(first(IB.rot!([C], [B], one(real(T)), A))) === F
        # gemv!: the column product and the row product.
        @test only(IB.gemv!('N', one_, reshape([C, A], 1, 2), [one_, B], zero_, [zero_])) === F
        @test only(IB.gemv!('T', one_, reshape([C, A], 2, 1), [one_, B], zero_, [zero_])) === F
        # ger!: the update of one element.
        for f in (IB.ger!, IB.geru!, IB.gerc!)
            @test only(f(A, [B], [one_], fill(C, 1, 1))) === F
        end
        # gemm!, syrk! and herk!: the inner product with two terms.
        @test only(IB.gemm!('N', 'N', one_, reshape([C, A], 1, 2), reshape([one_, B], 2, 1),
                            zero_, fill(zero_, 1, 1))) === F
        @test only(IB.gemm!('N', 'N', A, fill(B, 1, 1), fill(one_, 1, 1), one_, fill(C, 1, 1))) === F
        # The off-diagonal element of a rank-2 update is c + a b.
        @test IB.syrk!('U', 'N', one_, [C A; one_ B], zero_, fill(zero_, 2, 2))[1, 2] === F
        @test IB.syrk!('L', 'T', one_, [C one_; A B], zero_, fill(zero_, 2, 2))[2, 1] === F
        @test IB.herk!('U', 'N', one(real(T)), [C A; one_ B], zero(real(T)),
                       fill(zero_, 2, 2))[1, 2] === F
        # trsv!, trmv! and trsm!: the substitution of one unknown, with the
        # diagonal 1: x₂ = c - (-a) b.
        L = [one_ zero_; -A one_]
        @test IB.trsv!('L', 'N', 'U', L, [B, C])[2] === F
        @test IB.trsv!('U', 'T', 'U', permutedims(L), [B, C])[2] === F
        @test IB.trmv!('L', 'N', 'U', [one_ zero_; A one_], [B, C])[2] === F
        @test IB.trsm!('L', 'L', 'N', 'U', one_, L, reshape([B, C], 2, 1))[2] === F
        @test IB.trsm!('R', 'U', 'N', 'U', one_, permutedims(L), reshape([B, C], 1, 2))[2] === F
    end
end
