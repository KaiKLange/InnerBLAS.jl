# The groups, records and thresholds that `search.jl` and `score.jl` share.
#
# A group is a kernel, type, algorithm and threshold:
#
# - `gemm!`: `a_columns` for `A*B` and `A*op(B)`, `a_rows` for `op(A)*B` and
#   `both` for `op(A)*op(B)`, with the rows, columns and inner dimension of
#   `C` (`both`: of `transpose(C)`);
# - `syrk!` and `herk!`: `op(A) = A` (`plain`, the threshold `rank_k`) and
#   transposed (`rank_k_transposed`), with `n` rows, `n` columns and inner
#   dimension `k`.
#
# A threshold is a tuple `(rows, cols, k, work)` as in `PackThreshold`, and a
# rule a list of them, which packs when one of them does. The score of a rule
# on the shapes of a group is the geometric mean and the largest ratio over
# the shapes of the time of the algorithm that it chooses divided by the
# lesser time of the two.

function group(kernel, case, d1, d2, d3)
    kernel == "gemm" && return (case[1] == 'N' ? "a_columns" : case[2] == 'N' ? "a_rows" :
                                "both", case[1] == 'N' || case[2] == 'N' ? (d1, d2, d3) :
                                (d2, d1, d3))
    return (case[2] == 'N' ? "plain" : "transposed", (d1, d1, d2))
end

const Shapes = Vector{Tuple{NTuple{3,Int},Float64,Float64}}

# The shapes of each group of a record of `sweep.jl`, with the times of the
# unpacked fallback and of the packed algorithm.
function load(file)
    groups = Dict{NTuple{4,String},Shapes}()
    for line in Iterators.drop(eachline(file), 1)
        kernel, T, alg, case, d1, d2, d3, tu, tp = split(line, '\t')
        name, dims = group(kernel, case, parse.(Int, (d1, d2, d3))...)
        push!(get!(groups, (kernel, T, alg, name), Shapes()),
              (dims, parse(Float64, tu), parse(Float64, tp)))
    end
    return groups
end

packs((r, c, k, w), (rows, cols, kk)) =
    rows >= r && cols >= c && kk >= k && Int128(rows) * cols * kk >= w

function score(rule, shapes)
    s, worst = 0.0, 1.0
    for (dims, tu, tp) in shapes
        x = any(t -> packs(t, dims), rule) ? tp / min(tu, tp) : tu / min(tu, tp)
        s += log(x)
        worst = max(worst, x)
    end
    return exp(s / length(shapes)), worst
end

# The thresholds at commit 2ddf90d, `GEMM_THRESHOLDS` of the default and of
# the profile of AVX-512 (`tuned`).
const BEFORE = Dict(
    ("Float64", "default") => (a_columns=(12, 0, 0, 64^3), a_rows=(6, 2, 0, 16^3),
                               both=(32, 8, 1, 0), rank_k=(64, 16, 16, 64^3),
                               rank_k_transposed=(16, 4, 8, 0)),
    ("Float32", "default") => (a_columns=(64, 16, 16, 64^3), a_rows=(6, 0, 0, 16^3),
                               both=(0, 32, 0, 0), rank_k=(64, 0, 128, 0),
                               rank_k_transposed=(6, 0, 0, 12^3)),
    ("ComplexF64", "default") => (a_columns=(16, 3, 6, 0), a_rows=(8, 2, 0, 12^3),
                                  both=(32, 4, 1, 0), rank_k=(24, 0, 6, 0),
                                  rank_k_transposed=(16, 4, 8, 0)),
    ("ComplexF32", "default") => (a_columns=(16, 4, 0, 24^3), a_rows=(6, 3, 0, 24^3),
                                  both=(12, 6, 0, 8^3), rank_k=(24, 0, 8, 0),
                                  rank_k_transposed=(32, 0, 3, 32^3)),
    ("Float64", "tuned") => (a_columns=(128, 0, 0, 96^3), a_rows=(12, 2, 0, 12^3),
                             both=(32, 32, 1, 0), rank_k=(0, 0, 0, 256^3),
                             rank_k_transposed=(48, 0, 4, 48^3)),
    ("Float32", "tuned") => (a_columns=(0, 0, 0, 128^3), a_rows=(8, 0, 0, 16^3),
                             both=(0, 48, 0, 0), rank_k=(0, 0, 0, 256^3),
                             rank_k_transposed=(8, 0, 4, 12^3)),
    ("ComplexF64", "tuned") => (a_columns=(48, 0, 0, 64^3), a_rows=(12, 16, 0, 0),
                                both=(32, 16, 1, 0), rank_k=(128, 0, 8, 0),
                                rank_k_transposed=(48, 0, 6, 0)),
    ("ComplexF32", "tuned") => (a_columns=(64, 16, 16, 64^3), a_rows=(16, 4, 8, 0),
                                both=(0, 32, 0, 0), rank_k=(64, 16, 16, 64^3),
                                rank_k_transposed=(32, 0, 0, 32^3)))

function before(kernel, T, alg, name)
    t = BEFORE[(T, alg)]
    field = name == "plain" ? :rank_k : name == "transposed" ? :rank_k_transposed :
            Symbol(name)
    return [getfield(t, field)]
end

fmt((m, w)) = "$(round(m; digits = 3)) / $(round(w; digits = 2))"
name(x) = x == typemax(Int) ? "never" : string(x)
cube(w) = w == 0 ? "0" : (c = round(Int, cbrt(w)); c^3 == w ? "$(c)^3" : string(w))
show_threshold(t) = "PackThreshold($(join(name.(t[1:3]), ", ")), $(cube(t[4])))"
