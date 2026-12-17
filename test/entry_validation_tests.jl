@testitem "congruence and weighted entry validation" tags = [:compositions] begin
    const IB = InnerBLAS
    A = [1. 0.; 0. 2.]
    U = [1. 0.; 0. 1.]
    ws = zeros(UInt8, 65536)
    for args in ((), (IB.Fast(),), (IB.Reference(),))
        storage = fill(9., 1, 2)
        C = view(storage, [1, 1], :)
        repeated = reshape(view(vec(storage), [1, 1, 2, 2]), 2, 2)
        for f in (IB.sycong!, IB.hecong!), uplo in ('L', 'U'), alpha in (0., 1.),
            dest in (C, repeated)
            @test_throws ArgumentError f(uplo, 'N', 'L', alpha, A, U, 0., dest, ws, args...)
            @test all(==(9.), storage)
        end
        Z = fill(9. + 0im, 2, 2)
        for (f, flag) in ((IB.sy2cong!, 'C'), (IB.he2cong!, 'T')),
            (X, Y) in ((U, complex.(U)), (complex.(U), U))
            @test_throws ArgumentError f('L', flag, 'L', 1., A, X, Y, 0., Z, ws, args...)
            @test all(==(9), Z)
        end
        B = ones(UInt8, 2, 2)
        D = fill(UInt8(7), 2, 2)
        for weights in (Int8[1, 1], Int8[1, -1])
            @test_throws ArgumentError IB.gemmw!('N', 'N', 1, B, weights, B, 0, D, ws, args...)
            @test_throws ArgumentError IB.syrkw!('L', 'N', 1, B, weights, 0, D, ws, args...)
        end
        @test all(==(7), D)
    end
    B = ones(UInt8, 2, 2)
    wide = IB.Widened{Float64}(IB.Reference())
    @test IB.gemmw!('N', 'N', 1, B, Int8[1, -1], B, 0, zeros(Float64, 2, 2), ws, wide) == zeros(2, 2)
    @test_throws ["V", "(3, 2)", "(2, 2)"] IB.sy2cong!(
        'L', 'N', 'L', 1., A, U, ones(3, 2), 0., zeros(2, 2), ws)
    @test_throws ["d", "length 3", "expected 2"] IB.syrkw!(
        'L', 'N', 1., A, ones(3), 0., zeros(2, 2), ws)
end

@testitem "movement uses element assignment" tags = [:contracts] begin
    const IB = InnerBLAS
    for args in ((), (IB.Fast(),), (IB.Reference(),))
        for (a, b) in (("one", "two"), ('a', 'b'))
            x, y = [a], [b]
            IB.swap!(x, y, args...)
            @test x == [b] && y == [a]
            @test IB.copy!(y, x, args...) == [b]
        end
        @test IB.copy!(UInt8[0], Int8[1], args...) == UInt8[1]
    end
end
