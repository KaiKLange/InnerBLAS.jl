# Times the unpacked and the packed algorithm of the default `gemm!` for
# ComplexF32 with `A*B` and with `op(A)` conjugated and transposed, 64 and 33
# rows, 96 columns and an inner dimension of 96, in a process of its own: the
# least of three Chairmarks runs of 0.2 s, in μs.
#
# Usage, from the repository root, with a package image of one partition, in
# a clone of each commit in turn:
#   taskset -c 2 julia --project=bench <this file>

using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
T = ComplexF32
rng = Xoshiro(1)
alg = IB.default_algorithm(IB.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
for (ta, m) in (('C', 64), ('N', 64), ('C', 33), ('N', 33))
    A = ta == 'N' ? randn(rng, T, m, 96) : randn(rng, T, 96, m)
    B = randn(rng, T, 96, 96)
    C = zeros(T, m, 96)
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, 96, 96, alg.packed))
    u() = IB.gemm!(ta, 'N', one(T), A, B, zero(T), C, alg.unpacked)
    p() = IB.gemm!(ta, 'N', one(T), A, B, zero(T), C, ws, alg.packed)
    t = map(f -> (f(); minimum(_ -> (@b f() seconds = 0.2).time, 1:3)), (u, p))
    print(ta, "N m = $m: ", join(round.(t .* 1e6; digits = 2), " / "), "   ")
end
println()
