# The time of `trsv!` and `trmv!` with their default algorithm and of the
# `trsv!` and `trmv!` of a library at one thread, Float64 and ComplexF64, for
# orders from 16 to 4096 and every triangle and transpose flag with a diagonal
# that is read, the minimum over the samples of one call on restored operands
# (Chairmarks, evals = 1). The library is OpenBLAS, or MKL with the argument
# `mkl`; each runs in its own process.
#
# Usage, from the repository root, pinned to one core:
#   taskset -c 2 julia --project=bench <this file> openblas > openblas.txt
#   taskset -c 2 julia --project=bench <this file> mkl > mkl.txt

using InnerBLAS, LinearAlgebra, Random, Chairmarks
ARGS[1] == "mkl" && @eval using MKL
BLAS.set_num_threads(1)
const IB = InnerBLAS

# A triangular matrix of order n with off-diagonal elements of size 1/n and a
# diagonal of modulus 1 to 2: well conditioned, so that the solution stays of
# the size of x.
function triangle(rng, T, n, uplo)
    A = randn(rng, T, n, n) ./ n
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:n)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end

function time_call(f, x0)
    x = copy(x0)
    return (@b copyto!(x, x0) f(_) evals = 1 seconds = 0.3).time
end

rng = Xoshiro(20261006)
println("# backend = $(ARGS[1]), library = $(BLAS.get_config().loaded_libs[1].libname)")
println("# kernel T uplo trans n innerblas_seconds library_seconds")
for kernel in ("trsv!", "trmv!"), T in (Float64, ComplexF64), uplo in ('L', 'U'),
    trans in ('N', 'T', 'C'), n in (16, 64, 256, 1024, 4096)

    T <: Real && trans == 'C' && continue
    A = triangle(rng, T, n, uplo)
    x0 = randn(rng, T, n)
    f, g = kernel == "trsv!" ? (IB.trsv!, BLAS.trsv!) : (IB.trmv!, BLAS.trmv!)
    ti = time_call(x -> f(uplo, trans, 'N', A, x), x0)
    tl = time_call(x -> g(uplo, trans, 'N', A, x), x0)
    println("$kernel $T $uplo $trans $n $ti $tl")
end
