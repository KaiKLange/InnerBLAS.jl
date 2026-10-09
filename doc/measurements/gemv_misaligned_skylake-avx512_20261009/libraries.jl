# Times gemv! with 'N' and trsv! of InnerBLAS and of the BLAS of LinearAlgebra
# (OpenBLAS, or MKL with the argument `mkl`) on matrices of 96 columns, as
# views of the first rows of a matrix whose leading dimension is given.
#
# Usage: taskset -c 2 julia --project=bench <this file> [mkl]

using InnerBLAS, Chairmarks, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
lib = length(ARGS) > 0 ? ARGS[1] : "openblas"
lib == "mkl" && (using MKL; BLAS.set_num_threads(1))
function run(T, m, ld, n)
    A = view(randn(T, ld, n), 1:m, :)
    Ad = randn(T, ld, n)
    x = randn(T, n); y = randn(T, m)
    L = view(Matrix(LowerTriangular(randn(T, ld, ld)) + 4ld * I), 1:m, 1:m)
    b = randn(T, m)
    t1 = minimum(_ -> (@b IB.gemv!('N', one(T), A, x, zero(T), y) seconds = 0.05).time, 1:3)
    t2 = minimum(_ -> (@b BLAS.gemv!('N', one(T), A, x, zero(T), y) seconds = 0.05).time, 1:3)
    t3 = minimum(_ -> (@b IB.trsv!('L', 'N', 'N', L, b) seconds = 0.05).time, 1:3)
    t4 = minimum(_ -> (@b BLAS.trsv!('L', 'N', 'N', L, b) seconds = 0.05).time, 1:3)
    println(rpad("$T m=$m ld=$ld n=$n", 32), "gemv IB ", round(Int, t1*1e9), " $lib ", round(Int, t2*1e9),
            "   trsv IB ", round(Int, t3*1e9), " $lib ", round(Int, t4*1e9))
end
for (T, cases) in ((Float64, ((159,159),(159,160),(160,160),(487,487),(487,488),(488,488))),
                   (Float32, ((481,481),(481,496),(496,496),(159,159),(159,160))))
    for (m, ld) in cases
        run(T, m, ld, 96)
    end
end
