using InnerBLAS, Chairmarks, LinearAlgebra, Random

const IB = InnerBLAS
BLAS.set_num_threads(1)

function time_ns(f::F) where {F}
    samples = Chairmarks.benchmark(nothing, nothing,
                                   () -> Base.donotdelete(f()), nothing;
                                   seconds=0.025, evals=1).samples
    return (minimum(s.time for s in samples) * 1e9,
            any(s.allocs > 0 for s in samples))
end

println("kernel,type,m,n,algorithm,round,ns,allocated")
for T in (Float64, ComplexF64, Float32, ComplexF32), n in (4096, 16384)
    x = randn(Xoshiro(20 + n), T, n)
    W, U = typeof(IB.default_algorithm(IB.nrm2, x)).parameters
    algorithms = Pair{String,Any}["default" => IB.Vectorized{W,U}()]
    if isdefined(IB, :Nrm2Sequential)
        push!(algorithms, "sequential" => IB.Nrm2Sequential{W,U}())
        @assert isequal(IB.nrm2(x, algorithms[1].second),
                        IB.nrm2(x, algorithms[2].second))
    end
    for round in 1:4
        for (name, alg) in (isodd(round) ? algorithms : reverse(algorithms))
            ns, allocated = time_ns(() -> IB.nrm2(x, alg))
            println("nrm2,", T, ",0,", n, ",", name, ",", round, ",", ns,
                    ",", allocated)
        end
    end
end

for T in (Float64, Float32, ComplexF64, ComplexF32), n in (256, 4096)
    W = IB.default_width(T)
    for m in unique((W, W + 1, W + W ÷ 2, 2W - 2, 2W - 1, 2W))
        rng = Xoshiro(100 + m + n)
        A = randn(rng, T, m, n)
        x = randn(rng, T, n)
        y = zeros(T, m)
        α = real(T)(0.7)
        f = () -> IB.gemv!('N', α, A, x, zero(real(T)), y)
        for round in 1:4
            ns, allocated = time_ns(f)
            println("gemv,", T, ",", m, ",", n, ",default,", round, ",", ns,
                    ",", allocated)
        end
    end
end
