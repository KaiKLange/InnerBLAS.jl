# The time to load the package and the times of the first calls of the
# solves that the rules of `trsm!` with `Fast` reach, for one element type
# in a fresh process: `trsm!` on both sides with the three flags of `op(A)`
# at a shape that takes the blocks of `TRSM_FAST_BLOCK` rows, at a square
# of order 480 and with a thin `B`, then `potrs!` and `getrs!`, with
# `Fast()`, whose code is in the package image, and then with
# `Fast(gemm_profile(T, :avx512))`, whose tiles the first calls compile. The
# operands of the calls of `trsm!` are views, or with `matrices` as the
# third argument copies of them, whose kernels the workload of the package
# image compiles; `potrs!` and `getrs!` take the same operands with both.
# One line per quantity: label, type, quantity, value. The values are
# seconds, except the bytes of the package image that the process loaded.
#
#     julia --project=bench trsm_blocks_first_call.jl LABEL TYPE [matrices] >> OUT.csv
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

function main(label, T, matrices::Bool)
    part(X, rows, columns) = matrices ? X[rows, columns] : view(X, rows, columns)
    row(quantity, value) = println(label, ",", T, ",", quantity, ",", value)
    row("image bytes", image_bytes())
    row("load", LOAD)
    rng = Xoshiro(1)
    n = 520
    A = randn(rng, T, n, n) ./ n
    for i in 1:n
        A[i, i] += 3
    end
    ipiv = collect(1:n)
    B = randn(rng, T, n, n)
    ws = zeros(UInt8, 1 << 25)
    tc = T <: Complex ? 'C' : 'T'
    function left(trans, m, r, alg)
        a, b = part(A, 1:m, 1:m), part(B, 1:m, 1:r)
        return () -> IB.trsm!('L', 'L', trans, 'N', 0.5, a, b, ws, alg)
    end
    function right(trans, m, r, alg)
        a, b = part(A, 1:m, 1:m), part(B, 1:r, 1:m)
        return () -> IB.trsm!('R', 'U', trans, 'N', 0.5, a, b, ws, alg)
    end
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        calls = (("left N 520x40", left('N', 520, 40, alg)),
                 ("left $tc 520x40", left(tc, 520, 40, alg)),
                 ("left N 480x480", left('N', 480, 480, alg)),
                 ("left T 480x480", left('T', 480, 480, alg)),
                 ("left N 512x16", left('N', 512, 16, alg)),
                 ("left $tc 512x16", left(tc, 512, 16, alg)),
                 ("right N 480x480", right('N', 480, 480, alg)),
                 ("right T 480x480", right('T', 480, 480, alg)),
                 ("right $tc 40x520", right(tc, 520, 40, alg)),
                 ("left N 480x480 on matrices",
                  () -> IB.trsm!('L', 'L', 'N', 'N', 0.5, A[1:480, 1:480], B[1:480, 1:480], ws, alg)),
                 ("potrs L 512x16", () -> IB.potrs!('L', view(A, 1:512, 1:512), view(B, 1:512, 1:16), ws, alg)),
                 ("potrs U 480x480", () -> IB.potrs!('U', A[1:480, 1:480], B[1:480, 1:480], ws, alg)),
                 ("getrs N 512x16", () -> IB.getrs!('N', A[1:512, 1:512], ipiv[1:512], B[1:512, 1:16], ws, alg)),
                 ("getrs $tc 480x480", () -> IB.getrs!(tc, A[1:480, 1:480], ipiv[1:480], B[1:480, 1:480], ws, alg)))
        # The calls are closures of their own types, so that each compiles at
        # its call and not with this function.
        total = 0.0
        for (form, call) in calls
            seconds = @elapsed call()
            total += seconds
            row("$name $form", seconds)
        end
        row("$name total", total)
    end
end
main(ARGS[1], getfield(Base, Symbol(ARGS[2])), get(ARGS, 3, "") == "matrices")
