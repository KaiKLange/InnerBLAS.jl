# Times the default Float64 shapes of a set of
# `doc/measurements/bysize_thresholds_skylake-avx512_20261009` that read the
# rows of `A`: `gemm!` with `op(A)` transposed and `op(B) = B` (`a_rows`)
# and `syrk!` with `op(A)` transposed. For each shape: the default `BySize`
# without a workspace (the unpacked fallback), which reads the rows of `A`
# in blocks of 32 bytes (`Unpacked{8,1,6,1,4}`), the same `BySize` with whole
# vectors (`Unpacked{8,1,6,1,8}`), and the packed algorithm with a
# workspace, `α = 1` and `β = 0`. Writes the lines of the set in its format,
# with the algorithm `default` for blocks of 32 bytes and `whole` for whole
# vectors; both carry the same time of the packed algorithm. The first line
# of stderr names the targets of the loaded package image.
#
# Usage, from the repository root, with a package image of one partition:
#   taskset -c 2 julia --project=bench <this file> gemm_sample.tsv > a_rows_sample.tsv
#   taskset -c 2 julia --project=bench <this file> syrk_sample.tsv > syrk_sample.tsv

using InnerBLAS, LinearAlgebra, Random, Chairmarks
const IB = InnerBLAS

let p = Base.pkgorigins[Base.PkgId(InnerBLAS)].cachepath
    println(stderr, [x.name for x in Base.parse_image_targets(Base.parse_cache_header(p)[6])])
end

const SET = joinpath(@__DIR__, "..", "bysize_thresholds_skylake-avx512_20261009", ARGS[1])
t_pure(f) = (f(); (@b f() seconds=0.02).time)

function main()
    rng = Xoshiro(35)
    d = IB.default_gemm(Float64)
    d.unpacked === IB.Unpacked{8,1,6,1,4}() || error("the default is $(d.unpacked)")
    whole = IB.BySize(IB.Unpacked{8,1,6,1,8}(), d.packed, d.a_columns, d.a_rows, d.both,
                      d.trsm, d.trsm_transposed, d.rank_k, d.rank_k_transposed)
    println("kernel\tT\talg\tcase\td1\td2\td3\tunpacked\tpacked")
    for line in Iterators.drop(eachline(SET), 1)
        f = split(line, '\t')
        (f[2] == "Float64" && f[3] == "default" && f[4] in ("TN", "LT")) || continue
        if f[1] == "gemm"
            m, n, k = parse.(Int, f[5:7])
            A, B, C = randn(rng, k, m), randn(rng, k, n), zeros(m, n)
            ws = zeros(UInt8, IB.gemm_workspace_size(Float64, m, n, k, d.packed))
            run = alg -> IB.gemm!('T', 'N', 1.0, A, B, 0.0, C, alg)
            tp = t_pure(() -> IB.gemm!('T', 'N', 1.0, A, B, 0.0, C, ws, d.packed))
        else
            n, k = parse.(Int, f[5:6])
            A, C = randn(rng, k, n), zeros(n, n)
            ws = zeros(UInt8, IB.syrk_workspace_size(Float64, n, k, d.packed))
            run = alg -> IB.syrk!('L', 'T', 1.0, A, 0.0, C, alg)
            tp = t_pure(() -> IB.syrk!('L', 'T', 1.0, A, 0.0, C, ws, d.packed))
        end
        tb = t_pure(() -> run(d))
        tw = t_pure(() -> run(whole))
        for (name, tu) in (("default", tb), ("whole", tw))
            println(join((f[1], f[2], name, f[4:7]..., round(tu; sigdigits=4),
                          round(tp; sigdigits=4)), '\t'))
        end
        flush(stdout)
    end
end

main()
