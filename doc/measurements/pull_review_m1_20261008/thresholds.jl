# The default thresholds that b2c9ab4 changed, on this machine.
#
# Usage: julia --project=bench -t 1 thresholds.jl <eff4a3d snapshot>
#
# b2c9ab4 changed 7 thresholds of gemm! and 2 of syrk! in the :default entry of
# GEMM_THRESHOLDS, which the default algorithm uses on every machine and the
# :neon profile takes; the search ran on a Xeon W-2145. The choice changes
# only on the shapes where the threshold of eff4a3d and that of fbe67a8
# disagree. This script takes the shapes of the default algorithm from the
# Xeon record (doc/measurements/bysize_thresholds_skylake-avx512_20261009,
# sample and validate), finds those of each changed group where the two
# thresholds disagree, and times there, as the record's sweep.jl does, the
# unpacked fallback (the default without a workspace) and the packed
# algorithm with a workspace: 2 rounds in alternating order, the least of
# each, Chairmarks with 0.02 s. Writes thresholds.csv: one line per shape,
# with the choices of both thresholds and the times of this machine and of
# the Xeon record.
include(joinpath(@__DIR__, "common.jl"))
const REC = joinpath(ROOT, "doc", "measurements", "bysize_thresholds_skylake-avx512_20261009")
const TYPEMAP = Dict("Float64" => Float64, "Float32" => Float32, "ComplexF64" => ComplexF64,
                     "ComplexF32" => ComplexF32)

# The threshold (form) of a case, and its rows, columns and inner dimension.
gemm_form(case) = case[1] == 'N' ? :a_columns : case[2] == 'N' ? :a_rows : :both
rank_k_form(case) = case[2] == 'N' ? :rank_k : :rank_k_transposed
convert_threshold(t) = NEW.PackThreshold(t.rows, t.cols, t.k, t.work)
entry(M, T, form) = getfield(getfield(M.GEMM_THRESHOLDS.default, Symbol(T)), form)

t_pure(f) = (f(); (@b f() seconds = 0.02).time)
function paired(fu, fp)
    tu, tp = Inf, Inf
    for r in 1:2
        for which in (isodd(r) ? (:u, :p) : (:p, :u))
            if which === :u
                tu = min(tu, t_pure(fu))
            else
                tp = min(tp, t_pure(fp))
            end
        end
    end
    return tu, tp
end

out = open(joinpath(@__DIR__, "thresholds.csv"), "w")
println(out, "kernel,T,set,case,form,d1,d2,d3,old_packs,new_packs,m1_unpacked,m1_packed," *
             "xeon_unpacked,xeon_packed")
counts = Dict{Tuple{String,String,Symbol},Vector{Int}}()
for kind in ("gemm", "syrk"), set in ("sample", "validate")
    for line in readlines(joinpath(REC, "$(kind)_$(set).tsv"))[2:end]
        f = split(line, '\t')
        f[3] == "default" || continue
        T = TYPEMAP[f[2]]
        case = f[4]
        d1, d2, d3 = parse.(Int, f[5:7])
        form = kind == "gemm" ? gemm_form(case) : rank_k_form(case)
        told, tnew = convert_threshold(entry(OLD, T, form)), entry(NEW, T, form)
        told == tnew && continue
        rows, cols, k = kind == "gemm" ? (form === :both ? (d2, d1, d3) : (d1, d2, d3)) :
                        (d1, d1, d2)
        po, pn = NEW.packs(told, rows, cols, k), NEW.packs(tnew, rows, cols, k)
        c = get!(counts, (f[1], string(T), form), [0, 0])
        c[1] += 1
        po == pn && continue
        c[2] += 1
        rng = Xoshiro(hash((kind, set, case, d1, d2, d3)))
        alg = NEW.default_algorithm(NEW.gemm!, zeros(T, 0, 0), zeros(T, 0, 0), zeros(T, 0, 0))
        if kind == "gemm"
            m, n, kk = d1, d2, d3
            ta, tb = case[1], case[2]
            A = ta == 'N' ? randn(rng, T, m, kk) : randn(rng, T, kk, m)
            B = tb == 'N' ? randn(rng, T, kk, n) : randn(rng, T, n, kk)
            C = zeros(T, m, n)
            ws = zeros(UInt8, NEW.gemm_workspace_size(T, m, n, kk, alg.packed))
            fu = () -> NEW.gemm!(ta, tb, one(T), A, B, zero(T), C, alg)
            fp = () -> NEW.gemm!(ta, tb, one(T), A, B, zero(T), C, ws, alg.packed)
        else
            n, kk = d1, d2
            trans = case[2]
            A = trans == 'N' ? randn(rng, T, n, kk) : randn(rng, T, kk, n)
            C = zeros(T, n, n)
            ws = zeros(UInt8, NEW.syrk_workspace_size(T, n, kk, alg.packed))
            if T <: Complex
                fu = () -> NEW.herk!('L', trans, 1.0, A, 0.0, C, alg)
                fp = () -> NEW.herk!('L', trans, 1.0, A, 0.0, C, ws, alg.packed)
            else
                fu = () -> NEW.syrk!('L', trans, one(T), A, zero(T), C, alg)
                fp = () -> NEW.syrk!('L', trans, one(T), A, zero(T), C, ws, alg.packed)
            end
        end
        tu, tp = paired(fu, fp)
        println(out, join((f[1], T, set, case, form, d1, d2, d3, po, pn, tu, tp, f[8], f[9]), ','))
        flush(out)
    end
    println(kind, ' ', set, " done")
    flush(stdout)
end
close(out)
for ((kernel, T, form), (shapes, differ)) in sort!(collect(counts); by=first)
    println(kernel, ' ', T, ' ', form, ": ", shapes, " shapes, ", differ, " with another choice")
end
