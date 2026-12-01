# The same Fast batch receives a column buffer or the packing workspace query.
using InnerBLAS, LinearAlgebra, Random, TOML
const IB = InnerBLAS
include("paired_trials.jl")

function run!(ws, trans, A, X, Y)
    return IB.gemv_batch!(trans, 1f0, A, X, 0f0, Y, ws, IB.Fast())
end
function measure(n, b, trans, seed)
    rng = Xoshiro(seed)
    A, X = randn(rng, Float32, n, n), randn(rng, Float32, n, b)
    Y = zeros(Float32, n, b)
    ref = (trans == 'N' ? A : transpose(A)) * X
    sizes = [IB.gemv_workspace_size(Float32,n,n), IB.gemv_batch_workspace_size(Float32,n,n,b)]
    @assert sizes[2] > sizes[1]
    work = map(bytes -> zeros(UInt8,bytes), sizes)
    column() = (run!(work[1], trans, A, X, Y); nothing)
    packed() = (run!(work[2], trans, A, X, Y); nothing)
    column()
    baseline = copy(Y)
    packed()
    @assert isequal(baseline,Y) && norm(Y-ref) <= 4n*eps(Float32)*norm(A)*norm(X)
    allocations = [(@allocated column()), (@allocated packed())]
    @assert all(iszero, allocations)
    timing = paired_trials(rng, column, packed, ())
    return (; n,b,trans=string(trans),seed,sizes,allocations,timing...)
end
BLAS.set_num_threads(1)
record_trials(ARGS[2], @__FILE__) do
    [measure(n,b,t,parse(Int,ARGS[1])) for n in (512,768) for b in (8,16) for t in "NT"]
end
