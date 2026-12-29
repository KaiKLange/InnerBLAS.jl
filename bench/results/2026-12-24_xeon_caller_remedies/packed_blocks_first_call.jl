# The time to load the package and the times of the first calls of the
# kernels that read the block rules `triangle_blocks` and `symmetric_blocks`
# of `BySize`, for one element type at order 512 in a fresh process: the
# rank-k and rank-2k products and `gemmt!` on a triangle and the symmetric
# product, with `Fast()`, whose code is in the package image, and then with
# `Fast(gemm_profile(T, :avx512))`, whose tiles the first calls compile. One
# line per quantity: label, type, quantity, value. The values are seconds,
# except the bytes of the package image that the process loaded.
#
#     julia --project=bench packed_blocks_first_call.jl LABEL TYPE >> OUT.csv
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

function main(label, T)
    row(quantity, value) = println(label, ",", T, ",", quantity, ",", value)
    row("image bytes", image_bytes())
    row("load", LOAD)
    rng = Xoshiro(1)
    n = 512
    R = real(T)
    A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
    ws = zeros(UInt8, 1 << 24)
    tc = T <: Complex ? 'C' : 'T'
    rk = T <: Complex ? IB.herk! : IB.syrk!
    r2k = T <: Complex ? IB.her2k! : IB.syr2k!
    mm = T <: Complex ? IB.hemm! : IB.symm!
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        calls = (("rank-k L N", () -> rk('L', 'N', one(R), A, R(0.5), C, ws, alg)),
                 ("rank-k U N", () -> rk('U', 'N', one(R), A, R(0.5), C, ws, alg)),
                 ("rank-k U $tc", () -> rk('U', tc, one(R), A, R(0.5), C, ws, alg)),
                 ("rank-2k L N", () -> r2k('L', 'N', one(T), A, B, R(0.5), C, ws, alg)),
                 ("gemmt L N $tc", () -> IB.gemmt!('L', 'N', tc, one(T), A, B, T(0.5), C, ws, alg)),
                 ("gemmt L $tc N", () -> IB.gemmt!('L', tc, 'N', one(T), A, B, T(0.5), C, ws, alg)),
                 ("symmetric L L", () -> mm('L', 'L', one(T), A, B, T(0.5), C, ws, alg)),
                 ("symmetric R U", () -> mm('R', 'U', one(T), A, B, T(0.5), C, ws, alg)))
        # The calls are closures of eight types, so that each compiles at its
        # call and not with this function.
        total = 0.0
        for (form, call) in calls
            seconds = @elapsed call()
            total += seconds
            row("$name $form", seconds)
        end
        row("$name total", total)
    end
end
main(ARGS[1], getfield(Base, Symbol(ARGS[2])))
