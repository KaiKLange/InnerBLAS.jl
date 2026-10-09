# The search of `doc/measurements/bysize_thresholds_skylake-avx512_20261009`
# (`search.jl`, `thresholds.jl`) on the groups of `both` of the records of
# `retime.jl`, scored against the thresholds of `GEMM_THRESHOLDS` at the
# commit before this record (b2c9ab4). A group changes its threshold when the
# searches on `sample` and on `validate` both gain at least 0.001 in the mean
# on the set that they did not see; it then takes the threshold of the search
# on both sets together.
#
# Usage: julia search.jl both_sample.tsv both_validate.tsv

const RECORD = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009")
include(joinpath(RECORD, "thresholds.jl"))
include("both.jl")
before(kernel, T, alg, name) = [BOTH[(T, alg)]]
# The search and the loop of the record's `search.jl`, with `before` above.
src = read(joinpath(RECORD, "search.jl"), String)
include_string(Main, src[findfirst("const STEPS", src).start:end])
