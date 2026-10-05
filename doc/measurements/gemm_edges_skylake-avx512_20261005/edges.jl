# The default gemm! without a workspace, which runs the unpacked driver, on
# shapes whose rows end in edges: m from 1 to 2W + 7 and 3W + 3 with
# n = k = 32, and squares of 3 to 21, for A*B (NN) and transpose(A)*B (TN).
# Prints one line per type and pair of flags: the values of m, the time per
# call for each (ns, the minimum over 3 Chairmarks runs of 0.05 s), and the
# times of the squares. Run it on two trees to compare them.
#
# Usage, from the repository root:
#   taskset -c 6 julia --project=bench <this file> > edges.txt
using InnerBLAS, Chairmarks, Random
const IB = InnerBLAS
best(f) = (f(); minimum((@b f() seconds = 0.05).time for _ in 1:3))
rng = Xoshiro(1)
for T in (Float64, Float32, ComplexF64, ComplexF32)
    W = typeof(IB.default_algorithm(IB.gemm!, T[;;], T[;;], T[;;]).unpacked).parameters[1]
    ms = unique([1:(2W + 7); 3W + 3])
    for fl in ("NN", "TN")
        ta, tb = fl[1], fl[2]
        ts = Float64[]
        for m in ms
            n = k = 32
            A = ta == 'N' ? randn(rng, T, m, k) : randn(rng, T, k, m)
            B, C = randn(rng, T, k, n), randn(rng, T, m, n)
            push!(ts, best(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C)))
        end
        sq = Float64[]
        for s in (3, 5, 7, 12, 13, 21)
            A = randn(rng, T, s, s); B = randn(rng, T, s, s); C = randn(rng, T, s, s)
            push!(sq, best(() -> IB.gemm!(ta, tb, one(T), A, B, T(0.5), C)))
        end
        println(T, " ", fl, " m=", join(ms, ","), " | ", join(round.(ts .* 1e9; digits=1), ","),
                " | squares 3,5,7,12,13,21: ", join(round.(sq .* 1e9; digits=1), ","))
    end
end
