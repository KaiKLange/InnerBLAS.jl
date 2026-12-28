# The time to load the package and the times of the first calls of the
# kernels that reach the unpacked driver of `gemm!`, for one element type in
# a fresh process: `gemm!` with the flag pairs of the type on squares, on
# outputs of few rows, on thin outputs and on views, the products on a
# triangle, `symm!` or `hemm!`, `trsm!` and `potrf!`, with `Fast()`, whose
# code is in the package image, and then with
# `Fast(gemm_profile(T, :avx512))`, whose tiles the first calls compile. One
# line per quantity: label, type, quantity, value. The values are seconds,
# except the bytes of the package image that the process loaded.
#
#     julia --project=bench thin_gemm_first_call.jl LABEL TYPE [fast] >> OUT.csv
#
# With the third argument `fast` the process makes the calls with `Fast()`
# only, which take less than a second.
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

function main(label, T, fast_only=false)
    row(quantity, value) = println(label, ",", T, ",", quantity, ",", value)
    row("image bytes", image_bytes())
    row("load", LOAD)
    rng = Xoshiro(1)
    n = 300
    A, B, C = randn(rng, T, n, n), randn(rng, T, n, n), randn(rng, T, n, n)
    S = A[1:200, 1:200] * A[1:200, 1:200]' ./ 200
    for i in 1:200
        S[i, i] += 3
    end
    ws = zeros(UInt8, 1 << 25)
    tc = T <: Complex ? 'C' : 'T'
    herm = T <: Complex
    rank_k! = herm ? IB.herk! : IB.syrk!
    rank_2k! = herm ? IB.her2k! : IB.syr2k!
    sym! = herm ? IB.hemm! : IB.symm!
    gemm(ta, tb, m, r, k, alg) =
        () -> IB.gemm!(ta, tb, 0.5, ta == 'N' ? A[1:m, 1:k] : A[1:k, 1:m],
                       tb == 'N' ? B[1:k, 1:r] : B[1:r, 1:k], 0.5, C[1:m, 1:r], ws, alg)
    function gemm_views(ta, tb, m, r, k, alg)
        a = ta == 'N' ? view(A, 1:m, 1:k) : view(A, 1:k, 1:m)
        b = tb == 'N' ? view(B, 1:k, 1:r) : view(B, 1:r, 1:k)
        c = view(C, 1:m, 1:r)
        return () -> IB.gemm!(ta, tb, 0.5, a, b, 0.5, c, ws, alg)
    end
    algorithms = (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
    for (name, alg) in (fast_only ? algorithms[1:1] : algorithms)
        calls = (("gemm N N 100x100x100", gemm('N', 'N', 100, 100, 100, alg)),
                 ("gemm N N 8x8x256", gemm('N', 'N', 8, 8, 256, alg)),
                 ("gemm N N 24x14x64", gemm('N', 'N', 24, 14, 64, alg)),
                 ("gemm $tc N 100x100x100", gemm(tc, 'N', 100, 100, 100, alg)),
                 ("gemm $tc N 24x24x24", gemm(tc, 'N', 24, 24, 24, alg)),
                 ("gemm T N 256x8x8", gemm('T', 'N', 256, 8, 8, alg)),
                 ("gemm N $tc 100x100x100", gemm('N', tc, 100, 100, 100, alg)),
                 ("gemm $tc $tc 100x100x100", gemm(tc, tc, 100, 100, 100, alg)),
                 ("gemm N N 300x300x300", gemm('N', 'N', 300, 300, 300, alg)),
                 ("gemm N N 16x20x64 on views", gemm_views('N', 'N', 16, 20, 64, alg)),
                 ("gemm $tc N 128x128x128 on views", gemm_views(tc, 'N', 128, 128, 128, alg)),
                 ("rank-k L N 100x100", () -> rank_k!('L', 'N', 0.5, A[1:100, 1:100], 0.5, C[1:100, 1:100], ws, alg)),
                 ("rank-k U $tc 100x100", () -> rank_k!('U', tc, 0.5, A[1:100, 1:100], 0.5, C[1:100, 1:100], ws, alg)),
                 ("rank-k L N 200x200", () -> rank_k!('L', 'N', 0.5, A[1:200, 1:200], 0.5, C[1:200, 1:200], ws, alg)),
                 ("rank-2k L N 100x100", () -> rank_2k!('L', 'N', 0.5, A[1:100, 1:100], B[1:100, 1:100], 0.5, C[1:100, 1:100], ws, alg)),
                 ("gemmt L N N 100x100", () -> IB.gemmt!('L', 'N', 'N', 0.5, A[1:100, 1:100], B[1:100, 1:100], 0.5, C[1:100, 1:100], ws, alg)),
                 ("symmetric L L 100x100", () -> sym!('L', 'L', 0.5, S[1:100, 1:100], B[1:100, 1:100], 0.5, C[1:100, 1:100], ws, alg)),
                 ("trsm L L N 200x200", () -> IB.trsm!('L', 'L', 'N', 'N', 0.5, S, B[1:200, 1:200], ws, alg)),
                 ("trsm R U $tc 100x200", () -> IB.trsm!('R', 'U', tc, 'N', 0.5, S, B[1:100, 1:200], ws, alg)),
                 ("potrf L 200", () -> IB.potrf!('L', copy(S), ws, alg)))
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
main(ARGS[1], getfield(Base, Symbol(ARGS[2])), get(ARGS, 3, "") == "fast")
