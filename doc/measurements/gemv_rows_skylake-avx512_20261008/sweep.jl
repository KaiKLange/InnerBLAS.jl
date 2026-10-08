# Times the default `gemv!` with `'N'` at every number of rows from 1 to 160,
# with 96 and with 16 columns, and from 480 to 560 with 256 columns, for each
# BLAS type, with `β = 0` and `β = 0.5`, `α = 1` and arrays of their own.
# With `β = 0.5` every size runs the blocks; with `β = 0`, matrices of 1 MiB
# and more take the column form (`GEMV_COLUMNS_BYTES`). Writes tab-separated
# lines: type, β, rows, columns and seconds to 4 digits (Chairmarks, 0.02 s).
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> > after_1.tsv

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
rng = Xoshiro(1)
println("T\tbeta\tm\tn\tseconds")
for T in (Float64, Float32, ComplexF64, ComplexF32), β in (zero(T), T(0.5)),
    (ms, n) in ((1:160, 96), (1:160, 16), (480:560, 256)), m in ms

    A = randn(rng, T, m, n)
    x = randn(rng, T, n)
    y = randn(rng, T, m)
    IB.gemv!('N', one(T), A, x, β, y)
    t = (@b IB.gemv!('N', one(T), A, x, β, y) seconds = 0.02).time
    println(T, '\t', β == 0 ? 0 : 0.5, '\t', m, '\t', n, '\t', round(t; sigdigits = 4))
    flush(stdout)
end
