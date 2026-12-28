# The time to load the package and the times of the first calls of the left
# solves that the row form reaches, for one element type in a fresh
# process: `trsm!` from the left with the three flags of `op(A)` and both
# triangles at shapes of the row form (`TRSM_LEFT_ROWS`,
# `TRSM_PROFILE_ROWS`, `TRSM_FAST_ROWS`), on matrices and on views, then
# `potrs!` and `getrs!`, with `Fast()`, whose code is in the package image,
# and then with `Fast(gemm_profile(T, :avx512))`, whose tiles the first
# calls compile. One line per quantity: label, type, quantity, value. The
# values are seconds, except the bytes of the package image that the
# process loaded.
#
#     julia --project=bench trsm_rows_first_call.jl LABEL TYPE >> OUT.csv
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
    n = 520
    A = randn(rng, T, n, n) ./ n
    for i in 1:n
        A[i, i] += 3
    end
    ipiv = collect(1:n)
    B = randn(rng, T, n, n)
    ws = zeros(UInt8, 1 << 25)
    tc = T <: Complex ? 'C' : 'T'
    matrices(uplo, trans, m, r, alg) =
        () -> IB.trsm!('L', uplo, trans, 'N', 0.5, A[1:m, 1:m], B[1:m, 1:r], ws, alg)
    function views(uplo, trans, m, r, alg)
        a, b = view(A, 1:m, 1:m), view(B, 1:m, 1:r)
        return () -> IB.trsm!('L', uplo, trans, 'N', 0.5, a, b, ws, alg)
    end
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        calls = (("left L N 128x128", matrices('L', 'N', 128, 128, alg)),
                 ("left L T 128x128", matrices('L', 'T', 128, 128, alg)),
                 ("left U $tc 128x128", matrices('U', tc, 128, 128, alg)),
                 ("left L N 16x512", matrices('L', 'N', 16, 512, alg)),
                 ("left U N 448x64", matrices('U', 'N', 448, 64, alg)),
                 ("left L $tc 256x32", matrices('L', tc, 256, 32, alg)),
                 ("left L N 128x128 on views", views('L', 'N', 128, 128, alg)),
                 ("left U $tc 96x40 on views", views('U', tc, 96, 40, alg)),
                 ("left L N 449x449", matrices('L', 'N', 449, 449, alg)),
                 ("left L N 128x16", matrices('L', 'N', 128, 16, alg)),
                 ("potrs L 128x128", () -> IB.potrs!('L', A[1:128, 1:128], B[1:128, 1:128], ws, alg)),
                 ("potrs U 256x64", () -> IB.potrs!('U', A[1:256, 1:256], B[1:256, 1:64], ws, alg)),
                 ("getrs N 128x128", () -> IB.getrs!('N', A[1:128, 1:128], ipiv[1:128], B[1:128, 1:128], ws, alg)),
                 ("getrs $tc 256x64", () -> IB.getrs!(tc, A[1:256, 1:256], ipiv[1:256], B[1:256, 1:64], ws, alg)))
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
main(ARGS[1], getfield(Base, Symbol(ARGS[2])))
