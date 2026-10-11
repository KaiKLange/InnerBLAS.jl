# Repeat the recorded cases in probe_cases.tsv in alternating order, and
# check the candidates that avoid packing on larger matrices.
using InnerBLAS, Chairmarks, Random, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
make_gemm(ta, tb, A, B, C, alg) =
    () -> IB.gemm!(ta, tb, one(eltype(C)), A, B, zero(eltype(C)), C, alg)
make_gemm(ta, tb, A, B, C, alg, ws) =
    () -> IB.gemm!(ta, tb, one(eltype(C)), A, B, zero(eltype(C)), C, ws, alg)
make_rank(f, trans, A, C, alg) =
    () -> f('L', trans, one(real(eltype(C))), A, zero(real(eltype(C))), C, alg)
make_rank(f, trans, A, C, alg, ws) =
    () -> f('L', trans, one(real(eltype(C))), A, zero(real(eltype(C))), C, ws, alg)
function timed(f)
    b = @b f() seconds=0.05 evals=1
    @assert b.allocs == 0 && b.bytes == 0
    return b.time
end
function main()
    rng = Xoshiro(11102026)
    println("source\tindex\treason\tkernel\tT\tcase\td1\td2\td3\tround\tunpacked\tpacked")
    for line in Iterators.drop(eachline(joinpath(@__DIR__, "probe_cases.tsv")), 1)
        fields = split(line, '\t')
        source, index, reason, kernel, type, flags, x, y, z = fields
        T = getfield(Base, Symbol(type))
        d1, d2, d3 = parse.(Int, (x, y, z))
        alg = IB.gemm_profile(T, :neon).bysize
        if kernel == "gemm"
            ta, tb = flags
            A = randn(rng, T, ta == 'N' ? (d1,d3) : (d3,d1))
            B = randn(rng, T, tb == 'N' ? (d3,d2) : (d2,d3))
            C = fill(T(NaN), d1, d2)
            ws = zeros(UInt8, IB.gemm_workspace_size(T,d1,d2,d3,alg.packed))
            u, p = make_gemm(ta,tb,A,B,C,alg), make_gemm(ta,tb,A,B,C,alg.packed,ws)
        else
            trans = flags[2]
            A = randn(rng,T,trans == 'N' ? (d1,d2) : (d2,d1))
            C = fill(T(NaN),d1,d1)
            ws = zeros(UInt8,IB.syrk_workspace_size(T,d1,d2,alg.packed))
            f = kernel == "herk" ? IB.herk! : IB.syrk!
            u, p = make_rank(f,trans,A,C,alg), make_rank(f,trans,A,C,alg.packed,ws)
        end
        # Compare both paths on the same data, including NaNs outside a triangle.
        expected = copy(u())
        @assert isequal(p(), expected) (kernel,T,flags,d1,d2,d3)
        timed(u); timed(p)
        for round in 1:6
            if isodd(round)
                tu, tp = timed(u), timed(p)
            else
                tp, tu = timed(p), timed(u)
            end
            println(join((fields...,round,tu,tp),'\t'))
            flush(stdout)
        end
    end
end
main()
