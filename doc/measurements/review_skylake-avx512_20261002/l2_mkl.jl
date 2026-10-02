using MKL, LinearAlgebra, Chairmarks, Printf
BLAS.set_num_threads(1)
println([basename(l.libname) for l in BLAS.get_config().loaded_libs])
T = Float64
gb(b, bytes) = bytes / minimum(b).time / 1e9
for n in (16384, 50000, 65536, 100000)
    x = rand(T, n); y = rand(T, n)
    b1 = @be BLAS.dot($n, $x, 1, $y, 1) seconds=0.2
    b2 = @be BLAS.axpy!(0.7, $x, $y) seconds=0.2
    b3 = @be BLAS.blascopy!($n, $x, 1, $y, 1) seconds=0.2
    b4 = @be BLAS.iamax($x) seconds=0.2
    b5 = @be BLAS.asum($x) seconds=0.2
    @printf("n=%6d mkl: dot %5.1f axpy %5.1f copy %5.1f iamax %5.1f asum %5.1f GB/s\n", n, gb(b1, 2n*8), gb(b2, 3n*8), gb(b3, 2n*8), gb(b4, n*8), gb(b5, n*8))
end
