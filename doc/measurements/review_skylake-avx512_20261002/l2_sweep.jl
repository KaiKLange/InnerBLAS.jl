using InnerBLAS, Chairmarks, Printf, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
T = Float64
gb(b, bytes) = bytes / minimum(b).time / 1e9
for n in (16384, 50000, 65536)
    x = rand(T, n); y = rand(T, n)
    print(@sprintf("n=%6d dot:", n))
    for (W, U) in ((8,4), (8,8), (16,4), (4,8), (8,2))
        alg = IB.Vectorized{W,U}()
        b = @be IB.dot($x, $y, $alg) seconds=0.2
        print(@sprintf("  {%d,%d} %5.1f", W, U, gb(b, 2n*8)))
    end
    b = @be BLAS.dot($n, $x, 1, $y, 1) seconds=0.2; print(@sprintf("  openblas %5.1f", gb(b, 2n*8)))
    println()
    print(@sprintf("n=%6d axpy:", n))
    for (W, U) in ((8,2), (8,4), (8,8), (16,2), (4,4))
        alg = IB.Vectorized{W,U}()
        b = @be IB.axpy!(0.7, $x, $y, $alg) seconds=0.2
        print(@sprintf("  {%d,%d} %5.1f", W, U, gb(b, 3n*8)))
    end
    b = @be BLAS.axpy!(0.7, $x, $y) seconds=0.2; print(@sprintf("  openblas %5.1f", gb(b, 3n*8)))
    println()
    print(@sprintf("n=%6d copy:", n))
    for (W, U) in ((8,2), (8,4), (8,8), (16,2))
        alg = IB.Vectorized{W,U}()
        b = @be IB.copy!($y, $x, $alg) seconds=0.2
        print(@sprintf("  {%d,%d} %5.1f", W, U, gb(b, 2n*8)))
    end
    b = @be BLAS.blascopy!($n, $x, 1, $y, 1) seconds=0.2; print(@sprintf("  openblas %5.1f", gb(b, 2n*8)))
    println()
    print(@sprintf("n=%6d iamax:", n))
    for (W, U) in ((8,4), (8,8), (16,4), (16,8), (8,2))
        alg = IB.Vectorized{W,U}()
        b = @be IB.iamax($x, $alg) seconds=0.2
        print(@sprintf("  {%d,%d} %5.1f", W, U, gb(b, n*8)))
    end
    b = @be BLAS.iamax($x) seconds=0.2; print(@sprintf("  openblas %5.1f", gb(b, n*8)))
    println()
    print(@sprintf("n=%6d nrm2:", n))
    for (W, U) in ((8,2), (8,4), (16,2), (4,4))
        alg = IB.Vectorized{W,U}()
        b = @be IB.nrm2($x, $alg) seconds=0.2
        print(@sprintf("  {%d,%d} %5.1f", W, U, gb(b, n*8)))
    end
    println()
end
