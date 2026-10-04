# Prints, for each type, pair of flags and size, the time per call of the
# InnerBLAS reference loops, default and best tile and of OpenBLAS and MKL
# from the .tsv files of gemm_compare.jl, and the ratios of the InnerBLAS
# default and of its best tile to each library. Below 1, InnerBLAS is faster.
#
# Usage: julia ratios.jl gemm_innerblas.tsv gemm_openblas.tsv gemm_mkl.tsv

t = Dict{NTuple{5,String},Float64}()
for path in ARGS, line in eachline(path)
    p = split(line, '\t')
    length(p) == 7 || continue
    t[(p[1], p[2], p[3], p[4], p[5])] = parse(Float64, p[6])
end
keys_ = sort(unique((k[3], k[4], parse(Int, k[5])) for k in keys(t)))
fmt(x) = x < 1e3 ? "$(round(x; sigdigits=3)) ns" :
         x < 1e6 ? "$(round(x / 1e3; sigdigits=3)) µs" : "$(round(x / 1e6; sigdigits=3)) ms"
println("| type | flags | n | reference | default | best tile | OpenBLAS | MKL | ",
        "default / OpenBLAS | default / MKL | best / OpenBLAS | best / MKL |")
println("|---|---|---|---|---|---|---|---|---|---|---|---|")
for (T, f, n) in keys_
    key(name) = ("innerblas", name, T, f, string(n))
    d = t[key("default")]
    ref = haskey(t, key("reference")) ? fmt(t[key("reference")]) : "-"
    tiles = [(k[2], v) for (k, v) in t if k[1] == "innerblas" &&
                                         k[2] ∉ ("default", "reference") && k[3] == T &&
                                         k[4] == f && k[5] == string(n)]
    bname, b = argmin(last, tiles)
    o = t[("openblas", "library", T, f, string(n))]
    m = t[("mkl", "library", T, f, string(n))]
    r(x) = round(x; digits=2)
    println("| $T | $f | $n | $ref | $(fmt(d)) | $(fmt(b)) ($bname) | $(fmt(o)) | ",
            "$(fmt(m)) | $(r(d / o)) | $(r(d / m)) | $(r(b / o)) | $(r(b / m)) |")
end
