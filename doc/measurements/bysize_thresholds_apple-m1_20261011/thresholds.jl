# The groups, records and thresholds of `search.jl`.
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

# The thresholds of the profile of NEON in the package that runs this file,
# `GEMM_THRESHOLDS.neon`.
function before(kernel, T, alg, name)
    t = InnerBLAS.type_entry(InnerBLAS.GEMM_THRESHOLDS[Symbol(alg)],
                             getfield(Base, Symbol(T)))
    field = name == "plain" ? :rank_k : name == "transposed" ? :rank_k_transposed :
            Symbol(name)
    p = getfield(t, field)
    return [(p.rows, p.cols, p.k, p.work)]
end

# A saved baseline keeps the search reproducible after the package's table
# changes. Fields are the group key followed by the four threshold integers.
function load_thresholds(file)
    thresholds = Dict{NTuple{4,String},Vector{NTuple{4,Int}}}()
    for line in Iterators.drop(eachline(file), 1)
        kernel, T, alg, name, r, c, k, w = split(line, '\t')
        thresholds[(kernel, T, alg, name)] = [parse.(Int, (r, c, k, w))]
    end
    return thresholds
end

fmt((m, w)) = "$(round(m; digits = 3)) / $(round(w; digits = 2))"
name(x) = x == typemax(Int) ? "never" : string(x)
cube(w) = w == 0 ? "0" : (c = round(Int, cbrt(w)); c^3 == w ? "$(c)^3" : string(w))
show_threshold(t) = "PackThreshold($(join(name.(t[1:3]), ", ")), $(cube(t[4])))"
