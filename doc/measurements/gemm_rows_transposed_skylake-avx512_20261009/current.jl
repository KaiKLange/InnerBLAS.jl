# The thresholds of `a_rows` and `rank_k_transposed` in `GEMM_THRESHOLDS` at
# 4382a43, by type and algorithm, as `PackThreshold(rows, cols, k, work)`
# tuples.
const CURRENT = Dict(
    ("Float32", "default") => (a_rows=(6, 0, 0, 16^3), transposed=(6, 0, 0, 12^3)),
    ("Float64", "default") => (a_rows=(6, 6, 0, 16^3), transposed=(24, 0, 6, 0)),
    ("ComplexF32", "default") => (a_rows=(6, 24, 0, 0), transposed=(32, 0, 3, 32^3)),
    ("ComplexF64", "default") => (a_rows=(8, 8, 6, 0), transposed=(16, 4, 8, 0)),
    ("Float32", "tuned") => (a_rows=(12, 3, 0, 16^3), transposed=(0, 0, 3, 32^3)),
    ("Float64", "tuned") => (a_rows=(12, 6, 0, 24^3), transposed=(48, 0, 4, 48^3)),
    ("ComplexF32", "tuned") => (a_rows=(6, 24, 0, 0), transposed=(32, 0, 0, 32^3)),
    ("ComplexF64", "tuned") => (a_rows=(24, 24, 4, 0), transposed=(96, 0, 6, 0)))
current(kernel, T, alg, name) = [getfield(CURRENT[(T, alg)], Symbol(name))]

# The thresholds of this record where the search changed them.
const CHANGED = Dict(
    ("Float32", "default") => (a_rows=(6, 12, 0, 12^3), transposed=(24, 0, 0, 24^3)),
    ("Float64", "default") => (a_rows=(12, 8, 0, 16^3), transposed=(32, 0, 4, 32^3)),
    ("ComplexF64", "default") => (transposed=(24, 0, 4, 24^3),),
    ("Float32", "tuned") => (a_rows=(12, 12, 0, 0), transposed=(64, 0, 3, 0)),
    ("Float64", "tuned") => (a_rows=(12, 6, 0, 0),))
function changed(kernel, T, alg, name)
    c = get(CHANGED, (T, alg), (;))
    return haskey(c, Symbol(name)) ? [getfield(c, Symbol(name))] : current(kernel, T, alg, name)
end
