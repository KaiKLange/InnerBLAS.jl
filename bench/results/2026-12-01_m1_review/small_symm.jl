# Warm task scratch before timing. Alternate arms within independently seeded blocks.
using InnerBLAS, LinearAlgebra, Random, TOML
const IB = InnerBLAS
function borrowed(f::F, side, A, B, C) where {F}
    dims = (side, size(C)...)
    return IB.with_task_workspace(f, IB.Fast(), eltype(C), dims, side, 'U', one(real(eltype(C))), A, B, zero(real(eltype(C))), C)
end
plain(f::F, side, A, B, C) where {F} = f(side, 'U', one(real(eltype(C))), A, B, zero(real(eltype(C))), C)
include("paired_trials.jl")
function measure(::Type{T}, f::F, side, n, seed) where {T,F}
    rng = Xoshiro(seed)
    A,B,C = randn(rng,T,n,n), randn(rng,T,n,n), zeros(T,n,n)
    S = f === IB.symm! ? Symmetric(A) : Hermitian(A)
    expected = side == 'L' ? S*B : B*S
    baseline() = (plain(f, side, A, B, C); nothing)
    candidate() = (borrowed(f, side, A, B, C); nothing)
    for arm in (baseline, candidate)
        arm()
        @assert norm(C-expected) <= 8n*eps(real(T))*norm(A)*norm(B)
    end
    allocations = [(@allocated baseline()), (@allocated candidate())]
    timing = paired_trials(rng, baseline, candidate, ())
    return (; type=string(T), kernel=string(nameof(f)),side=string(side),n,seed,allocations,timing...)
end
BLAS.set_num_threads(1)
record_trials(ARGS[2], @__FILE__) do
    [measure(T, f, side, n, parse(Int,ARGS[1])) for
            T in (Float32,Float64,ComplexF32,ComplexF64) for f in (IB.symm!, IB.hemm!) for side in "LR" for n in (2,4,8,16,24,32,48,63)]
end
