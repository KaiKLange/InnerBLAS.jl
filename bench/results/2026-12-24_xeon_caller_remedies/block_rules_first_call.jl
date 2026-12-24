# The time to load the package and the times of the first and of the second
# call of products that read the block rules of `BySize`, for Float64 at
# order 256 with a workspace: `syrk!`, `symm!` and a left `trmm!` with
# `Fast()`, whose code is in the package image, and with
# `Fast(gemm_profile(Float64, :avx512))`, whose tiles the first call
# compiles. One line per quantity: label, quantity, seconds; the first line
# holds the bytes of the package image that the process loaded.
#
#     julia --project=bench block_rules_first_call.jl LABEL >> OUT.csv
const START = time_ns()
using InnerBLAS
const LOAD = (time_ns() - START) / 1e9
using Random
const IB = InnerBLAS

# The bytes of the package image of InnerBLAS among the files that the
# process has mapped.
function image_bytes()
    for line in eachline("/proc/self/maps")
        m = match(r"(/\S*/InnerBLAS/\S+\.so)$", line)
        m === nothing || return filesize(m[1])
    end
    return 0
end

function main(label)
    println(label, ",image bytes,", image_bytes())
    println(label, ",load,", LOAD)
    rng = Xoshiro(1)
    T, n = Float64, 256
    A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
    ws = zeros(UInt8, 1 << 23)
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        calls = (("syrk", () -> IB.syrk!('L', 'N', one(T), A, T(0.5), C, ws, alg)),
                 ("symm", () -> IB.symm!('L', 'L', one(T), A, B, T(0.5), C, ws, alg)),
                 ("trmm", () -> IB.trmm!('L', 'L', 'N', 'N', one(T), A, B, ws, alg)))
        for (kernel, call) in calls, turn in ("first", "second")
            println(label, ",", kernel, " ", name, " ", turn, " call,", @elapsed call())
        end
    end
end
main(ARGS[1])
