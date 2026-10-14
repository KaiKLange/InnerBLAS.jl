# The time of `trsm!` with its default algorithm, without a workspace and with
# one of `trsm_workspace_size` bytes, and of the `trsm!` of a library at one
# thread, for squares and for the panel shapes of blocked factorizations,
# Float64 and ComplexF64, the minimum over samples of one call on restored
# operands (Chairmarks, evals = 1). The library is OpenBLAS, or MKL with the
# argument `mkl`; each runs in its own process.
#
# Usage, from the repository root, pinned to one core:
#   taskset -c 2 julia --project=bench <this file> openblas > trsm_openblas.txt
#   taskset -c 2 julia --project=bench <this file> mkl > trsm_mkl.txt

using InnerBLAS, LinearAlgebra, Random, Chairmarks
ARGS[1] == "mkl" && @eval using MKL
BLAS.set_num_threads(1)
const IB = InnerBLAS

# A triangular matrix of order k with off-diagonal elements of size 1/k and
# a diagonal of modulus 1 to 2: well conditioned, so that the solution stays
# of the size of B and no subnormal numbers occur.
function triangle(rng, T, k, uplo)
    A = randn(rng, T, k, k) ./ k
    foreach(i -> (A[i, i] = 1 + rand(rng)), 1:k)
    return uplo == 'U' ? Matrix(UpperTriangular(A)) : Matrix(LowerTriangular(A))
end

function time_call(f, B0)
    B = copy(B0)
    return (@b copyto!(B, B0) f(_) evals = 1 seconds = 0.5).time
end

rng = Xoshiro(20261005)
println("# backend = $(ARGS[1]), library = $(BLAS.get_config().loaded_libs[1].libname)")
println("# T side uplo trans m n innerblas_seconds innerblas_ws_seconds library_seconds")
flags = (('L', 'L', 'N'), ('L', 'U', 'N'), ('L', 'L', 'T'), ('R', 'U', 'N'), ('R', 'L', 'T'),
         ('R', 'L', 'C'))
shapes = [[(s, s) for s in (8, 16, 32, 64, 128, 256, 512, 1024, 2048)];
          [(64, 1024), (1024, 64), (256, 2048), (2048, 256)]]
for T in (Float64, ComplexF64), (side, uplo, trans) in flags, (m, n) in shapes
    T <: Real && trans == 'C' && continue
    T <: Complex && m == n == 2048 && continue
    k = side == 'L' ? m : n
    A = triangle(rng, T, k, uplo)
    B0 = randn(rng, T, m, n)
    ws = zeros(UInt8, IB.trsm_workspace_size(T, side, m, n))
    ti = time_call(B -> IB.trsm!(side, uplo, trans, 'N', 1.0, A, B), B0)
    tw = time_call(B -> IB.trsm!(side, uplo, trans, 'N', 1.0, A, B, ws), B0)
    tl = time_call(B -> BLAS.trsm!(side, uplo, trans, 'N', one(T), A, B), B0)
    println("$T $side $uplo $trans $m $n $ti $tw $tl")
end
