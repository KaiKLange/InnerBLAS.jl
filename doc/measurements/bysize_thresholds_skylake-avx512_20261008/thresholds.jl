# The groups, records and thresholds that `search.jl` and `score.jl` share.
#
# A group is a kernel, type, algorithm and threshold:
#
# - `gemm!`: `a_columns` for `A*B` and `A*op(B)`, `a_rows` for `op(A)*B` and
#   `both` for `op(A)*op(B)`, with the rows, columns and inner dimension of
#   `C` (`both`: of `transpose(C)`);
# - `syrk!` and `herk!`: `op(A) = A` (`plain`) and transposed, with `n` rows,
#   `n` columns and inner dimension `k`;
# - `trsm!` on the left: `op(A) = A` and transposed, with the order of `A` as
#   rows and inner dimension and the columns of `B` as columns.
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
    kernel in ("syrk", "herk") &&
        return (case[2] == 'N' ? "plain" : "transposed", (d1, d1, d2))
    return (case[3] == 'N' ? "left" : "left_transposed", (d1, d2, d1))
end

const Shapes = Vector{Tuple{NTuple{3,Int},Float64,Float64}}

# The shapes of each group of a record of `sweep.jl` or of
# `doc/measurements/sizes_skylake-avx512_20261008`, with their unpacked and
# packed times. Of the latter, the left side of `trsm!` with orders of `A` up
# to `kc = 256`, since larger ones pack whatever the thresholds.
function load(file)
    occursin("variant", readline(file)) && return load_sizes(file)
    groups = Dict{NTuple{4,String},Shapes}()
    for line in Iterators.drop(eachline(file), 1)
        kernel, T, alg, case, d1, d2, d3, tu, tp = split(line, '\t')
        name, dims = group(kernel, case, parse.(Int, (d1, d2, d3))...)
        push!(get!(groups, (kernel, T, alg, name), Shapes()),
              (dims, parse(Float64, tu), parse(Float64, tp)))
    end
    return groups
end

function load_sizes(file)
    times = Dict{Tuple{String,String,String,String,NTuple{3,Int}},Dict{String,Float64}}()
    for line in Iterators.drop(eachline(file), 1)
        kernel, T, alg, case, dim, size, other, variant, seconds = split(line, '\t')
        variant in ("unpacked", "packed") || continue
        kernel == "trsm" && case[1] != 'L' && continue
        s, o = parse(Int, size), parse(Int, other)
        dims = kernel == "gemm" ?
               (dim == "m" ? (s, o, o) : dim == "n" ? (o, s, o) : (o, o, s)) :
               dim in ("order", "n") ? (s, o, 0) : (o, s, 0)
        kernel == "trsm" && dims[1] > 256 && continue
        get!(times, (kernel, T, alg, case, dims), Dict{String,Float64}())[variant] =
            parse(Float64, seconds)
    end
    groups = Dict{NTuple{4,String},Shapes}()
    for ((kernel, T, alg, case, d), t) in times
        name, dims = group(kernel, case, d...)
        push!(get!(groups, (kernel, T, alg, name), Shapes()),
              (dims, t["unpacked"], t["packed"]))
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

# The thresholds at commit 08d29ea.
const NEVER = (typemax(Int), typemax(Int), typemax(Int), typemax(Int))
const W256 = (0, 0, 0, 256^3 + 1)
# The rows of a micro-panel of the packed tiles.
const PANEL = Dict(("Float64", "default") => 8, ("Float32", "default") => 16,
                   ("ComplexF64", "default") => 4, ("ComplexF32", "default") => 8,
                   ("Float64", "tuned") => 32, ("Float32", "tuned") => 64,
                   ("ComplexF64", "tuned") => 16, ("ComplexF32", "tuned") => 32)
# The left side packs a real type with op(A) transposed from an order of 16.
const TRSM_BEFORE = Dict(
    ("Float32", "default", "left") => [NEVER], ("Float64", "default", "left") => [W256],
    ("ComplexF32", "default", "left") => [W256],
    ("ComplexF64", "default", "left") => [(224, 200, 224, 0)],
    ("Float32", "default", "left_transposed") => [W256, (16, 0, 16, 0)],
    ("Float64", "default", "left_transposed") => [W256, (16, 0, 16, 0)],
    ("ComplexF32", "default", "left_transposed") => [(16, 64, 16, 0)],
    ("ComplexF64", "default", "left_transposed") => [NEVER],
    ("Float32", "tuned", "left") => [NEVER],
    ("Float64", "tuned", "left") => [(128, 128, 128, 0)],
    ("ComplexF32", "tuned", "left") => [NEVER],
    ("ComplexF64", "tuned", "left") => [(192, 0, 192, 160^3)],
    ("Float32", "tuned", "left_transposed") => [W256, (16, 0, 16, 0)],
    ("Float64", "tuned", "left_transposed") => [W256, (16, 0, 16, 0)],
    ("ComplexF32", "tuned", "left_transposed") => [(80, 64, 80, 96^3)],
    ("ComplexF64", "tuned", "left_transposed") => [(48, 64, 48, 0)])

function before(kernel, T, alg, name)
    a_columns, a_rows = (64, 16, 16, 64^3), (16, 4, 8, 0)
    kernel == "gemm" && return [name == "a_columns" ? a_columns :
                                name == "a_rows" ? a_rows : (32, PANEL[(T, alg)], 1, 0)]
    kernel in ("syrk", "herk") && return [name == "plain" ? a_columns : a_rows]
    return TRSM_BEFORE[(T, alg, name)]
end

fmt((m, w)) = "$(round(m; digits = 3)) / $(round(w; digits = 2))"
name(x) = x == typemax(Int) ? "never" : string(x)
cube(w) = w == 0 ? "0" : (c = round(Int, cbrt(w)); c^3 == w ? "$(c)^3" : string(w))
show_threshold(t) = "PackThreshold($(join(name.(t[1:3]), ", ")), $(cube(t[4])))"
