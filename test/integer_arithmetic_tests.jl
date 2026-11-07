# Tests of the integer algorithms `Checked` and `Saturating`: the results of
# `Reference` for every kernel of the contract table without an overflow,
# the overflow of the reductions, updates and products against an exact
# oracle in the order of the reference, the rejected types and kernels, and
# allocation.

@testitem "Checked, Saturating: the results of Reference without an overflow" tags = [:contracts] setup = [
    TestUtils,
] begin
    using LinearAlgebra
    const IB = InnerBLAS
    # Every kernel that takes integers, with integer scalars and small
    # values: the three algorithms give the same results.
    ws() = zeros(UInt8, 1 << 18)
    function cases(T)
        v(n) = T[mod(3i, 7) - 3 for i in 1:n]
        M(m, n) = T[mod(2i + 3j, 9) - 4 for i in 1:m, j in 1:n]
        U4 = Matrix(UpperTriangular(M(4, 4)))
        H = M(4, 4) + M(4, 4)'
        h = T <: Complex ? 1 : T(1)
        return [
            "dot" => alg -> IB.dot(v(9), v(9), alg),
            "dotc" => alg -> IB.dotc(v(9), reverse(v(9)), alg),
            "dotu" => alg -> IB.dotu(v(9), reverse(v(9)), alg),
            "asum" => alg -> IB.asum(v(9), alg),
            "iamax" => alg -> IB.iamax(v(9), alg),
            "axpy!" => alg -> IB.axpy!(T(2), v(9), v(9), alg),
            "axpby!" => alg -> IB.axpby!(T(2), v(9), T(-3), v(9), alg),
            "scal!" => alg -> IB.scal!(T(-2), v(9), alg),
            "axpy_dot!" => alg -> IB.axpy_dot!(T(2), v(9), v(9), reverse(v(9)), alg),
            "rot!" => alg -> IB.rot!(v(9), reverse(v(9)), 2, 3, alg),
            "rot! s" => alg -> IB.rot!(v(9), reverse(v(9)), 2,
                                       T <: Complex ? 3 - 2im : -3, alg),
            "gemv! N" => alg -> IB.gemv!('N', T(2), M(5, 4), v(4), T(-1), v(5), alg),
            "gemv! C" => alg -> IB.gemv!('C', T(2), M(5, 4), v(5), 0, v(4), alg),
            "symv!" => alg -> IB.symv!('U', T(2), M(4, 4), v(4), T(1), v(4), alg),
            "hemv!" => alg -> IB.hemv!('L', h, M(4, 4), v(4), h, v(4), alg),
            "ger!" => alg -> IB.ger!(T(2), v(5), v(4), M(5, 4), alg),
            "gerc!" => alg -> IB.gerc!(T(2), v(5), v(4), M(5, 4), alg),
            "syr!" => alg -> IB.syr!('U', T(2), v(4), M(4, 4), alg),
            "her!" => alg -> IB.her!('L', 2, v(4), H, alg),
            "syr2!" => alg -> IB.syr2!('L', T(2), v(4), reverse(v(4)), M(4, 4), alg),
            "her2!" => alg -> IB.her2!('U', T(2), v(4), reverse(v(4)), H, alg),
            "trmv!" => alg -> IB.trmv!('U', 'C', 'N', U4, v(4), alg),
            "gemm!" => alg -> IB.gemm!('N', 'C', T(2), M(5, 3), M(4, 3), T(-1), M(5, 4), alg),
            "gemmt!" => alg -> IB.gemmt!('U', 'T', 'N', T(2), M(3, 4), M(3, 4), T(1), M(4, 4),
                                         alg),
            "symm!" => alg -> IB.symm!('R', 'L', T(2), M(4, 4), M(5, 4), T(1), M(5, 4), alg),
            "hemm!" => alg -> IB.hemm!('L', 'U', T(2), H, M(4, 3), 0, M(4, 3), alg),
            "syrk!" => alg -> IB.syrk!('L', 'N', T(2), M(4, 3), T(-1), M(4, 4), alg),
            "herk!" => alg -> IB.herk!('U', 'C', 2, M(3, 4), 1, H, alg),
            "syr2k!" => alg -> IB.syr2k!('U', 'N', T(2), M(4, 3), M(4, 3), T(1), M(4, 4), alg),
            "her2k!" => alg -> IB.her2k!('L', 'C', T(2), M(3, 4), M(3, 4), 1, H, alg),
            "trmm! L" => alg -> IB.trmm!('L', 'U', 'N', 'N', T(2), U4, M(4, 3), alg),
            "trmm! R" => alg -> IB.trmm!('R', 'U', 'C', 'U', T(2), U4, M(3, 4), alg),
            "sycong!" => alg -> IB.sycong!('U', 'T', 'L', T(2), M(4, 4), M(4, 3), T(1),
                                           M(3, 3), ws(), alg),
            "hecong!" => alg -> IB.hecong!('L', 'N', 'U', 2, H, M(3, 4), 1, M(3, 3), ws(),
                                           alg),
            "sy2cong!" => alg -> IB.sy2cong!('L', 'T', 'U', T(2), M(4, 4), M(4, 3), M(4, 3),
                                             T(1), M(3, 3), ws(), alg),
            "gemm3!" => alg -> IB.gemm3!('L', 'N', 'N', T(2), M(3, 4), M(4, 4), M(4, 2), T(1),
                                         M(3, 2), ws(), alg),
            "gemmw!" => alg -> IB.gemmw!('N', 'N', T(2), M(3, 4), v(4), M(4, 2), T(1),
                                         M(3, 2), ws(), alg),
            "syrkw!" => alg -> IB.syrkw!('U', 'N', T(2), M(3, 4), v(4), T(1), M(3, 3), ws(),
                                         alg),
            "gemv_batch!" => alg -> IB.gemv_batch!('N', T(2), M(5, 4), M(4, 3), T(1),
                                                   M(5, 3), alg),
            "ger_batch!" => alg -> IB.ger_batch!(T(2), M(5, 2), M(4, 2),
                                                 reshape(M(5, 8), 5, 4, 2), alg),
        ]
    end
    for T in (Int32, Int64, Complex{Int64}), (name, call) in cases(T)
        @testset "$name $T" begin
            expected = call(IB.Reference())
            for alg in (IB.Checked(), IB.Saturating())
                got = call(alg)
                @test got == expected
                @test typeof(got) == typeof(expected)
            end
        end
    end
end

@testitem "Checked, Saturating: overflow in the order of the reference" tags = [:contracts] setup = [TestUtils] begin
    using LinearAlgebra, Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5101)
    # The exact oracle: each product and each sum clamped to Int8, in the
    # order of the reference.
    sat(v) = Int8(clamp(v, typemin(Int8), typemax(Int8)))
    sdot(x, y) = foldl((s, (a, b)) -> sat(Int(s) + Int(sat(Int(a) * Int(b)))), zip(x, y);
                       init=Int8(0))
    for n in (1, 5, 33)
        x = Int8.(rand(rng, -100:100, n))
        y = Int8.(rand(rng, -100:100, n))
        @test IB.dot(x, y, IB.Saturating()) === sdot(x, y)
        products = Int.(x) .* Int.(y)
        inrange(v) = typemin(Int8) <= v <= typemax(Int8)
        if all(inrange, products) && all(inrange, cumsum(products))
            @test IB.dot(x, y, IB.Checked()) == sum(products)
        else
            @test_throws OverflowError IB.dot(x, y, IB.Checked())
        end
        # axpy!: y + α x per element, the product then the sum.
        @test IB.axpy!(3, x, copy(y), IB.Saturating()) ==
              [sat(Int(b) + Int(sat(3 * Int(a)))) for (a, b) in zip(x, y)]
        @test IB.scal!(5, copy(x), IB.Saturating()) == [sat(5 * Int(a)) for a in x]
        @test IB.asum(x, IB.Saturating()) ===
              foldl((s, a) -> sat(Int(s) + Int(sat(abs(Int(a))))), x; init=Int8(0))
    end
    # gemm! with op(A) = A: each element starts from β C[i, j] and takes the
    # terms A[i, p] (α B[p, j]) in increasing p, each product and each sum
    # saturated; with op(A) transposed, the saturated dot product of the
    # reference, then α s + β C.
    column(c, a, b, α, β) = foldl((s, (x, y)) -> sat(Int(s) +
                                                     Int(sat(Int(x) * Int(sat(α * Int(y)))))),
                                  zip(a, b); init=sat(β * Int(c)))
    A = Int8.(rand(rng, -100:100, 7, 9))
    B = Int8.(rand(rng, -100:100, 9, 4))
    C = Int8.(rand(rng, -100:100, 7, 4))
    got = IB.gemm!('N', 'N', 2, A, B, 3, copy(C), IB.Saturating())
    @test got == [column(C[i, j], A[i, :], B[:, j], 2, 3) for i in 1:7, j in 1:4]
    At = permutedims(A)
    got = IB.gemm!('T', 'N', 2, At, B, 3, copy(C), IB.Saturating())
    @test got == [sat(Int(sat(3 * Int(C[i, j]))) + Int(sat(2 * Int(sdot(A[i, :], B[:, j])))))
                  for i in 1:7, j in 1:4]
    @test_throws OverflowError IB.gemm!('N', 'N', 2, A, B, 3, copy(C), IB.Checked())
    # The order decides where a checked product overflows: the column order
    # of op(A) = A adds β C first and forms 100 + 100, where the dot product
    # of op(A) transposed forms 100 - 100 and then adds 100.
    @test_throws OverflowError IB.gemm!('N', 'N', 1, Int8[100 -100], Int8[1; 1;;], 1,
                                        Int8[100;;], IB.Checked())
    @test IB.gemm!('T', 'N', 1, Int8[100; -100;;], Int8[1; 1;;], 1, Int8[100;;],
                   IB.Checked()) == Int8[100;;]
    # gemv! with 'N' takes the column order; syrk! the dot products.
    x = Int8.(rand(rng, -100:100, 9))
    y = Int8.(rand(rng, -100:100, 7))
    @test IB.gemv!('N', 1, A, x, 1, copy(y), IB.Saturating()) ==
          [column(y[i], A[i, :], x, 1, 1) for i in 1:7]
    S = IB.syrk!('U', 'N', 1, A, 0, zeros(Int8, 7, 7), IB.Saturating())
    @test all(S[i, j] == sdot(A[i, :], A[j, :]) for j in 1:7 for i in 1:j)
    # The absolute value of typemin saturates; checked, it overflows.
    @test IB.asum(Int8[-128, 1], IB.Saturating()) === Int8(127)
    @test_throws OverflowError IB.asum(Int8[-128, 1], IB.Checked())
    @test IB.iamax(Int8[1, -128, 127], IB.Saturating()) == 2
    # Complex products saturate each real product and sum of the reference.
    z = Complex{Int8}[100 + 100im, 1 - 1im]
    @test_throws OverflowError IB.dotu(z, z, IB.Checked())
    @test IB.dotu(z, z, IB.Saturating()) isa Complex{Int8}
    # The complex multiply-add converts stored factors to the compute type,
    # so the product of two stored imaginary parts is checked or saturated.
    z = Complex{Int8}(0, 16)
    @test_throws OverflowError IB.fma_dot(zero(Complex{IB.CheckedInt{Int8}}), z, z)
    @test IB.fma_dot(zero(Complex{IB.SaturatingInt{Int8}}), z, z) ===
          Complex{IB.SaturatingInt{Int8}}(-127, 0)
    @test IB.dotu([z], [z], IB.Saturating()) === Complex{Int8}(-127, 0)
    # An unsigned complex product subtracts, which overflows below zero.
    u = Complex{UInt8}[1 + 2im]
    @test_throws OverflowError IB.dotu(u, u, IB.Checked())
    @test IB.dotu(u, u, IB.Saturating()) isa Complex{UInt8}
    # A product in range subtracts the product of the imaginary parts and
    # negates no factor, so an unsigned or a typemin imaginary part gives
    # the exact result.
    u = Complex{UInt8}[3 + 1im]
    for alg in (IB.Checked(), IB.Saturating())
        @test IB.dotu(u, u, alg) === Complex{UInt8}(8 + 6im)
        @test IB.scal!(2 + 1im, copy(u), alg) == Complex{UInt8}[5 + 5im]
        @test IB.axpy!(2 + 1im, u, Complex{UInt8}[10 + 10im], alg) == Complex{UInt8}[15 + 15im]
        @test IB.axpby!(2 + 1im, u, 1 + 1im, Complex{UInt8}[10 + 3im], alg) ==
              Complex{UInt8}[12 + 18im]
        @test IB.gemv!('N', 2 + 1im, reshape(u, 1, 1), u, 1 + 1im,
                       Complex{UInt8}[10 + 3im], alg) == Complex{UInt8}[17 + 33im]
        @test IB.gemm!('N', 'N', 2 + 1im, reshape(u, 1, 1), reshape(u, 1, 1), 1 + 1im,
                       Complex{UInt8}[10 + 3im;;], alg) == Complex{UInt8}[17 + 33im;;]
        @test IB.dotu(Complex{Int8}[1 - 128im], Complex{Int8}[1 + 0im], alg) ===
              Complex{Int8}(1 - 128im)
        # rot! subtracts the products with s in y.
        @test IB.rot!(UInt8[1], UInt8[2], 1, 1, alg) == (UInt8[3], UInt8[1])
        @test IB.rot!(Complex{UInt8}[1 + 1im], Complex{UInt8}[9 + 9im], 9, 1 + 1im, alg) ==
              (Complex{UInt8}[9 + 27im], Complex{UInt8}[79 + 81im])
    end
    # A negative scalar for an unsigned type is a conversion error at the
    # entry, before any write.
    @test_throws InexactError IB.axpy!(-1, UInt8[5], UInt8[3], IB.Saturating())
end

@testitem "Checked, Saturating: the column order of gemm! and gemv! on every width" tags = [:contracts] setup = [
    TestUtils,
] begin
    using Random, StableRNGs
    const IB = InnerBLAS
    rng = StableRNG(5102)
    # The exact oracle of the column order: each element starts from β c and
    # takes a (α b) for each term, each product and sum clamped (saturating)
    # or tested (checked) in exact arithmetic.
    function oracle(T, c, a, b, α, β, saturate)
        lo, hi = BigInt(typemin(T)), BigInt(typemax(T))
        out = false
        step(v) = (lo <= v <= hi || (out = true); saturate ? clamp(v, lo, hi) : v)
        s = step(BigInt(β) * c)
        for (x, y) in zip(a, b)
            t = step(BigInt(α) * y)
            s = step(s + step(BigInt(x) * t))
        end
        return saturate ? T(s) : s % T, out
    end
    for T in (Int8, UInt8, Int16, UInt16, Int32, UInt32, Int64, UInt64, Int128), m in (1, 5, 33),
        k in (1, 4, 9)

        # Small values that rarely overflow and the full range, which often
        # does.
        for full in (false, true)
            draw(dims...) = full ? rand(rng, T, dims...) :
                            T.(rand(rng, (T <: Unsigned ? 0 : -3):3, dims...))
            A, B, C = draw(m, k), draw(k, 2), draw(m, 2)
            α, β = T(2), T(3)
            for saturate in (true, false)
                alg = saturate ? IB.Saturating() : IB.Checked()
                exp = [oracle(T, C[i, j], A[i, :], B[:, j], α, β, saturate) for i in 1:m, j in 1:2]
                if saturate || !any(last, exp)
                    @test IB.gemm!('N', 'N', α, A, B, β, copy(C), alg) == first.(exp)
                    @test IB.gemv!('N', α, A, B[:, 1], β, C[:, 1], alg) == first.(exp[:, 1])
                else
                    @test_throws OverflowError IB.gemm!('N', 'N', α, A, B, β, copy(C), alg)
                end
            end
        end
    end
end

@testitem "Checked, Saturating: rejected types, kernels and allocation" tags = [:contracts, :allocation] setup = [TestUtils] begin
    const IB = InnerBLAS
    for alg in (IB.Checked(), IB.Saturating())
        @test_throws ArgumentError IB.dot([1.0], [2.0], alg)
        @test_throws ArgumentError IB.gemm!('N', 'N', 1, [1.0;;], [1.0;;], 0, [0.0;;], alg)
        @test_throws ArgumentError IB.dot(BigInt[1], BigInt[2], alg)
        @test_throws ArgumentError IB.nrm2([1, 2], alg)
        @test_throws ArgumentError IB.trsv!('U', 'N', 'N', [1 2; 0 1], [1, 2], alg)
        @test_throws ArgumentError IB.potrf!('U', [2 1; 1 2], alg)
        # A narrower output, which the conversion could not hold.
        @test_throws ArgumentError IB.gemm!('N', 'N', 1, [1;;], [1;;], 0, Int8[0;;], alg)
        # The wrappers convert to and from integers by their value.
        I = IB.widened(alg, Int16)
        @test I(7) + I(5) == I(12) && Int16(I(7) * I(-3)) === Int16(-21)
        @test zero(I) < one(I) && abs(I(-4)) == I(4)
        M, V = Matrix{Int}, Vector{Int}
        A = typeof(alg)
        @test isempty(allocations(IB.dot, V, V, A))
        @test isempty(allocations(IB.axpy!, Int, V, V, A))
        @test isempty(allocations(IB.gemv!, Char, Int, M, V, Int, V, A))
        @test isempty(allocations(IB.gemm!, Char, Char, Int, M, M, Int, M, A))
    end
    # Real scalars convert by their value, as for Reference.
    for alg in (IB.Checked(), IB.Saturating()), s in (2.0, 2 // 1)
        @test IB.gemm!('N', 'N', s, [1 2; 3 4], [1 0; 0 1], s, ones(Int, 2, 2), alg) ==
              IB.gemm!('N', 'N', 2, [1 2; 3 4], [1 0; 0 1], 2, ones(Int, 2, 2))
        @test_throws InexactError IB.axpy!(2.5, [1], [1], alg)
    end
    @test IB.dot(Int8[100], Int8[2], IB.Saturating()) === Int8(127)
    @test IB.dot(Int8[-100], Int8[2], IB.Saturating()) === Int8(-128)
    @test IB.dot(Int8[100], Int8[2]) === Int8(-56)
    # Each operation saturates on its own, and the later ones continue from
    # the bound: the result can lie between the bounds and differ from an
    # exact result in range, here 100.
    @test IB.dotu(Int8[100, 100, -100], ones(Int8, 3), IB.Saturating()) === Int8(27)
    @test IB.dotu(Int8[100, 100, -100], ones(Int8, 3), IB.Reference()) === Int8(100)
    @test_throws OverflowError IB.dotu(Int8[100, 100, -100], ones(Int8, 3), IB.Checked())
end
