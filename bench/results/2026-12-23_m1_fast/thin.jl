include("common.jl")
function thin(::Type{T}, m, n, k, pad, mode) where {T}
    rng = Xoshiro(9003 + m + 17n + 41k + 53pad)
    A = view(randn(rng, T, m + pad, k), 1:m, :)
    B = randn(rng, T, n, k)
    C = view(zeros(T, m + pad, n), 1:m, :)
    C0 = randn(rng, T, m, n)
    d = IB.default_gemm(T)
    alg = mode != "fast" ? d.packed : IB.Fast()
    ws = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, alg))
    base = zeros(UInt8, IB.gemm_workspace_size(T, m, n, k, d))
    f(a,w) = IB.gemm!('N', 'C', -1.0, A, B, 1.0, C, w, a)
    candidate() = mode == "policy" ?
        IB.gemm_checked!(IB.NoTrans(), IB.ConjTrans(), -1.0, A, B, 1.0, C, ws,
                         IB.Fast(), Val(:x86_64)) : f(alg, ws)
    compare("$T/$m/$n/$k/$pad/$(mode)", () -> f(d,base), candidate, C, C0)
end
for T in (ComplexF64, ComplexF32), (m,n,k,p) in (
        (4096,8,16,0), (4096,4,32,0), (4096,8,32,0), (4096,10,64,3),
        (8192,8,32,3), (16384,4,32,0), (16384,8,64,0), (16384,10,32,3),
        (4097,7,33,0), (8193,9,47,1), (12013,11,63,3), (16383,6,64,0))
    for mode in ("fast", "packed")
        thin(T,m,n,k,p,mode)
    end
    isdefined(IB, :thin_complex) && thin(T,m,n,k,p,"policy")
end
