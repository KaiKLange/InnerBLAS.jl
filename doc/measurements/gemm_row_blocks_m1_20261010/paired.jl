# Run from the repository root with --project=bench, after blocks.jl.
# All wrappers are warmed before six rounds with alternating order.
using InnerBLAS, Chairmarks, Random, LinearAlgebra
const IB = InnerBLAS
BLAS.set_num_threads(1)
make(A, B, C, alg) = () -> IB.gemm!('T', 'N', one(eltype(C)), A, B, zero(eltype(C)), C, alg)
make(A, B, C, alg, ws) = () -> IB.gemm!('T', 'N', one(eltype(C)), A, B, zero(eltype(C)), C, ws, alg)
function timing(f)
    b = @b f() seconds=0.03
    @assert b.allocs == 0 && b.bytes == 0
    return b.time * 1e9
end
function main()
    rng = Xoshiro(25835)
    cases = []
    for T in (Float64, Float32), (tile, R, KU) in (("default", 1, 1), ("avx512", 4, 2)),
        (m,n,k) in ((96,96,96), (64,64,256))
        W = 64 ÷ sizeof(T)
        A, B, C = randn(rng,T,k,m), randn(rng,T,k,n), fill(T(NaN),m,n)
        ref = IB.gemm!('T','N',one(T),A,B,zero(T),copy(C),IB.Reference())
        for KB in (1 << e for e in 0:trailing_zeros(W))
            f = make(A,B,C,IB.Unpacked{W,R,6,KU,KB}())
            @assert isequal(f(),ref)
            push!(cases, (("blocks",string(T),tile,m,n,k,string(KB),"-"),f))
        end
    end
    # A local probe of real TN packing decisions, not a threshold fit.
    for T in (Float64, Float32)
        p = IB.gemm_profile(T,:neon)
        m0,n0,k0 = T === Float64 ? (12,8,43) : (6,12,24)
        shapes = unique(vcat([(m,n0,96) for m in m0-1:m0+1],
                             [(m0,n,96) for n in n0-1:n0+1],
                             [(m0,n0,k) for k in k0-1:k0+1],
                             [(96,96,96),(64,64,256)]))
        for (m,n,k) in shapes
            A, B, C = randn(rng,T,k,m),randn(rng,T,k,n),fill(T(NaN),m,n)
            ref = IB.gemm!('T','N',one(T),A,B,zero(T),copy(C),IB.Reference())
            ws = zeros(UInt8,IB.gemm_workspace_size(T,m,n,k,p.packed))
            chosen = IB.packs(p.bysize.a_rows,m,n,k) ? "packed" : "unpacked"
            for (label,alg) in (("unpacked",p.unpacked),("packed",p.packed),("bysize",p.bysize))
                f = label == "unpacked" ? make(A,B,C,alg) : make(A,B,C,alg,ws)
                @assert isequal(f(),ref)
                push!(cases,(("threshold",string(T),"neon",m,n,k,label,chosen),f))
            end
        end
    end
    for (_,f) in cases
        timing(f)
    end
    println("kind\ttype\ttile\tm\tn\tk\tvariant\tchosen\tround\tns")
    for round in 1:6
        order = isodd(round) ? eachindex(cases) : reverse(eachindex(cases))
        for i in order
            labels,f = cases[i]
            println(join((labels...,round,timing(f)),'\t'))
        end
        flush(stdout)
    end
end
main()
