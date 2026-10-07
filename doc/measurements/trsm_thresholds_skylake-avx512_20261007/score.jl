# Scores thresholds of `trsm!` on the records of `sweep.jl`: for each group of
# element type, algorithm, side and flag of op(A) (`N` for op(A) = A, `T` for
# op(A) transposed), the time of the choice of each candidate divided by that
# of the faster algorithm, as the geometric mean and the largest ratio over
# the group's shapes. A candidate packs a shape that reaches one of its
# `(rows, cols, k, work)`, with `B` of rows × cols and the order of A as k.
#
# For the records of `validate.jl`, it prints instead the same ratios for the
# choices of this commit and of commit 1c961a9.
#
# Usage, from the repository root:
#   julia doc/measurements/trsm_thresholds_skylake-avx512_20261007/score.jl \
#       doc/measurements/trsm_thresholds_skylake-avx512_20261007/sweep_*.tsv
#   julia doc/measurements/trsm_thresholds_skylake-avx512_20261007/score.jl \
#       doc/measurements/trsm_thresholds_skylake-avx512_20261007/validate.tsv

const WORK = (0, 0, 0, 256^3 + 1)
const CANDIDATES = [
    "256^3 multiply-adds" => [WORK],
    "never" => [(0, 0, 0, typemax(Int))],
    "always" => [(0, 0, 0, 0)],
    "left (192, 256, 192, 0) or 256^3" => [WORK, (192, 256, 192, 0)],
    "left (128, 128, 128, 0)" => [(128, 128, 128, 0)],
    "left (192, 0, 192, 160^3)" => [(192, 0, 192, 160^3)],
    "left (192, 128, 192, 0)" => [(192, 128, 192, 0)],
    "left (16, 128, 16, 0)" => [(16, 128, 16, 0)],
    "left (64, 128, 64, 0)" => [(64, 128, 64, 0)],
    "left (96, 128, 96, 0)" => [(96, 128, 96, 0)],
    "right (256, 64, 64, 0)" => [(256, 64, 64, 0)],
    "right (256, 96, 96, 0)" => [(256, 96, 96, 0)],
    "right (1024, 32, 32, 0)" => [(1024, 32, 32, 0)],
]

packs(ts, m, n, k) = any(((r, c, kk, w),) -> m >= r && n >= c && k >= kk && m * n * k >= w, ts)

summary(r) = string("mean ", round(exp(sum(log, r) / length(r)), digits=3), "  worst ",
                    round(maximum(r), digits=2))
checks = Dict{NTuple{4,String},Vector{NTuple{2,Float64}}}()
for path in ARGS, line in eachline(path)
    f = split(line, '\t')
    (length(f) == 9 && f[1] != "T") || continue
    u, p = parse(Float64, f[6]), parse(Float64, f[7])
    choice(packs) = (packs == "true" ? p : u) / min(u, p)
    g = (f[1], f[2], string(f[3][1]), f[3][3] == 'N' ? "N" : "T")
    push!(get!(checks, g, NTuple{2,Float64}[]), (choice(f[8]), choice(f[9])))
end
for g in sort!(collect(keys(checks)))
    c = checks[g]
    println(rpad(join(g, ' '), 22), "now ", summary(first.(c)), "   1c961a9 ", summary(last.(c)))
end
isempty(checks) || exit()

groups = Dict{NTuple{4,String},Vector{NTuple{5,Float64}}}()
for path in ARGS, line in eachline(path)
    f = split(line, '\t')
    (length(f) == 7 && f[1] != "T") || continue
    T, alg, case = f[1], f[2], f[3]
    k, other = parse(Int, f[4]), parse(Int, f[5])
    side = string(case[1])
    m, n = side == "L" ? (k, other) : (other, k)
    g = (T, alg, side, case[3] == 'N' ? "N" : "T")
    push!(get!(groups, g, NTuple{5,Float64}[]), (m, n, k, parse(Float64, f[6]),
                                                 parse(Float64, f[7])))
end

for g in sort!(collect(keys(groups)))
    cases = groups[g]
    println(join(g, ' '), ": ", length(cases), " shapes")
    scores = map(CANDIDATES) do (name, ts)
        r = [(packs(ts, Int(m), Int(n), Int(k)) ? p : u) / min(u, p) for (m, n, k, u, p) in cases]
        (exp(sum(log, r) / length(r)), maximum(r), name)
    end
    for (mean, worst, name) in sort!(scores)
        println("    ", rpad(name, 36), " mean ", round(mean, digits=3), "  worst ",
                round(worst, digits=2))
    end
end
