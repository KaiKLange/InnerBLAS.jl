include("common.jl")

function structured(f::F, ::Type{T}, m, n, alg::G, label) where {F,T,G}
    rng = Xoshiro(7723 + m + 17n)
    dense = f === IB.symm! || f === IB.hemm!
    A = randn(rng, T, m, dense ? m : n)
    B = randn(rng, T, m, n)
    C0 = randn(rng, T, m, dense ? n : m)
    C = similar(C0)
    bytes(a) = dense ? IB.symm_workspace_size(T, 'L', m, n, a) :
                       IB.syrk_workspace_size(T, m, n, a)
    call(a, w) = dense ? f('L', 'L', 1, A, B, 0, C, w, a) : f('L', 'N', 1, A, 0, C, w, a)
    d = IB.Fast()
    wd, wa = zeros(UInt8, bytes(d)), zeros(UInt8, bytes(alg))
    compare("$f/$T/$m/$n/$label", () -> call(d, wd), () -> call(alg, wa), C, C0)
end

for T in (ComplexF64, ComplexF32), f in (IB.symm!, IB.hemm!, IB.syrk!, IB.herk!)
    isempty(ARGS) || string(T) in ARGS || continue
    for (m,n) in ((64,64), (127,65), (256,256))
        for file in (:default, :neon, :avx512)
            structured(f, T, m, n, IB.Fast(IB.gemm_profile(T, file)), file)
        end
        if isdefined(IB, :measure_structured_profile)
            p, times = IB.measure_structured_profile(f, T, m, n; rounds=5)
            structured(f, T, m, n, IB.Fast(p), "selected/$(p.register_file)")
        end
    end
end
