@testitem "floating-point environment check" tags = [:other] setup = [TestUtils] begin
    @test assert_fp_environment() === nothing
    @test InnerBLAS.check_environment() === nothing
    @test InnerBLAS.check_environment(threads=true) === nothing
    old = get_zero_subnormals()
    try
        set_zero_subnormals(true) || @test_skip "flush-to-zero is not settable here"
        if get_zero_subnormals()
            id = Threads.threadid()
            @test_throws ErrorException("check_environment: thread $id flushes subnormals to " *
                                        "zero or does not round Float32 and Float64 to " *
                                        "nearest; the kernels assume gradual underflow and " *
                                        "round-to-nearest") InnerBLAS.check_environment()
            @test_throws ErrorException assert_fp_environment()
            called = Ref(false)
            call(out) = (called[] = true; out)
            @test_throws ErrorException concurrent_results_match(call, () -> zeros(1), ())
            @test !called[]
        end
    finally
        set_zero_subnormals(old)
    end
    @test assert_fp_environment() === nothing
end

@testitem "precision and bounds" tags = [:other] setup = [TestUtils] begin
    @test reference_type(Float32) === Float64
    @test reference_type(Float64) === BigFloat
    @test reference_type(ComplexF32) === ComplexF64
    @test reference_type(ComplexF64) === Complex{BigFloat}
    @test unit_roundoff(Float64) == 2.0^-53
    @test unit_roundoff(ComplexF32) == 2.0f0^-24
    @test smallest_subnormal(Float64) == 2.0^-1074
    u = big(2.0)^-53
    @test gamma_bound(1, Float64) == nextfloat(u / (1 - u))
    @test gamma_bound(10, Float64) == nextfloat(10u / (1 - 10u))
    @test_throws ArgumentError gamma_bound(-1, Float64)
    for T in (Float16, Float32, Float64, ComplexF32, ComplexF64)
        denominator = big(1) << precision(real(T))
        for D in (0, 1, 3, 17, denominator ÷ 2, denominator - 1)
            bound = gamma_bound(D, T)
            exact = D // (denominator - D)
            @test Rational{BigInt}(bound) >= exact
            @test iszero(D) ? iszero(bound) : Rational{BigInt}(prevfloat(bound, 2)) <= exact
        end
    end
    @test_throws ErrorException gamma_bound(2^24, Float32)
    @test complex_factor(Float64, 2.0, 0.5) == 1
    @test complex_factor(ComplexF64, 2.0, 0.5) == sqrt(big(2))
    @test complex_factor(ComplexF64, 2.0 + 1im, 0.5) == 2
    @test library_depth(Float64, 10) == 12
    @test mixed_library_bound(2.0, 5, 10, Float32, Float32) == library_bound(2.0, 5, 10, Float32)
    @test mixed_library_bound(2.0, 5, 10, Float16, Float32) ==
          2 * (gamma_bound(5, Float16) + gamma_bound(12, Float32))
    @test mixed_library_bound(2.0, 5, 10, ComplexF16, ComplexF32) ==
          4 * (gamma_bound(5, ComplexF16) + gamma_bound(23, ComplexF32))
    @test library_depth(ComplexF32, 10) == 23
    # With D u <= 1/2 the underflow term is at most μ η.
    b = product_bound(0.0, 4, 1, 3, Float64)
    @test 3 * big(2.0)^-1075 <= b <= 3 * big(2.0)^-1074
end

@testitem "written FMA reference: Float16 fusion" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    rng = StableRNG(331)
    triples = [(Float16(244), Float16(126), reinterpret(Float16, 0x9138))]
    for _ in 1:10_000
        a, b, c = reinterpret.(Float16, rand(rng, UInt16, 3))
        all(isfinite, (a, b, c)) && push!(triples, (a, b, c))
    end
    for (a, b, c) in triples
        # Float64 has enough precision for this Float16 fused reference.
        expected = Float16(fma(Float64(a), Float64(b), Float64(c)))
        @test isequal(fma_dot_written(c, a, b), expected)
        @test isequal(fma_dot_written(complex(c, c), a, complex(b, b)),
                      complex(expected, expected))
        @test isequal(fma_dot_written(complex(c, c), complex(a, a), b),
                      complex(expected, expected))
        @test isequal(fma_axpy_written(a, b, c), expected)
        @test isequal(fma_axpy_written(a, complex(b, b), complex(c, c)),
                      complex(expected, expected))
        @test isequal(fma_axpy_written(complex(a, a), b, complex(c, c)),
                      complex(expected, expected))
        # A complex scale fuses the second product into the rounded first one
        # with the same `fma`; with zero imaginary parts the real part is the
        # rounded product and the imaginary part the signed zero of the sum.
        @test isequal(scale_written(a, b), a * b)
        @test isequal(scale_written(complex(a, zero(a)), complex(b, zero(b))),
                      complex(a * b, InnerBLAS.fma(zero(a), b, a * zero(b))))
        iszero(a) || @test isequal(written_divide(complex(c, b), a), complex(c / a, b / a))
    end
end

@testitem "error ratio and S" tags = [:other] setup = [TestUtils] begin
    @test error_ratio([1.0, 2.0], big.([1.0, 2.0]), big.([0.0, 0.0])) == 0.0
    @test error_ratio([1.0, 2.5], big.([1.0, 2.0]), big.([1.0, 1.0])) == 0.5
    @test error_ratio(1.0, big(2.0), big(0.0)) == Inf
    @test error_ratio(Float64[], BigFloat[], BigFloat[]) == 0.0
    @test_throws DimensionMismatch error_ratio([1.0, 999.0], big.([1.0]), big.([0.0, 0.0]))
    @test_throws DimensionMismatch error_ratio(Float64[], big.([1.0]), big.([0.0]))
    @test_throws DimensionMismatch error_ratio([1.0], big.([1.0]), BigFloat[])
    @test_throws DimensionMismatch error_ratio(ones(2, 2), big.(ones(4)), big.(ones(2, 2)))
    x = [1.0, -2.0]; y = [3.0, 4.0]
    @test abs_dot(x, y) == 11
    @test abs_dot(x, y) isa BigFloat
    A = [1.0 -2.0; -3.0 4.0]
    @test abs_matvec(transpose(A), x) == [7.0, 10.0]
end

@testitem "concurrent calls finish before returning or throwing" tags = [:other] setup = [TestUtils] begin
    for fail_with_exception in (false, true)
        calls = Threads.Atomic{Int}(0)
        completed = Channel{Nothing}(1)
        function call(out)
            id = Threads.atomic_add!(calls, 1) + 1
            if id == 2
                fail_with_exception && error("test task failed")
                out[1] = 1.0
            elseif id == 3
                # Keep one task active after the other has failed.
                sleep(0.1)
                put!(completed, nothing)
            end
            return out
        end
        try
            if fail_with_exception
                @test_throws CompositeException concurrent_results_match(
                    call, () -> zeros(1), (); ntasks=2, repeats=1
                )
            else
                @test !concurrent_results_match(call, () -> zeros(1), (); ntasks=2,
                                                repeats=1)
            end
            @test isready(completed)
        finally
            # Also join the delayed call if the regression check fails.
            take!(completed)
        end
    end
end

@testitem "sizes" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    @test sizes_upto(4, 2) == 0:24
    s = random_sizes(StableRNG(1), 5, 100, 200)
    @test length(s) == 5 && issorted(s) && all(in(100:200), s)
end

@testitem "layout variants" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(2)
    for T in (Float32, Float64, ComplexF32, ComplexF64)
        x = test_randn(rng, T, 7)
        expected = Dict("contiguous" => IB.UnitStride(), "stride 2" => IB.NonUnitStride(),
                        "offset 1" => IB.UnitStride(), "reversed" => IB.NonUnitStride(),
                        "generic" => IB.GenericLayout())
        for (name, v) in vector_variants(x)
            @test collect(v) == x
            @test IB.layout(v) === expected[name]
        end
        A = test_randn(rng, T, 5, 3)
        expected = Dict("contiguous" => IB.UnitStride(), "submatrix" => IB.UnitStride(),
                        "row stride 2" => IB.NonUnitStride(),
                        "generic" => IB.GenericLayout())
        for (name, M) in matrix_variants(A)
            @test collect(M) == A
            @test IB.layout(M) === expected[name]
        end
    end
    # The offset variant does not start where its parent does.
    v = vector_variants(zeros(4))[3].second
    @test pointer(v) == pointer(parent(v)) + sizeof(Float64)
end

@testitem "NaN and guarded buffers" tags = [:other] setup = [TestUtils] begin
    @test all(isnan, nan_filled(Float32, 3))
    z = nan_filled(ComplexF64, 2, 2)
    @test all(c -> isnan(real(c)) && isnan(imag(c)), z)
    g = GuardedBuffer(10; offset=3)
    ws = workspace_view(g)
    @test length(ws) == 10
    @test ws isa InnerBLAS.Workspace
    @test guards_intact(g)
    fill!(ws, 0x00)
    @test guards_intact(g)
    g.storage[g.first - 1] = 0x00
    @test !guards_intact(g)
    # Offsets 0:align-1 give every address residue.
    for o in (0, 1, 63, 127)
        @test UInt(pointer(workspace_view(GuardedBuffer(8; offset=o)))) % 128 == o
    end
    @test_throws ArgumentError GuardedBuffer(8; offset=128)
end

@testitem "bitwise comparison" tags = [:other] setup = [TestUtils] begin
    @test bits_equal(1.0, 1.0)
    @test !bits_equal(0.0, -0.0)
    @test !bits_equal(1.0, 1.0f0)
    @test bits_equal(NaN, NaN)
    @test !bits_equal(NaN, reinterpret(Float64, reinterpret(UInt64, NaN) | 1))
    @test bits_equal(NaN, -NaN; nan_bits=false)
    @test bits_equal([1.0 + 2im, -0.0im], [1.0 + 2im, -0.0im])
    @test !bits_equal([1.0 + 2im, -0.0im], [1.0 + 2im, 0.0im])
    @test !bits_equal([1.0, 2.0], [1.0, 2.0, 3.0])
    @test bits_equal(1 // 2, 1 // 2) && !bits_equal(1 // 2, 2 // 4 + 1 // 4)
    @test bits_equal(big"1.5", big"1.5") && !bits_equal(big"1.5", big"1.25")
    # A number type with fields compares component by component: the value,
    # then the partials of the tuple field, in order.
    struct TwoPartials <: Real
        value::Float64
        partials::NTuple{2,Float64}
    end
    a = TwoPartials(1.0, (2.0, -0.0))
    @test components(a) === (1.0, 2.0, -0.0)
    @test components(ComplexF32(1, 2)) === (1.0f0, 2.0f0)
    @test components(3 // 4) === (3, 4)
    @test components(Complex{TwoPartials}(a, a)) === (1.0, 2.0, -0.0, 1.0, 2.0, -0.0)
    @test bits_equal(a, TwoPartials(1.0, (2.0, -0.0)))
    @test !bits_equal(a, TwoPartials(1.0, (2.0, 0.0)))
    @test !bits_equal(a, TwoPartials(-1.0, (2.0, -0.0)))
    n = TwoPartials(NaN, (NaN, 1.0))
    @test bits_equal(n, n) && !bits_equal(n, TwoPartials(-NaN, (NaN, 1.0)))
    @test bits_equal(n, TwoPartials(-NaN, (NaN, 1.0)); nan_bits=false)
    @test !bits_equal(n, TwoPartials(NaN, (NaN, 2.0)); nan_bits=false)
    @test bits_equal([a, n], [a, n])
end

@testitem "agreement up to rounding" tags = [:other] setup = [TestUtils] begin
    @test !rounding_close(Float16[0 NaN; 0 0], Float16[1 NaN; 2 3], 257)
    x = [1.0, -2.0, 4.0]
    @test rounding_close(x, x .* (1 + 8eps()), 1)
    @test !rounding_close(x, x .* (1 + 200eps()), 1)
    @test rounding_close(x, x .* (1 + 200eps()), 100)
    # Equal NaN and equal untouched elements agree; a NaN in one result does not.
    @test rounding_close([NaN, 17.0], [NaN, 17.0], 1)
    @test !rounding_close([NaN, 17.0], [0.0, 17.0], 1) && !rounding_close([0.0], [NaN], 1)
    @test !rounding_close([1.0, 2.0], [1.0], 1)
    # The bound is absolute for a reference below one, and takes the epsilon
    # of the real type of the elements.
    @test rounding_close([1.0f-3 + 2im], [1.0f-3 + 2.0000002f0im], 1)
    @test rounding_close(1.0e-15, 0.0, 1) && !rounding_close(1.0e-9 + 0im, 1.0e-3, 1)
    @test rounding_close(Int[3, 4], Int[3, 4], 0) && !rounding_close(Int[3, 4], Int[3, 5], 0)
    # The largest dimension of the arrays of a tuple of operands.
    @test rounding_close(x, x .* (1 + 200eps()), ('N', 0.5, zeros(3, 90), zeros(0)))
    @test !rounding_close(x, x .* (1 + 200eps()), ('N', 0.5, zeros(3, 2)))
end

@testitem "poison values and integer reference types" tags = [:other] setup = [TestUtils] begin
    @test isnan(poison_value(Float16)) && poison_value(Float16) isa Float16
    @test poison_value(ComplexF32) === ComplexF32(NaN, NaN)
    @test poison_value(Int32) === typemin(Int32)
    @test poison_value(UInt8) === UInt8(0)
    @test poison_value(Rational{Int16}) === typemin(Int16) // Int16(1)
    @test poison_value(Complex{Int64}) === Complex(typemin(Int64), typemin(Int64))
    @test bits_equal(poison_filled(Float32, 2, 3), nan_filled(Float32, 2, 3))
    @test bits_equal(poison_filled(Float32, 2, 3), fill(NaN32, 2, 3))
    @test poison_filled(Int16, 4) == fill(typemin(Int16), 4)
    @test reference_type(Int8) === reference_type(UInt32) === Int128
    @test reference_type(Int64) === reference_type(UInt128) === BigInt
    @test reference_type(Rational{Int32}) === Rational{Int128}
    @test reference_type(Complex{Int64}) === Complex{BigInt}
    @test to_reference(Int32[1, -2]) == Int128[1, -2]
    @test to_reference(typemax(Int64)) isa BigInt
end

@testitem "storage bound" tags = [:other] setup = [TestUtils] begin
    # With the storage type equal to the compute type and no storage
    # rounding, the bound is the product bound.
    for T in (Float32, Float64, ComplexF32)
        @test storage_bound(2.5, 7, 2, 3, T, T; roundings=0) ==
              product_bound(2.5, 7, 2, 3, T)
    end
    # A storage rounding adds at least u_T S and at least η_T / 2.
    for (C, T) in ((Float32, Float16), (Float64, Float32), (Float64, Float16))
        base = storage_bound(1.0, 4, 1, 0, C, T; roundings=0)
        one_rounding = storage_bound(1.0, 4, 1, 0, C, T)
        two_roundings = storage_bound(1.0, 4, 1, 0, C, T; roundings=2)
        @test one_rounding - base >= unit_roundoff(T) + smallest_subnormal(T) / 2
        @test two_roundings - one_rounding >= unit_roundoff(T) + smallest_subnormal(T) / 2
        @test base < one_rounding < two_roundings
        @test one_rounding isa real(promote_type(reference_type(C), reference_type(T)))
    end
    @test storage_bound([1.0, 2.0], 4, 1, 0, Float32, Float16) ==
          [storage_bound(1.0, 4, 1, 0, Float32, Float16),
           storage_bound(2.0, 4, 1, 0, Float32, Float16)]
    @test_throws ArgumentError storage_bound(1.0, 4, 1, 0, Float32, Float16; roundings=-1)
end

@testitem "storage bound: propagated underflow" tags = [:other] setup = [TestUtils] begin
    # Check the factors separately at S=0: a relative allowance cannot hide
    # a missing multiplier of either source of absolute error.
    for (C, T) in ((Float32, Float16), (ComplexF32, ComplexF16))
        R = real(reference_type(C))
        gc, gs = gamma_bound(17, C), gamma_bound(3, T)
        v = T <: Complex ? sqrt(R(2)) : one(R)
        expected = (1 + gc) * (1 + gs) / 2 *
                   (R(5) * R(smallest_subnormal(C)) + 3v * R(smallest_subnormal(T)))
        @test storage_bound(0, 17, 2, 5, C, T; roundings=3) == expected
        @test expected > (1 + gc) / 2 * 5 * R(smallest_subnormal(C)) +
                         (1 + gs) / 2 * 3v * R(smallest_subnormal(T))
        # A running product with intermediate stores and cancellation. The
        # exact reference includes products that underflow in compute C.
        for multiplier in (1, 3, 5), sign in (-1, 1)
            ec, et = smallest_subnormal(C), smallest_subnormal(T)
            pairs = [(C(et), C(multiplier / 2)), (C(ec), C(0.5)),
                     (C(et), C(sign / 2)), (C(-et), C(multiplier / 2))]
            if T <: Complex
                pairs = [(a * C(1 + im), b) for (a, b) in pairs]
            end
            exact = zero(Complex{Rational{BigInt}})
            scale = zero(BigFloat)
            y = zero(T)
            for (a, b) in pairs
                exact += Complex{Rational{BigInt}}(a) * Complex{Rational{BigInt}}(b)
                scale += abs(Complex{BigFloat}(a)) * abs(Complex{BigFloat}(b))
                y = T(C(y) + a * b)
            end
            error = abs(Complex{BigFloat}(y) - Complex{BigFloat}(exact))
            bound = storage_bound(scale, 16, 2, 32, C, T; roundings=length(pairs))
            @test error <= bound
        end
    end
end

@testitem "allocation check" tags = [:other, :allocation] setup = [TestUtils] begin
    function sum_loop(x)
        s = zero(eltype(x))
        @inbounds for i in eachindex(x)
            s += x[i]
        end
        return s
    end
    @test isempty(allocations(sum_loop, Vector{Float64}))
    @test !isempty(allocations(n -> zeros(n), Int))
end

@testitem "concurrent calls" tags = [:other] setup = [TestUtils] begin
    x = collect(1.0:100.0)
    call(out) = (out .= 2 .* x; out)
    @test concurrent_results_match(call, () -> zeros(100), (x,))
    # A call that writes a shared input is detected.
    shared = zeros(3)
    bad(out) = (shared[1] += 1; out)
    @test !concurrent_results_match(bad, () -> zeros(1), (shared,); ntasks=2, repeats=1)
end

@testitem "exceptional-value classes" tags = [:other] setup = [TestUtils] begin
    @test value_class(1.0) === :finite
    @test value_class(-Inf32) === :neginf
    @test value_class(Inf) === :posinf
    @test value_class(NaN) === :nan
    @test value_class(complex(Inf, NaN)) === (:posinf, :nan)
    @test classes_match([1.0, Inf, NaN], big.([2.0, Inf, -NaN]))
    @test !classes_match([Inf], [-Inf])
    @test !classes_match([NaN], [Inf])
    @test !classes_match([complex(1.0, Inf)], [complex(1.0, 2.0)])
    @test !classes_match([1.0], [1.0, 2.0])
    c = exceptional_copies([1.0, 2.0, 3.0])
    @test length(c) == 9
    @test count(v -> any(isnan, v), c) == 3
    @test all(v -> count(!isfinite, v) == 1, c)
    z = exceptional_copies(ComplexF32[1, 2])
    @test length(z) == 12 && eltype(z) == Vector{ComplexF32}
    @test any(v -> isinf(imag(v[2])) && isfinite(real(v[2])), z)
    @test isempty(exceptional_copies(Float64[]))
    @test length(exceptional_copies(ones(2, 3))) == 9
    chosen = exceptional_copies(ones(3, 3); positions=(3, 7, 3))
    @test length(chosen) == 6
    @test all(count(!isfinite, A) == 1 && all(isfinite, A[[1, 2, 4, 5, 6, 8, 9]])
              for A in chosen)
end

@testitem "report of error ratios" tags = [:other] setup = [TestUtils] begin
    w = WorstRatios()
    @test record!(w, ("dot", Float64), 0.25) == 0.25
    record!(w, ("dot", Float64), 0.125)
    record!(w, ("dot", Float32), 0.5)
    @test w.ratios[("dot", Float64)] == 0.25
    text = report(w, "test")
    @test occursin("Float32", text) && occursin("0.25", text)
end
