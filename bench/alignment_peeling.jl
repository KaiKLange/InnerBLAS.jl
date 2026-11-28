# Time the alignment peeling of `Fast` (`Peeled`, src/fast_peel.jl) on
# operands that start inside a cache line: `asum`, `nrm2`, `dotc` and
# `axpy_dot!` by the bytes of each operand, `gemv!` with `'T'` (`'C'` for a
# complex type) on the rows `off + 1:off + m` of a matrix whose columns start
# at multiples of 64 bytes, so that every column has the same offset, and
# `trmv!` with `'T'` (`'C'`) on such a square matrix, close to the identity
# so that `x` stays bounded over the repeated calls. Each line prints the minimum
# times in nanoseconds of the reproducible default and of `Fast()` on operands `off`
# elements past a multiple of 64 bytes, of the default call on aligned
# operands, the bound of any peeling, and the ratios to the misaligned default
# call; a ratio below one is faster. Each operand is used only by its own
# calls, so it stays in the caches it fits. The calls are timed by loops
# through a function that is not inlined. Run one part per process, pinned to
# one core:
#
#     taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl level1
#     taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl gemv
#     taskset -c 2 julia -t1 --project=bench bench/alignment_peeling.jl trmv
#
# The optional second argument lists comma-separated element types, such as
# ComplexF32,ComplexF64; the third lists GEMV row counts or TRMV orders.
# On targets affected by the JCC erratum, record whether the Julia process
# uses JULIA_LLVM_ARGS=-x86-branches-within-32B-boundaries. Compare identical
# compiler settings; see bench/results/2026-11-01_xeon_alignment_peeling.md.
using InnerBLAS, Printf, Random
const IB = InnerBLAS

@noinline call(f::F, a, b) where {F} = f(a, b)
function call_loop(f::F, a, b, calls::Int) where {F}
    s = call(f, a, b)
    for _ in 2:calls
        s += call(f, a, b)
    end
    return s
end
# The minimum time of one call in nanoseconds, over loops of about 20 ms.
function min_time(f::F, a, b; trials::Int=7) where {F}
    call_loop(f, a, b, 3)
    t = @elapsed call_loop(f, a, b, 64)
    calls = max(64, round(Int, 0.02 / max(t / 64, 1e-9)))
    return 1e9 * minimum(_ -> @elapsed(call_loop(f, a, b, calls)), 1:trials) / calls
end

include("alignment_inputs.jl")

asum_default(x, _) = IB.asum(x, IB.default_algorithm(IB.asum, eltype(x)))
asum_fast(x, _) = IB.asum(x, IB.Fast())
nrm2_default(x, _) = IB.nrm2(x, IB.default_algorithm(IB.nrm2, eltype(x)))
nrm2_fast(x, _) = IB.nrm2(x, IB.Fast())
dotc_default(x, y) = IB.dotc(x, y, IB.default_algorithm(IB.dotc, eltype(x)))
dotc_fast(x, y) = IB.dotc(x, y, IB.Fast())
# `axpy_dot!` with z = x, which updates y by a small multiple of x.
function axpy_dot_default(x, y)
    alg = IB.default_algorithm(IB.axpy_dot!, eltype(x))
    return real(IB.axpy_dot!(1e-6, x, y, x, alg))
end
axpy_dot_fast(x, y) = real(IB.axpy_dot!(1e-6, x, y, x, IB.Fast()))

function level1(types)
    rng = Xoshiro(1)
    @printf("%-8s %-10s %8s %4s %10s %10s %10s %8s %8s\n", "kernel", "type", "bytes", "off",
            "default", "Fast", "aligned", "Fast/def", "alig/def")
    for T in types, bytes in (1024, 4096, 8192, 16384, 32768, 65536, 262144, 1048576)
        n = bytes ÷ sizeof(T)
        kernels = (("asum", asum_default, asum_fast), ("nrm2", nrm2_default, nrm2_fast),
                   ("dotc", dotc_default, dotc_fast),
                   ("axpy_dot", axpy_dot_default, axpy_dot_fast))
        for (name, fd, ff) in kernels
            ta = min_time(fd, placed(rng, T, n, 0), placed(rng, T, n, 0))
            for off in offsets(T)
                x, y = placed(rng, T, n, off), placed(rng, T, n, off)
                y0 = name == "axpy_dot!" ? copy(y) : nothing
                td = min_time(fd, x, y)
                isnothing(y0) || copyto!(y, y0)
                tf = min_time(ff, x, y)
                @printf("%-8s %-10s %8d %4d %10.1f %10.1f %10.1f %8.3f %8.3f\n", name, T,
                        bytes, off, td, tf, ta, tf / td, ta / td)
            end
        end
        flush(stdout)
    end
end

# The rows off + 1:off + m of an m × n matrix whose columns start at
# multiples of 64 bytes, and x and y; `buf` holds the storage of the matrix,
# which `A` wraps.
struct GemvCase{M,X,Y,B}
    A::M
    x::X
    y::Y
    buf::B
end
function gemv_case(rng, ::Type{T}, m::Int, n::Int, off::Int) where {T}
    e = 64 ÷ sizeof(T)
    ld = e * cld(m + e, e)
    buf = randn(rng, T, ld * n + e)
    first = Int((-UInt(pointer(buf))) & UInt(63)) ÷ sizeof(T)
    P = unsafe_wrap(Array, pointer(buf, first + 1), (ld, n))
    return GemvCase(view(P, (off + 1):(off + m), :), placed(rng, T, m, off), zeros(T, n), buf)
end
flag(::Type{T}) where {T} = T <: Complex ? 'C' : 'T'
function gemv_default(c::GemvCase, _)
    alg = IB.default_algorithm(IB.gemv!, eltype(c.y))
    IB.gemv!(flag(eltype(c.y)), true, c.A, c.x, false, c.y, alg)
    return real(c.y[1])
end
function gemv_fast(c::GemvCase, _)
    IB.gemv!(flag(eltype(c.y)), true, c.A, c.x, false, c.y, IB.Fast())
    return real(c.y[1])
end

function gemv(types, rows)
    rng = Xoshiro(1)
    @printf("%-10s %6s %5s %4s %10s %10s %10s %8s %8s\n", "type", "m", "n", "off",
            "default", "Fast", "aligned", "Fast/def", "alig/def")
    for T in types, m in rows, n in (4, 32, 256)
        ta = min_time(gemv_default, gemv_case(rng, T, m, n, 0), nothing)
        for off in offsets(T)
            c = gemv_case(rng, T, m, n, off)
            td, tf = min_time(gemv_default, c, nothing), min_time(gemv_fast, c, nothing)
            @printf("%-10s %6d %5d %4d %10.1f %10.1f %10.1f %8.3f %8.3f\n", T, m, n, off,
                    td, tf, ta, tf / td, ta / td)
        end
        flush(stdout)
    end
end

# The upper and lower triangles of an n × n matrix whose columns start
# `off` elements past a multiple of 64 bytes.
struct TrmvCase{M,X}
    A::M
    x::X
    uplo::Char
end
function trmv_case(rng, ::Type{T}, n::Int, off::Int, uplo::Char) where {T}
    e = 64 ÷ sizeof(T)
    P = randn(rng, T, e * cld(n + 2e, e), n)
    first = Int((-UInt(pointer(P))) & UInt(63)) ÷ sizeof(T) + off
    A = view(P, (first + 1):(first + n), :)
    A .*= T(1e-3 / n)
    for j in 1:n
        A[j, j] = one(T)
    end
    return TrmvCase(A, placed(rng, T, n, off), uplo)
end
function trmv_default(c::TrmvCase, _)
    alg = IB.default_algorithm(IB.trmv!, eltype(c.x))
    IB.trmv!(c.uplo, flag(eltype(c.x)), 'N', c.A, c.x, alg)
    return real(c.x[1])
end
function trmv_fast(c::TrmvCase, _)
    IB.trmv!(c.uplo, flag(eltype(c.x)), 'N', c.A, c.x, IB.Fast())
    return real(c.x[1])
end

function trmv(types, orders)
    rng = Xoshiro(1)
    @printf("%-10s %4s %6s %4s %10s %10s %10s %8s %8s\n", "type", "uplo", "n", "off",
            "default", "Fast", "aligned", "Fast/def", "alig/def")
    for T in types, n in orders, uplo in ('U', 'L')
        ta = min_time(trmv_default, trmv_case(rng, T, n, 0, uplo), nothing)
        for off in offsets(T)
            c = trmv_case(rng, T, n, off, uplo)
            x0 = copy(c.x)
            td = min_time(trmv_default, c, nothing)
            copyto!(c.x, x0)
            tf = min_time(trmv_fast, c, nothing)
            @printf("%-10s %4s %6d %4d %10.1f %10.1f %10.1f %8.3f %8.3f\n", T, uplo, n, off,
                    td, tf, ta, tf / td, ta / td)
        end
        flush(stdout)
    end
end

function alignment_main(args)
    types = length(args) >= 2 ? [eval(Symbol(s)) for s in split(args[2], ',')] :
            [Float32, Float64, ComplexF32, ComplexF64]
    part = isempty(args) ? "level1" : args[1]
    sizes = length(args) >= 3 ? parse.(Int, split(args[3], ',')) :
            part == "trmv" ? [32, 64, 128, 256, 512, 1024] : [16, 32, 64, 128, 256, 512, 2048]
    part == "level1" ? level1(types) : part == "gemv" ? gemv(types, sizes) :
        part == "trmv" ? trmv(types, sizes) : error("the part is level1, gemv or trmv; got $part")
end
abspath(PROGRAM_FILE) == @__FILE__() && alignment_main(ARGS)
