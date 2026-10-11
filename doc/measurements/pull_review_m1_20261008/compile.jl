# First-call times of the unpacked algorithms of the :neon and :avx512
# profiles, which the package image does not hold, so that a caller of
# `gemm_profile` or `Tuned` compiles them at the first call.
#
# Usage, in a fresh process per source:
#   julia --project=bench -t 1 compile.jl <snapshot holding src/> <label>
#
# The snapshot is included as a module, so both sources compile everything
# at run time. The reference kernel of each call is called first, so that
# the entry points shared by all algorithms are compiled before the timed
# calls. Appends to compile.csv: label, kernel, type, profile, flags, seconds.
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
using LinearAlgebra, Printf
module Snap
include(joinpath(ARGS[1], "src", "InnerBLAS.jl"))
end
const IB = Snap.InnerBLAS
const LABEL = ARGS[2]
out = open(joinpath(@__DIR__, "compile.csv"), "a")
row(xs...) = (println(out, join((LABEL, xs...), ',')); flush(out))

for T in (Float64, ComplexF64), profile in (:neon, :avx512)
    p = IB.gemm_profile(T, profile)
    op = T <: Complex ? 'C' : 'T'
    for (ta, tb) in (('N', 'N'), ('N', op), (op, 'N'), (op, op))
        A, C = randn(T, 9, 9), zeros(T, 9, 3)
        B = tb == 'N' ? randn(T, 9, 3) : randn(T, 3, 9)
        IB.gemm!(ta, tb, one(T), A, B, zero(T), C, IB.Reference())
        t = @elapsed IB.gemm!(ta, tb, one(T), A, B, zero(T), C, p.unpacked)
        row("gemm", T, profile, string(ta, tb), t)
    end
    for trans in ('N', op)
        A, C = randn(T, 9, 9), zeros(T, 9, 9)
        if T <: Complex
            IB.herk!('L', trans, 1.0, A, 0.0, C, IB.Reference())
            t = @elapsed IB.herk!('L', trans, 1.0, A, 0.0, C, p.unpacked)
        else
            IB.syrk!('L', trans, one(T), A, zero(T), C, IB.Reference())
            t = @elapsed IB.syrk!('L', trans, one(T), A, zero(T), C, p.unpacked)
        end
        row("syrk", T, profile, string('L', trans), t)
    end
    for trans in ('N', op)
        A = Matrix(UpperTriangular(randn(T, 9, 9))) + 4I
        B = randn(T, 9, 3)
        IB.trsm!('L', 'U', trans, 'N', one(T), A, copy(B), IB.Reference())
        t = @elapsed IB.trsm!('L', 'U', trans, 'N', one(T), A, copy(B), p.trsm)
        row("trsm", T, profile, string("LU", trans), t)
    end
end
close(out)
