using InnerBLAS, LinearAlgebra, Random, SHA, TOML
const IB = InnerBLAS
module Cal
include(joinpath(pwd(), "bench", "harness.jl"))
end
BLAS.set_num_threads(1)
Cal.check_measurement_settings()

function fixture(T, n, f, op)
    rng = Xoshiro(20261217 + n)
    A, U = randn(rng, T, n, n), randn(rng, T, n, n)
    C = zeros(T, n, n)
    alg = IB.Split(IB.Fast())
    ws = zeros(UInt8, IB.sycong_workspace_size(T, op, n, n, alg))
    a, b = real(T)(0.75), zero(real(T))
    run = () -> f('L', op, 'U', a, A, U, b, C, ws, alg)
    H = f === IB.hecong! ? Hermitian(A, :U) : Symmetric(A, :U)
    V = f === IB.hecong! ? adjoint(U) : transpose(U)
    ref = op == 'N' ? a * U * H * V : a * V * H * U
    run()
    err = norm(LowerTriangular(C - ref)) / norm(LowerTriangular(ref))
    @assert err <= 12n * eps(real(T))
    @assert (@allocated run()) == 0
    return (; run, err, bits=bytes2hex(sha256(reinterpret(UInt8, vec(C)))))
end

function sample(run::F, n) where {F}
    start = time_ns()
    for _ in 1:n
        run()
    end
    return (time_ns() - start) / n
end

function measure()
    cases = [(T,n,f,op) for T in (Float64,ComplexF64) for n in (2,16,37,97)
             for f in (IB.sycong!,IB.hecong!) for op in ('N',f === IB.sycong! ? 'T' : 'C')]
    fixtures = [fixture(case...) for case in cases]
    buffers = Cal.calibration_buffers(;callers=1)
    Cal.calibrate(;buffers)
    reps = [clamp(ceil(Int, 200000 / sample(x.run, 5)),1,4096) for x in fixtures]
    rng = Xoshiro(417)
    cache = Base.pkgorigins[Base.PkgId(IB)].cachepath
    hash = bytes2hex(open(sha256, Base.ocachefile_from_cachefile(cache)))
    for attempt in 1:4
        times = [Float64[] for _ in fixtures]
        GC.gc()
        before = Cal.calibrate(;buffers)
        for _ in 1:11, i in randperm(rng, length(cases))
            push!(times[i], sample(fixtures[i].run, reps[i]))
        end
        after = Cal.calibrate(;buffers)
        drift = Cal.calibration_drift(before,after)
        rows = [Dict("case"=>join(cases[i],"/"), "bits"=>x.bits, "error"=>x.err, "ns"=>times[i])
                for (i,x) in enumerate(fixtures)]
        open(ARGS[1] * "-$attempt.toml","w") do io
            TOML.print(io,Dict("image"=>hash,"before"=>before,"after"=>after,"drift"=>drift,"rows"=>rows))
        end
        @show attempt drift
        drift <= 0.05 && break
    end
end
measure()
