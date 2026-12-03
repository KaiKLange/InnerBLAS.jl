# symv! with Fast() by order, triangle, β, workspace and offset of y within a
# cache line, against the BLAS of the session at one thread.
#
#   LABEL=<tree> [LIB=mkl] [SEED=1] taskset -c 5 julia --startup-file=no --project=. -t1 \
#       bench/results/2026-12-03_xeon_symv_blocks/symv_fast.jl
#
# LIB=mkl loads MKL from the environment of bench/ before the measurements;
# the default is OpenBLAS. The package comes from the active project, so that
# its package image is the one of the tests.
using InnerBLAS, LinearAlgebra, Random
const IB = InnerBLAS
const LIB = get(ENV, "LIB", "openblas")
if LIB == "mkl"
    push!(LOAD_PATH, joinpath(pkgdir(InnerBLAS), "bench"))
    @eval using MKL
end
BLAS.set_num_threads(1)

@noinline function run!(f::F, reps::Int) where {F}
    t = time_ns()
    for _ in 1:reps
        f()
    end
    return (time_ns() - t) / reps
end
function best(f::F, reps::Int) where {F}
    f()
    b = Inf
    for _ in 1:11
        b = min(b, run!(f, reps))
    end
    return b
end

# An array at `offset` bytes after a multiple of 64 bytes.
const KEEP = Any[]
function placed(::Type{T}, offset::Int, dims::Int...) where {T}
    buffer = Vector{UInt8}(undef, prod(dims) * sizeof(T) + 128)
    push!(KEEP, buffer)
    p = pointer(buffer)
    p += mod(offset - Int(UInt(p) % 64), 64)
    return unsafe_wrap(Array, Ptr{T}(p), dims)
end

struct Plain{T}
    uplo::Char
    A::Matrix{T}
    x::Vector{T}
    beta::T
    y::Vector{T}
end
(c::Plain)() = IB.symv!(c.uplo, one(eltype(c.x)), c.A, c.x, c.beta, c.y, IB.Fast())
struct Supplied{T}
    uplo::Char
    A::Matrix{T}
    x::Vector{T}
    beta::T
    y::Vector{T}
    ws::Vector{UInt8}
end
(c::Supplied)() = IB.symv!(c.uplo, one(eltype(c.x)), c.A, c.x, c.beta, c.y, c.ws, IB.Fast())
struct Library{T}
    uplo::Char
    A::Matrix{T}
    x::Vector{T}
    beta::T
    y::Vector{T}
end
(c::Library)() = BLAS.symv!(c.uplo, one(eltype(c.x)), c.A, c.x, c.beta, c.y)

function main()
    rng = Xoshiro(parse(Int, get(ENV, "SEED", "1")))
    label = get(ENV, "LABEL", "tree")
    orders = (8, 12, 16, 20, 24, 28, 31, 32, 33, 40, 48, 56, 63, 64, 65, 72, 80, 96, 100, 112,
              127, 128, 129, 160, 192, 224, 250, 256, 300, 384, 512)
    println("label,lib,T,uplo,beta,offset,n,plain_ns,workspace_ns,lib_ns")
    for T in (Float64, Float32), uplo in ('L', 'U'), beta in (0.0, 0.5), offset in (0, 32),
        n in orders

        A, x, y = placed(T, 0, n, n), placed(T, 0, n), placed(T, offset, n)
        A .= randn(rng, T, n, n)
        x .= randn(rng, T, n)
        # β = 0.5 keeps y bounded over the repeated calls.
        y .= 0
        ws = zeros(UInt8, IB.symv_workspace_size(T, n, IB.Fast()))
        reps = max(100, 1_500_000 ÷ (n * n))
        plain = best(Plain(uplo, A, x, T(beta), y), reps)
        y .= 0
        supplied = best(Supplied(uplo, A, x, T(beta), y, ws), reps)
        y .= 0
        library = best(Library(uplo, A, x, T(beta), y), reps)
        println(label, ",", LIB, ",", T, ",", uplo, ",", beta, ",", offset, ",", n, ",",
                round(plain; digits=1), ",", round(supplied; digits=1), ",",
                round(library; digits=1))
    end
end
main()
