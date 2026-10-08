# The thresholds of `BySize` at commit 08d29ea and those that this record
# chose (`AFTER`; `thresholds.jl`), scored on the records: for each group
# that changed, the geometric mean and the largest ratio over its shapes of
# the time of the algorithm that the thresholds choose divided by the lesser
# time of the two, for each file and for all of them together.
#
# Usage: julia score.jl gemm_sample.tsv gemm_validate.tsv ../sizes_*/sweep_gemm.tsv
# and the same for syrk and trsm.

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
    ("gemm", "ComplexF64", "tuned", "a_rows") => (12, 16, 0, 0),
    ("syrk", "Float32", "default", "plain") => (64, 0, 128, 0),
    ("syrk", "Float32", "default", "transposed") => (6, 0, 0, 12^3),
    ("herk", "ComplexF32", "default", "plain") => (24, 0, 8, 0),
    ("herk", "ComplexF32", "default", "transposed") => (32, 0, 3, 32^3),
    ("herk", "ComplexF64", "default", "plain") => (24, 0, 6, 0),
    ("syrk", "Float32", "tuned", "plain") => (0, 0, 0, 256^3),
    ("syrk", "Float32", "tuned", "transposed") => (8, 0, 4, 12^3),
    ("syrk", "Float64", "tuned", "plain") => (0, 0, 0, 256^3),
    ("syrk", "Float64", "tuned", "transposed") => (48, 0, 4, 48^3),
    ("herk", "ComplexF32", "tuned", "transposed") => (32, 0, 0, 32^3),
    ("herk", "ComplexF64", "tuned", "plain") => (128, 0, 8, 0),
    ("herk", "ComplexF64", "tuned", "transposed") => (48, 0, 6, 0),
    ("trsm", "Float32", "default", "left_transposed") => (0, 8, 0, 32^3),
    ("trsm", "Float64", "default", "left_transposed") => (0, 24, 0, 32^3),
    ("trsm", "Float32", "tuned", "left_transposed") => (160, 6, 0, 0),
    ("trsm", "Float64", "tuned", "left_transposed") => (64, 0, 0, 64^3))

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
