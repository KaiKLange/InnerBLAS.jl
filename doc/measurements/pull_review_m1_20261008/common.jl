# Shared setup of the scripts of this review. ARGS[1] is a source snapshot of
# eff4a3d, the commit before the reviewed ones, holding src/. It is included
# as a module of its own next to the current package (fbe67a8), in one
# process: the snapshot is compiled at run time, the package comes from its
# image. Further arguments belong to the script.
using InnerBLAS, Chairmarks, Random, Printf, Statistics, LinearAlgebra
const ROOT = normpath(joinpath(@__DIR__, "..", "..", ".."))
push!(LOAD_PATH, ROOT)
module Before
include(joinpath(ARGS[1], "src", "InnerBLAS.jl"))
end
const OLD = Before.InnerBLAS
const NEW = InnerBLAS
BLAS.set_num_threads(1)

const TYPES = (Float64, Float32, ComplexF64, ComplexF32)
opletter(T) = T <: Complex ? 'C' : 'T'
same(a, b) = size(a) == size(b) && all(isequal.(a, b))

# A triangular matrix of order k with a dominant diagonal. Its other triangle
# is NaN with `poison`, zero otherwise; with `unit`, the diagonal is NaN too.
function tri(rng, T, k, uplo; poison::Bool=false, unit::Bool=false)
    A = randn(rng, T, k, k) ./ max(k, 1)
    for i in 1:k
        A[i, i] = 1 + rand(rng)
    end
    for j in 1:k, i in 1:k
        if (uplo == 'U' ? i > j : i < j)
            A[i, j] = poison ? T(NaN) : zero(T)
        elseif i == j && unit
            A[i, j] = T(NaN)
        end
    end
    return A
end

# Seconds per call of f(c), with c a copy of x0 restored before each batch of
# nb calls: the least over the samples of Chairmarks, and whether a sample
# allocated.
function tbatch(f, x0, nb::Int; seconds=0.012)
    copies = [copy(x0) for _ in 1:nb]
    setup = () -> (foreach(c -> copyto!(c, x0), copies); copies)
    run = cs -> (for c in cs
                     f(c)
                 end)
    b = Chairmarks.benchmark(nothing, setup, run, nothing; seconds, evals=1)
    return minimum(s.time for s in b.samples) / nb, any(s -> s.allocs > 0, b.samples)
end
# Calls per batch for about 2 µs per sample: the clock of an Apple M1 ticks
# every 41.7 ns.
batch_for(t) = clamp(ceil(Int, 2e-6 / max(t, 1e-9)), 1, 64)

# The tile parameters of an Unpacked algorithm of either source.
tile_params(a) = Tuple(typeof(a).parameters)
