# The time of single solves with one caller through the entry of `trsm!` with
# `Fast()` and with the explicit default algorithm, which does not pass that
# entry, for cells that no rule of `TRSM_FAST_DIAGONAL`, `TRSM_FAST_SINGLE`
# or `TRSM_FAST_THIN` reaches. One line per cell and algorithm: label, type,
# flags, shape, algorithm, least time of a solve with the copy of `B` in
# microseconds.
#
#     julia -t 1 --project=bench trsm_blocks_entry.jl LABEL >> OUT.csv
using InnerBLAS, Random
const IB = InnerBLAS
@noinline function batch!(side, uplo, trans, α, A, B, B0, ws, alg, n)
    t = time_ns()
    for _ in 1:n
        copyto!(B, B0)
        IB.trsm!(side, uplo, trans, 'N', α, A, B, ws, alg)
    end
    return (time_ns() - t) / n
end
function cell(label, T, flags, m, n)
    side, uplo, trans = flags[1], flags[2], flags[3]
    k = side == 'L' ? m : n
    rng = Xoshiro(1)
    A = rand(rng, T, k, k) ./ T(k)
    for i in 1:k
        A[i, i] = 2
    end
    B0 = rand(rng, T, m, n)
    B = similar(B0)
    for (name, alg) in (("fast", IB.Fast()), ("default", IB.default_algorithm(IB.trsm!, A, B)))
        ws = Vector{UInt8}(undef, IB.trsm_workspace_size(T, side, m, n, alg) + 64)
        batch!(side, uplo, trans, one(T), A, B, B0, ws, alg, 2)
        reps = max(2, round(Int, 2.0e7 / batch!(side, uplo, trans, one(T), A, B, B0, ws, alg, 2)))
        least = minimum(batch!(side, uplo, trans, one(T), A, B, B0, ws, alg, reps) for _ in 1:25)
        println(label, ",", T, ",", flags, ",", m, "x", n, ",", name, ",", round(least / 1000; digits=2))
    end
end
for T in (Float32, Float64), (flags, m, n) in (("RLN", 704, 704), ("RLN", 240, 240), ("LLT", 256, 256), ("LLN", 512, 16), ("LLN", 256, 256))
    cell(ARGS[1], T, flags, m, n)
end
