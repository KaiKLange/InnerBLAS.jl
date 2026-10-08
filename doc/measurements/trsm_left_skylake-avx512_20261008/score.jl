# Scores the choice of the left `trsm!` between its unpacked and packed
# algorithm on records of the left side: for each group of element type,
# algorithm, and flag of op(A) (`N` for op(A) = A, `T` for op(A) transposed),
# the time of the choice divided by that of the faster algorithm, as the
# geometric mean and the largest ratio over the group's shapes, for the
# thresholds of this commit (`trsm_packs` of the default algorithm, and of
# the profile of `:avx512` for `tuned`) and for those of commit 831abcd.
# Takes the files of `sweep.jl`.
#
# Usage, from the repository root:
#   julia --project doc/measurements/trsm_left_skylake-avx512_20261008/score.jl \
#       doc/measurements/trsm_left_skylake-avx512_20261008/sweep_*.tsv

using InnerBLAS
const IB = InnerBLAS

# The left thresholds of commit 831abcd, (rows, cols, k, work) of B of
# rows × cols and the order of A as k, by algorithm, type and flag of op(A).
const W3, NEVER = (0, 0, 0, 256^3 + 1), (0, 0, 0, typemax(Int))
function before(alg, T, flag)
    if alg == "default"
        T == ComplexF32 && flag == 'T' && return (16, 128, 16, 0)
        T == ComplexF64 && flag == 'T' && return NEVER
        return W3
    end
    flag == 'N' ? (T == Float64 ? (128, 128, 128, 0) : T == ComplexF64 ?
                   (192, 0, 192, 160^3) : NEVER) :
    (T == ComplexF32 ? (96, 128, 96, 0) : T == ComplexF64 ? (64, 128, 64, 0) : W3)
end
reaches((r, c, k, w), m, n, kk) = m >= r && n >= c && kk >= k && m * n * kk >= w

algorithms(T, alg) = alg == "default" ?
    IB.default_algorithm(IB.trsm!, zeros(T, 0, 0), zeros(T, 0, 0)) :
    IB.gemm_profile(T, :avx512).trsm
summary(r) = string(rpad(round(exp(sum(log, r) / length(r)), digits=3), 5, '0'), " / ",
                    rpad(round(maximum(r), digits=2), 4, '0'))

groups = Dict{Tuple{String,String,Char},Vector{NTuple{2,Float64}}}()
for path in ARGS
    lines = eachline(path)
    header = split(first(lines), '\t')
    col(name) = findfirst(==(name), header)
    for line in lines
        f = split(line, '\t')
        length(f) == length(header) || continue
        case = f[col("case")]
        T = getfield(Base, Symbol(f[col("T")]))
        alg = f[col("alg")]
        m, n = parse.(Int, (f[col("k")], f[col("other")]))
        u, p = parse.(Float64, (f[col("unpacked")], f[col("packed")]))
        flag = case[3] == 'N' ? 'N' : 'T'
        # B is an array of its own, m elements and m * sizeof(T) bytes per
        # column; large arrays start at a multiple of 64 bytes.
        bytes = m * sizeof(T)
        now = IB.trsm_packs(algorithms(T, alg).left, true, flag == 'T', m, n, bytes,
                            bytes % 64 == 0)
        old = reaches(before(alg, T, flag), m, n, m)
        push!(get!(groups, (string(T), alg, flag), NTuple{2,Float64}[]),
              ((now ? p : u) / min(u, p), (old ? p : u) / min(u, p)))
    end
end
println(rpad("group", 22), "now           831abcd")
for g in sort!(collect(keys(groups)))
    r = groups[g]
    println(rpad(join(g, ' '), 22), summary(first.(r)), "   ", summary(last.(r)))
end
