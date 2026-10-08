# The thresholds of `BySize` at commit 08d29ea and those that this record
# chose (`AFTER`; `thresholds.jl`), scored on the records: for each group
# that changed, the geometric mean and the largest ratio over its shapes of
# the time of the algorithm that the thresholds choose divided by the lesser
# time of the two, for each file and for all of them together.
#
# Usage: julia score.jl gemm_sample.tsv gemm_validate.tsv ../sizes_*/sweep_gemm.tsv

include("thresholds.jl")

const AFTER = Dict{NTuple{4,String},NTuple{4,Int}}(
    ("gemm", "Float32", "default", "a_rows") => (6, 0, 0, 16^3),
    ("gemm", "Float32", "default", "both") => (0, 32, 0, 0),
    ("gemm", "Float64", "default", "a_columns") => (12, 0, 0, 64^3),
    ("gemm", "Float64", "default", "a_rows") => (6, 2, 0, 16^3),
    ("gemm", "ComplexF32", "default", "a_columns") => (16, 4, 0, 24^3),
    ("gemm", "ComplexF32", "default", "a_rows") => (6, 3, 0, 24^3),
    ("gemm", "ComplexF32", "default", "both") => (12, 6, 0, 8^3),
    ("gemm", "ComplexF64", "default", "a_columns") => (16, 3, 6, 0),
    ("gemm", "ComplexF64", "default", "a_rows") => (8, 2, 0, 12^3),
    ("gemm", "Float32", "tuned", "a_columns") => (0, 0, 0, 128^3),
    ("gemm", "Float32", "tuned", "a_rows") => (8, 0, 0, 16^3),
    ("gemm", "Float32", "tuned", "both") => (0, 48, 0, 0),
    ("gemm", "Float64", "tuned", "a_columns") => (128, 0, 0, 96^3),
    ("gemm", "Float64", "tuned", "a_rows") => (12, 2, 0, 12^3),
    ("gemm", "ComplexF32", "tuned", "both") => (0, 32, 0, 0),
    ("gemm", "ComplexF64", "tuned", "a_columns") => (48, 0, 0, 64^3),
    ("gemm", "ComplexF64", "tuned", "a_rows") => (12, 16, 0, 0))

sets = load.(ARGS)
println("group\t", join(basename.(ARGS), '\t'), "\tall")
for key in sort!(collect(keys(sets[1])))
    haskey(AFTER, key) || continue
    old, new = before(key...), [AFTER[key]]
    shapes = [get(s, key, Shapes()) for s in sets]
    cell(sh) = isempty(sh) ? "" : "$(fmt(score(old, sh))) → $(fmt(score(new, sh)))"
    println(join(key, ' '), '\t', join(cell.(shapes), '\t'), '\t',
            cell(reduce(vcat, shapes)))
end
