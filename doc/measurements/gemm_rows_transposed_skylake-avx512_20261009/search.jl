# The search of `doc/measurements/bysize_thresholds_skylake-avx512_20261009`
# (`search.jl`, `thresholds.jl`) on the records of `retime.jl`, scored
# against the thresholds at 4382a43 (`current.jl`). A group changes its
# threshold when the searches on `sample` and on `validate` both gain at
# least 0.001 in the mean on the set that they did not see; it then takes the
# threshold of the search on both sets together.
#
# Usage: julia search.jl a_rows_sample.tsv a_rows_validate.tsv
#        julia search.jl syrk_sample.tsv syrk_validate.tsv

const RECORD = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009")
include(joinpath(RECORD, "thresholds.jl"))
include("current.jl")
before(kernel, T, alg, name) = current(kernel, T, alg, name)
src = read(joinpath(RECORD, "search.jl"), String)
include_string(Main, src[findfirst("const STEPS", src).start:end])
