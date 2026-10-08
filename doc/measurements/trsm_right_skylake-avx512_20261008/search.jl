# The search for the thresholds of the right side's `BySize` of `trsm!` on the
# records of `sweep.jl`, the set `sample` and the set `validate`.
#
# A group is a type, algorithm and flag of `op(A)`: `plain` for `op(A) = A`
# (both triangles) and `transposed`. Each `TrsmThreshold` takes the rows of
# `B` as rows and the order of `A` as columns and inner dimension. The columns
# of `B` are aligned when its first element and the stride of its columns are
# both multiples of 64 bytes. The rule of 08d29ea packs by `size` and by the
# span of the stride (`aliased` and `span`), whatever the alignment; the new
# rule adds `unaligned`, which packs `B` at least that large with columns
# that are not aligned.
#
# For a pool of shapes, the search takes every `PackThreshold(rows, cols, 0,
# work)` with rows from `ROWS`, columns from `COLS` and work from `WORK`, and
# returns the simplest (the fewest nonzero fields, then the smallest largest
# ratio) among those within 0.001 of the best geometric mean of the time of
# the choice divided by the lesser time of the two algorithms. It runs on
# `sample` and on `validate`, and scores the threshold of each on the set
# that it did not see, against the rule of 08d29ea. A group takes
# `unaligned` when both gain at least 0.001 in the mean on the set that they
# did not see; it then takes the threshold of the search on both sets
# together. Prints, for each group: the mean and largest ratio of the rule of
# 08d29ea and of the threshold of each search on the set that it did not see,
# the threshold of both, the scores before and after on both sets, on all
# shapes and on the unaligned ones, and the decision.
#
# Usage: julia search.jl sample.tsv validate.tsv

const NEVER = typemax(Int)
# (size, span, aliased) at 08d29ea, as `TRSM_THRESHOLDS`.
const BEFORE = let real(span, k) = ((NEVER, NEVER, NEVER, NEVER), span, (0, 0, k, 0)),
    complex_default = ((256, 64, 64, 0), 64 * 1024, (0, 0, 48, 0))

    Dict(("Float32", "default") => real(1024 * 1024, 64),
         ("Float64", "default") => real(512 * 1024, 64),
         ("ComplexF32", "default") => complex_default,
         ("ComplexF64", "default") => complex_default,
         ("Float32", "tuned") => real(1536 * 1024, 96),
         ("Float64", "tuned") => real(1536 * 1024, 96),
         ("ComplexF32", "tuned") => real(1024 * 1024, 0),
         ("ComplexF64", "tuned") => real(1024 * 1024, 0))
end
const BYTES = Dict("Float32" => 4, "Float64" => 8, "ComplexF32" => 8, "ComplexF64" => 16)
const ROWS = [0, 8, 16, 24, 32, 48, 64, 96, 128, 192, 256, 384, 512, 768, 1024, 1536,
              2048, NEVER]
const COLS = [0, 2, 3, 4, 6, 8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256, NEVER]
const WORK = [0; [x^3 for x in (8, 12, 16, 24, 32, 48, 64, 96, 128, 160, 192, 256)]]
const CANDIDATES = [(r, c, 0, w) for r in ROWS, c in COLS, w in WORK
                    if !(c == NEVER && r != NEVER)]

# A shape: rows of B, order of A, stride of B in bytes, whether its columns are
# aligned, and the unpacked and packed seconds.
const Shape = Tuple{Int,Int,Int,Bool,Float64,Float64}

function load(file)
    groups = Dict{NTuple{3,String},Vector{Shape}}()
    for line in Iterators.drop(eachline(file), 1)
        T, alg, case, m, k, ld, offset, tu, tp = split(line, '\t')
        e = BYTES[T]
        bytes, first = parse(Int, ld) * e, parse(Int, offset) * e
        aligned = (bytes | first) % 64 == 0
        push!(get!(groups, (T, alg, case[3] == 'N' ? "plain" : "transposed"), Shape[]),
              (parse(Int, m), parse(Int, k), bytes, aligned, parse(Float64, tu),
               parse(Float64, tp)))
    end
    return groups
end

packs((r, c, k, w), (rows, cols, kk)) =
    rows >= r && cols >= c && kk >= k && Int128(rows) * cols * kk >= w
spans(k, bytes, span) = k > 0 && k >= cld(span, 1 << trailing_zeros(bytes))
packs_before((size, span, aliased), (m, k, bytes)) =
    packs(size, (m, k, k)) || (packs(aliased, (m, k, k)) && spans(k, bytes, span))
packs_after(before, unaligned, (m, k, bytes, aligned)) =
    packs_before(before, (m, k, bytes)) || (!aligned && packs(unaligned, (m, k, k)))

function score(choose, shapes)
    s, worst = 0.0, 1.0
    for (m, k, bytes, aligned, tu, tp) in shapes
        x = choose((m, k, bytes, aligned)) ? tp / min(tu, tp) : tu / min(tu, tp)
        s += log(x)
        worst = max(worst, x)
    end
    return exp(s / max(length(shapes), 1)), worst
end
score_before(before, shapes) = score(d -> packs_before(before, d[1:3]), shapes)
score_after(before, t, shapes) = score(d -> packs_after(before, t, d), shapes)

# The threshold `unaligned` for the shapes with columns that are not aligned.
function search(before, shapes)
    shapes = filter(s -> !s[4], shapes)
    means = [score_after(before, t, shapes)[1] for t in CANDIDATES]
    best = minimum(means)
    near = [(score_after(before, t, shapes)[2], t) for (m, t) in zip(means, CANDIDATES)
            if m <= best * 1.001]
    return last(near[argmin([(count(!=(0), t), w) for (w, t) in near])])
end

fmt((m, w)) = "$(round(m; digits = 3)) / $(round(w; digits = 2))"
name(x) = x == NEVER ? "never" : string(x)
cube(w) = w == 0 ? "0" : (c = round(Int, cbrt(w)); c^3 == w ? "$(c)^3" : string(w))
show_threshold(t) = "PackThreshold($(join(name.(t[1:3]), ", ")), $(cube(t[4])))"

if abspath(PROGRAM_FILE) == @__FILE__
    sample, validate = load(ARGS[1]), load(ARGS[2])
    println("group\tbefore on validate\tsample on validate\tbefore on sample\t",
            "validate on sample\tunaligned\tbefore\tafter\tbefore, unaligned\t",
            "after, unaligned\tdecision")
    for key in sort!(collect(keys(sample)))
        b = BEFORE[key[1:2]]
        s, v = search(b, sample[key]), search(b, validate[key])
        vs, vb = score_after(b, s, validate[key]), score_before(b, validate[key])
        sv, sb = score_after(b, v, sample[key]), score_before(b, sample[key])
        all = [sample[key]; validate[key]]
        t = search(b, all)
        unaligned = filter(s -> !s[4], all)
        change = vs[1] <= vb[1] / 1.001 && sv[1] <= sb[1] / 1.001
        println(join(key, ' '), '\t', fmt(vb), '\t', fmt(vs), '\t', fmt(sb), '\t',
                fmt(sv), '\t', show_threshold(t), '\t', fmt(score_before(b, all)), '\t',
                fmt(score_after(b, t, all)), '\t', fmt(score_before(b, unaligned)), '\t',
                fmt(score_after(b, t, unaligned)), '\t', change ? "change" : "keep")
    end
end
