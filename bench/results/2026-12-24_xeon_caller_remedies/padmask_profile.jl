# The row block of the unpacked tile in the profile that `measure_gemm_profile`
# selects for Float64, and the time of gemm! of 4096 x 8 with 8 inner steps and
# a transposed A with `Fast` of that profile: eight measurements of the profile
# in one process, one line of output.
#
#     JULIA_EXCLUSIVE=1 julia --project=bench padmask_profile.jl LABEL
#
# The output is the start of an array whose other elements are written, so
# that memory backs the pages after the output.
using InnerBLAS, Random
const IB = InnerBLAS

# Least time of a call in microseconds over 400 batches of 20 calls.
@noinline function least(alg, C, A, B, ws)
    best = typemax(UInt64)
    for _ in 1:400
        t = time_ns()
        for _ in 1:20
            IB.gemm!('T', 'N', 1.0, A, B, 0.5, C, ws, alg)
        end
        best = min(best, time_ns() - t)
    end
    return best / 20e3
end

A = rand(Xoshiro(1), 8, 4096)
B = rand(Xoshiro(2), 8, 8)
store = fill(0.0, 4096 * 8 + 16 * 4096)
C = reshape(view(store, 1:(4096 * 8)), 4096, 8)
ws = zeros(UInt8, 1 << 22)
out = String[]
for _ in 1:8
    p = first(IB.measure_gemm_profile(Float64))
    # The last parameter of the unpacked algorithm is its row block.
    kb = typeof(p).parameters[1].parameters[5]
    push!(out, string("KB=", kb, " ", round(least(IB.Fast(p), C, A, B, ws); digits=2)))
end
println(ARGS[1], ": ", join(out, ", "))
