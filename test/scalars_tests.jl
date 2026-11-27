# Conversion of scalar arguments at the entry points: a real scalar to
# `real(T)` and a complex one to `T`, where `T` is the promotion of the array
# element types. A kernel called with an unconverted scalar gives the same bits
# as one called with the converted scalar.

@testitem "scalar conversion" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    @test IB.compute_type(zeros(Float32, 2), zeros(Float64, 2)) === Float64
    @test IB.compute_type(zeros(3, 3), zeros(ComplexF32, 3), zeros(ComplexF64, 3)) ===
          ComplexF64
    @test IB.convert_scalar(:k, :α, Float32, 0.1) === 0.1f0
    @test IB.convert_scalar(:k, :α, ComplexF32, 0.1) === 0.1f0
    @test IB.convert_scalar(:k, :α, ComplexF32, 0.1 + 2im) === ComplexF32(0.1, 2)
    @test IB.convert_scalar(:k, :α, Float64, 2 + 0im) === 2.0
    @test IB.convert_scalar(:k, :α, Float64, big"0.1") === 0.1
    @test IB.convert_scalar(:k, :α, Float64, 3) === 3.0
    @test IB.convert_scalar(:k, :α, BigFloat, 0.5) isa BigFloat
    @test_throws ArgumentError IB.convert_scalar(:k, :α, Float64, 1.0 + 1e-300im)
    @test_throws InexactError IB.convert_scalar(:k, :α, Int, 0.5)
    @test IB.check_output_type(:k, ComplexF64, zeros(ComplexF32, 1)) === nothing
    @test_throws ArgumentError IB.check_output_type(:k, ComplexF64, zeros(1))
end

@testitem "entry points compute with converted scalars" tags = [:other] setup = [TestUtils] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(20)
    x = test_randn(rng, Float32, 9)
    y0 = test_randn(rng, Float32, 9)
    A = test_randn(rng, Float32, 9, 9)
    y = copy(y0)
    z = copy(y0)
    IB.axpy!(0.1, x, y)
    IB.axpy!(0.1f0, x, z)
    @test bits_equal(y, z)
    y = copy(y0)
    z = copy(y0)
    IB.gemv!('T', big"0.3", A, x, 1 // 3, y)
    IB.gemv!('T', 0.3f0, A, x, Float32(1 // 3), z)
    @test bits_equal(y, z)
    # A real scalar for complex data stays real. `2 + 0im` is converted to a
    # complex scalar with a zero imaginary part, whose products with the zero
    # part are exact for finite data, so it gives the same values here.
    xc = test_randn(rng, ComplexF64, 9)
    yc0 = test_randn(rng, ComplexF64, 9)
    y = copy(yc0)
    z = copy(yc0)
    w = copy(yc0)
    IB.axpy!(2, xc, y)
    IB.axpy!(2.0, xc, z)
    IB.axpy!(2 + 0im, xc, w)
    @test bits_equal(y, z)
    @test bits_equal(w, z)
    # The quick path uses the converted β.
    y = copy(y0)
    IB.gemv!('N', 0, A, x, 0.1, y)
    @test bits_equal(y, 0.1f0 .* y0)
    # The α == 0 test is made after conversion.
    y = copy(y0)
    @test IB.axpy!(big"1e-400", nan_filled(Float32, 9), y) === y
    @test bits_equal(y, y0)
end

@testitem "unsupported scalar and output types" tags = [:other] setup = [TestUtils] begin
    using StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(21)
    x = test_randn(rng, Float64, 4)
    y = test_randn(rng, Float64, 4)
    A = test_randn(rng, Float64, 4, 4)
    @test_throws ArgumentError IB.axpy!(1.0im, x, y)
    @test_throws ArgumentError IB.gemv!('N', 1.0im, A, x, 0.0, y)
    @test_throws ArgumentError IB.gemv!('N', 1.0, A, x, 2.0im, y)
    @test_throws ArgumentError IB.gemv!('N', 1.0, complex.(A), x, 0.0, y)
    @test_throws ArgumentError IB.axpy!(1.0, complex.(x), y)
    # The checks do not depend on the sizes: an empty y raises as well.
    @test_throws ArgumentError IB.gemv!('N', 1.0im, zeros(0, 0), Float64[], 0.0, Float64[])
    # A complex scalar with a zero imaginary part is accepted for real data.
    z = copy(y)
    IB.axpy!(2.0 + 0im, x, z)
    @test z == 2.0 .* x .+ y
    # Error messages name the kernel and the argument.
    err = try
        IB.gemv!('N', 1.0, A, x, 2.0im, y)
    catch e
        e
    end
    @test occursin("gemv!", err.msg) && occursin("β", err.msg)
end

@testitem "scale_output! evaluation and allocation" tags = [:other, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    # A complex β on complex data uses the fixed fma form of `scale`.
    β = 0.3 - 0.7im
    y = [1.1 + 2.3im, -0.4 + 1e-3im]
    expected = [complex(fma(-imag(β), imag(v), real(β) * real(v)),
                        fma(imag(β), real(v), real(β) * imag(v))) for v in y]
    for alg in (IB.Reference(), IB.Vectorized{8,1}())
        z = copy(y)
        IB.scale_output!(alg, z, β, 2)
        @test bits_equal(z, expected)
        # A real β multiplies each component once.
        z = copy(y)
        IB.scale_output!(alg, z, 0.5, 2)
        @test bits_equal(z, 0.5 .* y)
        @test isempty(allocations(IB.scale_output!, typeof(alg), Vector{ComplexF64},
                                  ComplexF64, Int))
    end
end

@testitem "Vectorized update quick paths validate element types" tags = [:other] setup = [TestUtils] begin
    const IB = InnerBLAS
    alg = IB.Vectorized{4,1}()
    # A zero coefficient must not bypass the algorithm's type restrictions.
    # Rounding this Float64 beta to Float32 before multiplication changes y.
    β = 1.0 + 2.0^-24
    for n in (0, 1, 8)
        x = fill(NaN, n)
        y = fill(nextfloat(1.0f0), n)
        expected = fill(nextfloat(nextfloat(1.0f0)), n)
        @test bits_equal(IB.axpby!(0, x, β, copy(y), IB.Reference()), expected)
        @test bits_equal(IB.axpby!(0, x, β, copy(y)), expected)
        for b in (0, 1, β)
            out = copy(y)
            @test_throws ArgumentError IB.axpby!(0, x, b, out, alg)
            @test bits_equal(out, y)
        end
        @test_throws ArgumentError IB.axpy!(0, x, copy(y), alg)
        @test_throws ArgumentError IB.copy!(copy(y), x, alg)
    end
    for n in (0, 3)
        x = fill(1, n)
        for α in (0, 1, 2)
            @test_throws ArgumentError IB.scal!(α, copy(x), alg)
        end
        @test_throws ArgumentError IB.swap!(copy(x), copy(x), alg)
        @test_throws ArgumentError IB.fill!(copy(x), 0, alg)
    end
end

@testitem "arrays with element types that are not concrete" tags = [:other] setup = [TestUtils] begin
    # The compute type, the accumulator type and the scalar conversion derive
    # from the element types, and Base gives `zero(Number) === 0`, so these
    # arrays would compute in Int. Every entry point raises an ArgumentError
    # before it reads or writes anything. An isbits-union array would
    # otherwise take the vector path of a BLAS type.
    const IB = InnerBLAS
    # Each abstract type with the concrete type of the values stored in it.
    for (T, S) in ((Number, Float64), (Real, Float64), (AbstractFloat, Float64),
                   (Complex, ComplexF64), (Union{Float32,Float64}, Float32),
                   (Union{ComplexF32,ComplexF64}, ComplexF64),
                   (Union{Int,Float64}, Float64), (Any, Float64))
        x = Vector{T}(S[1, 2, 3])
        y = Vector{T}(S[1, 2, 3])
        x0, y0 = copy(x), copy(y)
        z = zeros(3)
        A = Matrix{T}(S[1 0 0; 0 1 0; 0 0 1])
        @test_throws ArgumentError IB.dotc(x, y)
        @test_throws ArgumentError IB.dotu(x, z)
        @test_throws ArgumentError IB.dot(z, y)
        @test_throws ArgumentError IB.axpy!(0.5, z, y)
        @test_throws ArgumentError IB.axpy!(0.5, x, z)
        @test_throws ArgumentError IB.axpby!(0.5, x, 2.0, y)
        @test_throws ArgumentError IB.scal!(0.5, x)
        @test_throws ArgumentError IB.nrm2(x)
        @test_throws ArgumentError IB.asum(x)
        @test_throws ArgumentError IB.iamax(x)
        @test_throws ArgumentError IB.copy!(y, z)
        @test_throws ArgumentError IB.copy!(z, x)
        @test_throws ArgumentError IB.swap!(x, y)
        @test_throws ArgumentError IB.fill!(x, 0.5)
        @test_throws ArgumentError IB.rot!(x, y, 0.6, 0.8)
        @test_throws ArgumentError IB.gemv!('N', 0.5, A, z, 0.0, y)
        @test_throws ArgumentError IB.gemv!('N', 0.5, ones(3, 3), x, 0.0, z)
        @test_throws ArgumentError IB.gemv!('T', 0.5, ones(3, 3), z, 0.0, y)
        D, C = ones(3, 3), zeros(3, 3)
        A0 = copy(A)
        for alpha in (0.0, 1.0)
            for f in (IB.ger!, IB.geru!, IB.gerc!)
                @test_throws ArgumentError f(alpha, x, z, C)
                @test_throws ArgumentError f(alpha, z, y, C)
                @test_throws ArgumentError f(alpha, z, z, A)
            end
            @test_throws ArgumentError IB.gemm!('N', 'N', alpha, A, D, 1.0, C)
            @test_throws ArgumentError IB.gemm!('N', 'N', alpha, D, A, 1.0, C)
            @test_throws ArgumentError IB.gemm!('N', 'N', alpha, D, D, 1.0, A)
            for f in (IB.syrk!, IB.herk!)
                @test_throws ArgumentError f('L', 'N', alpha, A, 1.0, C)
                @test_throws ArgumentError f('L', 'N', alpha, D, 1.0, A)
            end
            @test_throws ArgumentError IB.trsm!('L', 'L', 'N', 'N', alpha, A, C)
            @test_throws ArgumentError IB.trsm!('R', 'L', 'N', 'N', alpha, D, A)
        end
        @test isequal(A, A0) && iszero(C)
        @test_throws ArgumentError IB.gemm!('N', 'N', 0.0, Matrix{T}(undef, 0, 0),
                                           zeros(0, 0), 1.0, zeros(0, 0))
        # The check comes first, so empty arrays raise it as well.
        @test_throws ArgumentError IB.dotc(T[], T[])
        @test_throws ArgumentError IB.fill!(T[], 0.5)
        @test isequal(x, x0) && isequal(y, y0) && iszero(z)
    end
    # Explicit Vectorized algorithms accept only the four concrete BLAS types.
    u = Union{Float32,Float64}[1f0, 2f0]
    @test_throws ArgumentError IB.check_vectorized(:fill!, u)
    @test IB.check_vectorized(:fill!, zeros(2)) === nothing
    # Concrete mixed element types are unchanged.
    @test IB.dotc(Float32[1, 2], [3.0, 4.0]) === 11.0
    @test IB.nrm2(BigFloat[3, 4]) == 5
end

@testitem "the fma of the kernels rounds once" tags = [:other] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    # The correctly rounded Float16 value of the exact sum s, ties to even,
    # and Inf from the overflow threshold floatmax + ulp/2 = 65520.
    function rounds_correctly(r::Float16, s::BigFloat)
        abs(s) >= 65520 && return r == copysign(Inf16, s)
        isfinite(r) || return false
        d = abs(big(r) - s)
        for q in (prevfloat(r), nextfloat(r))
            isfinite(q) || continue
            dq = abs(big(q) - s)
            dq < d && return false
            dq == d && isodd(reinterpret(UInt16, r)) && return false
        end
        return true
    end
    rng = StableRNG(77)
    finite16() = (v = reinterpret(Float16, rand(rng, UInt16)); isfinite(v) ? v : finite16())
    setprecision(BigFloat, 256) do
        ok = true
        for _ in 1:200_000
            a, b, c = finite16(), finite16(), finite16()
            s = big(a) * big(b) + big(c)
            iszero(s) && continue
            ok &= rounds_correctly(IB.fma(a, b, c), s)
        end
        @test ok
    end
    # Base rounds twice here and overflows; the exact value 65519.999 is below
    # the threshold, so the kernels give floatmax(Float16).
    a, b, c = Float16(4.03125), Float16(3.96875), floatmax(Float16)
    @test IB.fma(a, b, c) === floatmax(Float16)
    @test IB.dot(Float16[c, a], Float16[1, b]) === floatmax(Float16)
    @test IB.axpy!(a, Float16[b], Float16[c]) == [floatmax(Float16)]
    # Other types are Base.fma.
    @test IB.fma(0.1, 0.2, 0.3) === fma(0.1, 0.2, 0.3)
    @test IB.fma(0.1f0, 0.2f0, 0.3f0) === fma(0.1f0, 0.2f0, 0.3f0)
end

@testitem "outputs that cannot hold the compute type" tags = [:other] begin
    const IB = InnerBLAS
    # Raised at entry: the kernels would otherwise raise an InexactError after
    # writing some elements, and rot! could leave a pair half rotated.
    x = [1.0, 2.0, 2.5, 4.0]
    for S in (Int, Int8, Bool, Rational{Int})
        y = S[1, 0, 1, 1]
        y0 = copy(y)
        z = S[0, 1, 0, 0]
        @test_throws ArgumentError IB.axpy!(1.0, x, y)
        @test_throws ArgumentError IB.axpby!(1.0, x, 2.0, y)
        @test_throws ArgumentError IB.axpby!(1.0, x, 0.0, y)
        @test_throws ArgumentError IB.axpby!(0.0, x, 0.5, y)
        @test_throws ArgumentError IB.rot!(copy(x), y, 0.5, 0.0)
        @test_throws ArgumentError IB.rot!(y, copy(x), 0.5, 0.0)
        @test_throws ArgumentError IB.gemv!('N', 1.0, ones(4, 4), x, 0.0, y)
        @test_throws ArgumentError IB.gemv!('N', 0.0, ones(4, 4), x, 0.5, y)
        @test_throws ArgumentError IB.gemv!('T', 1, ones(4, 4), z, 0, y)
        C = reshape(copy(y0), 2, 2)
        C0 = copy(C)
        for alpha in (0.0, 1.0)
            @test_throws ArgumentError IB.gemm!('N', 'N', alpha, ones(2, 2), ones(2, 2), 1.0, C)
            for f in (IB.syrk!, IB.herk!)
                @test_throws ArgumentError f('L', 'N', alpha, ones(2, 2), 1.0, C)
            end
            @test_throws ArgumentError IB.trsm!('L', 'L', 'N', 'N', alpha, ones(2, 2), C)
        end
        @test C == C0
        @test y == y0
    end
    # A narrower integer output for wider integer data.
    @test_throws ArgumentError IB.axpy!(1, [1, 2], Int8[1, 2])
    # Floating-point outputs of another precision only round, and outputs of
    # the compute type or wider are unchanged.
    y = Float32[1, 2, 3, 4]
    @test IB.axpy!(1.0, x, y) == Float32[2, 4, 5.5, 8]
    @test IB.axpy!(1, [1, 2], [1, 2]) == [2, 4]
    @test IB.axpy!(1.0, x, zeros(ComplexF32, 4)) == ComplexF32.(x)
    @test IB.axpy!(1.0, x, zeros(BigFloat, 4)) == x
    @test IB.axpy!(1, Int8[1, 2], [1, 2]) == [2, 4]
    @test IB.gemv!('N', 1, ones(Int, 2, 2), [1, 2], 0, zeros(Int, 2)) == [3, 3]
    @test IB.check_result_type(:k, Float64, zeros(Float16, 1)) === nothing
    @test_throws ArgumentError IB.check_result_type(:k, Float64, zeros(Int, 1))
    @test_throws ArgumentError IB.check_result_type(:k, ComplexF64, zeros(1))
end

@testitem "rounding_depth and underflow_weight check their arguments" tags = [:other] begin
    const IB = InnerBLAS
    R = IB.Reference()
    N = IB.MAX_DEPTH_DIM
    # These reduction depths fit at the largest accepted dimension.
    for T in (Float64, ComplexF64), alg in (R, IB.Vectorized{8,4}())
        for f in (IB.dotc, IB.asum, IB.nrm2)
            @test IB.rounding_depth(f, alg, T, N) > 0
            @test IB.underflow_weight(f, alg, T, N) >= 0
            @test_throws ArgumentError IB.rounding_depth(f, alg, T, N + 1)
            @test_throws ArgumentError IB.rounding_depth(f, alg, T, -1)
        end
    end
    for T in (Float64, ComplexF64)
        @test IB.rounding_depth(IB.gemv!, R, T, 3, N) > 0
        @test IB.underflow_weight(IB.gemv!, R, T, 1.0, 3, N) > 0
        @test_throws ArgumentError IB.rounding_depth(IB.gemv!, R, T, 3, N + 1)
        @test_throws ArgumentError IB.underflow_weight(IB.gemv!, R, T, 1.0, N + 1, 3)
    end
    for (T, factor) in ((Float64, 4), (ComplexF64, 8))
        # With two columns the last representable QR depth has a closed-form row count.
        rows = typemax(Int) ÷ (2 * factor) - 4
        for query in (IB.rounding_depth, IB.underflow_weight)
            @test query(IB.geqrf!, R, T, rows, 2) === Int(2 * factor * (big(rows) + 4))
            @test_throws ArgumentError query(IB.geqrf!, R, T, rows + 1, 2)
            @test_throws ArgumentError query(IB.geqrf!, R, T, N, N)
            @test query(IB.geqrf!, R, T, N, 0) === 0
        end
    end
    for order in ('L', 'R')
        depth(p, q) = IB.rounding_depth(IB.gemm3!, R, ComplexF64, order, 1, p, q, 1)
        @test depth(N - 1, N) === Int(2 * (big(N - 1) + N) + 4)
        @test_throws ArgumentError depth(N, N)
    end
    for solve in (IB.getrs!, IB.potrs!)
        last = (typemax(Int) - 8) ÷ 4
        @test IB.rounding_depth(solve, R, ComplexF64, last) === Int(4 * big(last) + 8)
        @test_throws ArgumentError IB.rounding_depth(solve, R, ComplexF64, last + 1)
        @test_throws ArgumentError IB.rounding_depth(solve, R, ComplexF64, N)
        @test IB.rounding_depth(solve, R, Float64, N) === Int(2 * (big(N) + 1))
    end
    # The scalars are checked as the kernels check them.
    @test_throws ArgumentError IB.underflow_weight(IB.axpy!, R, Float64, 1im, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.scal!, R, Float64, 1im, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.axpby!, R, Float64, 1im, 1.0, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.axpby!, R, Float64, 1.0, 1im, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.rot!, R, Float64, 0.6, 0.8im, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.rot!, R, Float64, 0.6im, 0.8, 3)
    @test_throws ArgumentError IB.underflow_weight(IB.rot!, R, ComplexF64, 0.6im, 0.8, 3)
    @test IB.underflow_weight(IB.axpy!, R, Float64, 2.0 + 0im, 3) == 1
    @test IB.underflow_weight(IB.rot!, R, ComplexF64, 0.6, 0.8im, 3) > 0
end
