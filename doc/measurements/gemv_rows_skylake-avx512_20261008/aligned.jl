# Times the default `gemv!` with `'N'` for Float64 matrices of 96 columns,
# `β = 0`, as views of the first rows of a matrix whose leading dimension is
# given, so that the columns start at multiples of 64 bytes or not. Prints
# the least of three Chairmarks runs of 0.1 s.
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file>

using InnerBLAS, Chairmarks
const IB = InnerBLAS
function run(m, ld)
    A = view(randn(ld, 96), 1:m, :)
    x = randn(96)
    y = randn(m)
    t = minimum(_ -> (@b IB.gemv!('N', 1.0, A, x, 0.0, y) seconds = 0.1).time, 1:3)
    println("$m rows, leading dimension $ld: ", round(Int, t * 1e9), " ns")
end
foreach(((m, ld),) -> run(m, ld), ((159, 159), (159, 160), (160, 160), (63, 63), (63, 64)))
