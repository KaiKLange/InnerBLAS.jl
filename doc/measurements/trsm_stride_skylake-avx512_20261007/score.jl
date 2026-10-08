# Scores the choice of `trsm!` between its unpacked and packed algorithm on the
# records of `sweep.jl` and `validate.jl`: for each group of element type,
# algorithm, side and flag of op(A) (`N` for op(A) = A, `T` for op(A)
# transposed), the time of the choice divided by that of the faster
# algorithm, as the geometric mean and the largest ratio over the group's
# shapes, for the thresholds of this commit (`trsm_packs` of the default
# algorithm, and of the profile of `:avx512` for `tuned`) and for those of
# commit 8fb4eff, which chose by the size of `B` only.
#
# Usage, from the repository root:
#   julia --project doc/measurements/trsm_stride_skylake-avx512_20261007/score.jl \
#       doc/measurements/trsm_stride_skylake-avx512_20261007/sweep_*.tsv
#   julia --project doc/measurements/trsm_stride_skylake-avx512_20261007/score.jl \
#       doc/measurements/trsm_stride_skylake-avx512_20261007/validate.tsv

using InnerBLAS
const IB = InnerBLAS

# The thresholds of commit 8fb4eff, (rows, cols, k, work) of B of rows × cols
# and the order of A as k, by algorithm, type, side and flag of op(A); the
# cases of the records pack in no other way at that commit.
const W3, NEVER = (0, 0, 0, 256^3 + 1), (0, 0, 0, typemax(Int))
function before(alg, T, side, flag)
    if alg == "default"
        T <: Complex && side == 'R' && return (256, 64, 64, 0)
        T == ComplexF32 && side == 'L' && flag == 'T' && return (16, 128, 16, 0)
        T == ComplexF64 && side == 'L' && flag == 'T' && return NEVER
        return W3
    end
    side == 'R' && return W3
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

groups = Dict{Tuple{String,String,Char,Char},Vector{NTuple{2,Float64}}}()
for path in ARGS
    lines = eachline(path)
    header = split(first(lines), '\t')
    col(name) = findfirst(==(name), header)
    for line in lines
        f = split(line, '\t')
        length(f) == length(header) || continue
        T = getfield(Base, Symbol(f[col("T")]))
        alg, case = f[col("alg")], f[col("case")]
        k, other, ld = parse.(Int, (f[col("k")], f[col("other")], f[col("ld")]))
        u, p = parse.(Float64, (f[col("unpacked")], f[col("packed")]))
        side, flag = case[1], case[3] == 'N' ? 'N' : 'T'
        m, n = side == 'L' ? (k, other) : (other, k)
        s = algorithms(T, alg)
        # B is the first rows of an array of ld rows, which starts at a
        # multiple of 64 bytes.
        bytes = ld * sizeof(T)
        now = IB.trsm_packs(side == 'L' ? s.left : s.right, side == 'L', flag == 'T', m, n,
                            bytes, bytes % 64 == 0)
        old = reaches(before(alg, T, side, flag), m, n, k)
        push!(get!(groups, (string(T), alg, side, flag), NTuple{2,Float64}[]),
              ((now ? p : u) / min(u, p), (old ? p : u) / min(u, p)))
    end
end
println(rpad("group", 24), "now           8fb4eff")
for g in sort!(collect(keys(groups)))
    r = groups[g]
    println(rpad(join(g, ' '), 24), summary(first.(r)), "   ", summary(last.(r)))
end
