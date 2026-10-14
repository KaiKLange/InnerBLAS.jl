# Usage: julia --project=bench level1_compare.jl <innerblas|openblas|mkl> [level1|gemv|all]
# The minimum time of one call of the default algorithm or of the library at
# one thread, StableRNG inputs; one line per kernel, type and length.
using LinearAlgebra, Chairmarks, Printf, StableRNGs
backend = ARGS[1]
what = length(ARGS) >= 2 ? ARGS[2] : "all"
backend == "mkl" && (using MKL)
using InnerBLAS
const IB = InnerBLAS
BLAS.set_num_threads(1)
println("backend=", backend, " libs=", [basename(l.libname) for l in BLAS.get_config().loaded_libs], " threads=", BLAS.get_num_threads())

tmin(b) = minimum(b).time  # seconds
function row(name, T, n, secs, bytes, flops)
    @printf("%-8s %-10s %10d %12.1f ns %8.2f GB/s %8.2f GFLOP/s\n", name, T, n, secs*1e9, bytes/secs/1e9, flops/secs/1e9)
end

function level1(T)
    sizes = T <: Complex ? [16, 500, 25_000, 250_000, 4_000_000] : [32, 1000, 50_000, 500_000, 8_000_000]
    for n in sizes
        rng = StableRNG(n)
        x = rand(rng, T, n); y = rand(rng, T, n)
        α = T <: Complex ? T(0.7, -0.3) : T(0.7)
        sz = sizeof(T)
        cf = T <: Complex ? 4 : 1   # real flops per complex fma pair ≈ 4 per element product (2 fma... ) count 2 flops per real element
        if backend == "innerblas"
            b = @be IB.dot($x, $y) seconds=0.3; row("dot", T, n, tmin(b), 2n*sz, 2n*(T<:Complex ? 4 : 1))
            b = @be IB.axpy!($α, $x, $y) seconds=0.3; row("axpy!", T, n, tmin(b), 3n*sz, 2n*(T<:Complex ? 4 : 1))
            b = @be IB.nrm2($x) seconds=0.3; row("nrm2", T, n, tmin(b), n*sz, 2n*(T<:Complex ? 2 : 1))
            b = @be IB.asum($x) seconds=0.3; row("asum", T, n, tmin(b), n*sz, n*(T<:Complex ? 2 : 1))
            b = @be IB.iamax($x) seconds=0.3; row("iamax", T, n, tmin(b), n*sz, n*(T<:Complex ? 2 : 1))
            b = @be IB.scal!($(T <: Complex ? T(0,1) : -one(T)), $x) seconds=0.3; row("scal!", T, n, tmin(b), 2n*sz, n*(T<:Complex ? 6 : 1))
            b = @be IB.copy!($y, $x) seconds=0.3; row("copy!", T, n, tmin(b), 2n*sz, 0)
        else
            b = @be (T <: Complex ? BLAS.dotc($n, $x, 1, $y, 1) : BLAS.dot($n, $x, 1, $y, 1)) seconds=0.3; row("dot", T, n, tmin(b), 2n*sz, 2n*(T<:Complex ? 4 : 1))
            b = @be BLAS.axpy!($α, $x, $y) seconds=0.3; row("axpy!", T, n, tmin(b), 3n*sz, 2n*(T<:Complex ? 4 : 1))
            b = @be BLAS.nrm2($x) seconds=0.3; row("nrm2", T, n, tmin(b), n*sz, 2n*(T<:Complex ? 2 : 1))
            b = @be BLAS.asum($x) seconds=0.3; row("asum", T, n, tmin(b), n*sz, n*(T<:Complex ? 2 : 1))
            b = @be BLAS.iamax($x) seconds=0.3; row("iamax", T, n, tmin(b), n*sz, n*(T<:Complex ? 2 : 1))
            b = @be BLAS.scal!($(T <: Complex ? T(0,1) : -one(T)), $x) seconds=0.3; row("scal!", T, n, tmin(b), 2n*sz, n*(T<:Complex ? 6 : 1))
            b = @be BLAS.blascopy!($n, $x, 1, $y, 1) seconds=0.3; row("copy!", T, n, tmin(b), 2n*sz, 0)
        end
    end
end

function gemv(T)
    shapes = [(16,16), (64,64), (256,256), (1024,1024), (4096,4096), (2^14, 8), (2^18, 8), (8, 2^14), (8, 2^18)]
    for (m, n) in shapes, tr in ('N', 'T')
        rng = StableRNG(m + n)
        A = rand(rng, T, m, n)
        x = rand(rng, T, tr == 'N' ? n : m); y = rand(rng, T, tr == 'N' ? m : n)
        α = T <: Complex ? T(0.7, -0.3) : T(0.7); β = T(-1.3)
        bytes = (m*n + length(x) + 2length(y)) * sizeof(T)
        flops = 2m*n*(T <: Complex ? 4 : 1)
        if backend == "innerblas"
            b = @be IB.gemv!($tr, $α, $A, $x, $β, $y) seconds=0.3
        else
            b = @be BLAS.gemv!($tr, $α, $A, $x, $β, $y) seconds=0.3
        end
        row("gemv$tr", T, m*1000000+n, tmin(b), bytes, flops)
    end
end

if what in ("level1", "all")
    for T in (Float64, Float32, ComplexF64, ComplexF32); level1(T); end
end
if what in ("gemv", "all")
    for T in (Float64, ComplexF64); gemv(T); end
end
