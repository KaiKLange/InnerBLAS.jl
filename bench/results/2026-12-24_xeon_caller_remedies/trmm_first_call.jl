# The time to load the package and the times of the first calls of `trmm!`
# for one element type in a fresh process: both sides, both triangles and
# every flag of `op(A)` at orders 128 and 320, with a workspace, without one
# and on views, with `Fast()`, whose code is in the package image, and then
# with `Fast(gemm_profile(T, :avx512))`, whose tiles the first calls
# compile. One line per quantity: label, type, quantity, value. The values
# are seconds, except the bytes of the package image that the process
# loaded.
#
#     julia --project=bench trmm_first_call.jl LABEL TYPE >> OUT.csv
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
    ws = zeros(UInt8, 1 << 24)
    tc = T <: Complex ? 'C' : 'T'
    for (name, alg) in (("fast", IB.Fast()), ("fast avx512", IB.Fast(IB.gemm_profile(T, :avx512))))
        total = 0.0
        for n in (128, 320)
            A, B = randn(rng, T, n, n), randn(rng, T, n, n)
            calls = Any[]
            for side in ('L', 'R'), uplo in ('L', 'U'), trans in ('N', 'T', tc)
                push!(calls, ("$side$uplo$(trans)N", () -> IB.trmm!(side, uplo, trans, 'N', T(0.7), A, B, ws, alg)))
            end
            push!(calls, ("LLNN without a workspace", () -> IB.trmm!('L', 'L', 'N', 'N', T(0.7), A, B, alg)))
            push!(calls, ("LL$(tc)U without a workspace", () -> IB.trmm!('L', 'L', tc, 'U', T(0.7), A, B, alg)))
            push!(calls, ("LL$(tc)N on views",
                          () -> IB.trmm!('L', 'L', tc, 'N', T(0.7), view(A, 1:(n - 1), 1:(n - 1)),
                                         view(B, 2:n, :), ws, alg)))
            # The calls are closures of their own types, so that each
            # compiles at its call and not with this function.
            for (form, call) in calls
                seconds = @elapsed call()
                total += seconds
                row("$name $n $form", seconds)
            end
        end
        row("$name total", total)
    end
end
main(ARGS[1], getfield(Base, Symbol(ARGS[2])))
