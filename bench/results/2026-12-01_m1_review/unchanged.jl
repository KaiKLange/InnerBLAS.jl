# Both policies receive the same seeded inputs and independent output arrays.
using InnerBLAS, LinearAlgebra, Random, TOML
const IB = InnerBLAS
include("paired_trials.jl")

function operand(f::Union{typeof(IB.asum),typeof(IB.nrm2)}, x, rng, alg)
    R = real(eltype(x))
    result = Ref(zero(R))
    expected = f === IB.asum ? sum(z -> abs(real(z)) + abs(imag(z)), x) : norm(x)
    run = () -> (result[] = f(x, alg); nothing)
    return run, () -> isapprox(result[], expected; rtol=4length(x)*eps(R))
end

function operand(::typeof(IB.axpby!), x, rng, alg)
    R = real(eltype(x))
    y = similar(x)
    a = R(0.7)
    run = () -> (IB.axpby!(a, x, zero(R), y, alg); nothing)
    return run, () -> y ≈ a*x
end

function operand(f::Union{typeof(IB.symv!),typeof(IB.hemv!)}, x, rng, alg)
    T = eltype(x)
    A = randn(rng, T, length(x), length(x))
    M = f === IB.symv! ? Symmetric(A) : Hermitian(A)
    expected = M*x
    y = similar(x)
    run = () -> (f('U', one(real(T)), A, x, zero(real(T)), y, alg); nothing)
    return run, () -> isapprox(y, expected; rtol=4length(x)*eps(real(T)))
end

function measure(f, T, n, seed)
    rng = Xoshiro(seed)
    x = randn(rng, T, n)
    base, oracle1 = operand(f, x, copy(rng), IB.Widened{real(T)}(IB.Fast()))
    alt, oracle2 = operand(f, copy(x), rng, IB.Fast())
    base()
    alt()
    @assert oracle1() && oracle2()
    allocations = [(@allocated base()), (@allocated alt())]
    @assert all(iszero, allocations)
    timing = paired_trials(Xoshiro(seed+79), base, alt, ())
    kernel = f === IB.axpby! ? "axpby" : f === IB.hemv! || f === IB.symv! ? "symv" : string(nameof(f))
    return (; type=string(T), kernel, n, seed, allocations, timing...)
end
BLAS.set_num_threads(1)
record_trials(ARGS[2], @__FILE__) do
    [measure(f, T, n, parse(Int, ARGS[1])) for T in (Float32,Float64,ComplexF32,ComplexF64)
            for f in (IB.asum, IB.nrm2, IB.axpby!, T <: Real ? IB.symv! : IB.hemv!)
            for n in (f === IB.symv! || f === IB.hemv! ? (64,193) : (1023,8192))]
end
