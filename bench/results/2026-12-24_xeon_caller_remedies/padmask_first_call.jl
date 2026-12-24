# The time to load the package and the times of the first and of the second
# call of products with a packed tile of three vectors by five columns, whose
# code is not in the package image: `gemm!` of 100 × 13 with 16 inner steps
# and a transposed `A`, and `syrk!` of order 23 with 16 inner steps, for
# `Float32` and `Float64`. The tiles of the last columns and of the diagonal
# store ranges of lanes. One line per quantity: label, quantity, seconds.
#
#     julia --project=bench padmask_first_call.jl LABEL >> OUT.csv
const START = time_ns()
using InnerBLAS
const LOAD = (time_ns() - START) / 1e9
using Random
const IB = InnerBLAS

function main(label)
    println(label, ",load,", LOAD)
    rng = Xoshiro(1)
    for T in (Float32, Float64)
        W = 64 ÷ sizeof(T)
        alg = IB.Packed{W,3,5,2}(6W, 64, 40)
        A, B, C = randn(rng, T, 16, 100), randn(rng, T, 16, 13), randn(rng, T, 100, 13)
        S, D = randn(rng, T, 23, 16), randn(rng, T, 23, 23)
        ws = zeros(UInt8, 1 << 20)
        calls = (("gemm", () -> IB.gemm!('T', 'N', one(T), A, B, T(0.5), C, ws, alg)),
                 ("syrk", () -> IB.syrk!('U', 'N', one(T), S, T(0.5), D, ws, alg)))
        for (name, call) in calls, turn in ("first", "second")
            println(label, ",", name, " ", T, " ", turn, " call,", @elapsed call())
        end
    end
end
main(ARGS[1])
